const assert=require('node:assert/strict')
const fs=require('node:fs')
const path=require('node:path')
const http=require('node:http')
const crypto=require('node:crypto')
const {chromium}=require(process.env.PLAYWRIGHT_MODULE||'playwright-core')
const root=path.resolve(process.argv[2]),lanes=['ordinary','font']
const types={js:'text/javascript',wasm:'application/wasm',html:'text/html',wgsl:'text/plain',ttf:'font/ttf'}
for(const lane of lanes){
  const dir=path.join(root,lane),manifest=fs.readFileSync(dir+'.sha256','utf8')
  for(const name of fs.readdirSync(dir)){
    const hash=crypto.createHash('sha256').update(fs.readFileSync(path.join(dir,name))).digest('hex')
    assert.ok(manifest.split('\n').includes(hash+'  '+name),lane+'/'+name)
  }
}
const server=http.createServer((req,res)=>{
  const [,lane,file]=new URL(req.url,'http://localhost').pathname.split('/')
  if(!lanes.includes(lane)||!/^[a-zA-Z0-9_.-]+$/.test(file||''))return res.writeHead(404).end()
  fs.readFile(path.join(root,lane,file),(err,data)=>{
    if(err)return res.writeHead(404).end()
    res.writeHead(200,{'Content-Type':types[file.split('.').pop()]});res.end(data)
  })
})
const DETAIL='The complete instructions remain available when this line has limited room.'
const BUTTON='Open the complete instructions'
const MIXED='Café 👩🏽‍💻 日本語 שלום 123 Café 👩🏽‍💻 日本語 שלום 123 Café 👩🏽‍💻 日本語 שלום 123'
const CLUSTER='👩‍🚀‍👩‍🚀‍👩‍🚀'
const LEGACY='Legacy clipping keeps the whole original draw string regardless of its narrow box.'
const near=(a,b)=>Math.abs(a-b)<.1
async function replay(browser,lane,backend){
  const page=await browser.newPage({viewport:{width:358,height:320},reducedMotion:'reduce'})
  page.setDefaultTimeout(5000)
  const errors=[],cdp=await page.context().newCDPSession(page)
  page.on('pageerror',e=>errors.push(e.message))
  const origin='http://127.0.0.1:'+server.address().port
  await page.route(u=>u.origin!==origin,r=>r.abort())
  if(backend==='Canvas 2D')await page.addInitScript(()=>Object.defineProperty(navigator,'gpu',{value:undefined}))
  // Observe real canvas text and scissor. Keep all original canvas calls.
  await page.addInitScript(({detail,button,mixed,legacy,cluster})=>{
    const proto=CanvasRenderingContext2D.prototype,states=new WeakMap()
    window.drawTrace=[]
    function state(ctx){if(!states.has(ctx))states.set(ctx,{stack:[],path:null,clip:null});return states.get(ctx)}
    function observe(name,f){const actual=proto[name];proto[name]=function(...args){f(this,args);return actual.apply(this,args)}}
    observe('save',ctx=>{const s=state(ctx);s.stack.push(s.clip)})
    observe('restore',ctx=>{const s=state(ctx);s.clip=s.stack.pop()??null})
    observe('beginPath',ctx=>{state(ctx).path=null})
    observe('rect',(ctx,[x,y,w,h])=>{const m=ctx.getTransform();state(ctx).path={x:m.a*x+m.e,y:m.d*y+m.f,w:m.a*w,h:m.d*h}})
    observe('clip',ctx=>{const s=state(ctx),b=s.path;if(!b)return;const a=s.clip
      s.clip=a?{x:Math.max(a.x,b.x),y:Math.max(a.y,b.y),w:Math.min(a.x+a.w,b.x+b.w)-Math.max(a.x,b.x),h:Math.min(a.y+a.h,b.y+b.h)-Math.max(a.y,b.y)}:b})
    observe('fillText',(ctx,[text,x,y])=>{
      const box=document.querySelector('#back'),c=ctx.canvas
      if(!box||!c.getBoundingClientRect||!c.width)return
      const key=text==='…'?'cluster':Object.entries({detail,button,mixed,legacy,cluster,tiny:'Tiny text'}).find(([,s])=>text.startsWith(s.slice(0,4)))?.[0]
      if(!key)return
      const full={detail,button,mixed,legacy,cluster}[key],prefix=text.endsWith('…')?text.slice(0,-1):text
      const clusters=full?[...new Intl.Segmenter(undefined,{granularity:'grapheme'}).segment(full)]:[]
      const next=clusters.find(g=>g.index===prefix.length)
      const r=c.getBoundingClientRect(),base=box.getBoundingClientRect(),m=ctx.getTransform(),k=r.width/c.width
      if(window.drawTrace.length<256)window.drawTrace.push({key,text,x:m.a*x*k+r.x-base.x,y:m.d*y*k+r.y-base.y,measure:ctx.measureText(text).width*m.a*k,
          next:next?ctx.measureText(prefix+next.segment+'…').width*m.a*k:null,
          boundary:prefix===full||clusters.some(g=>g.index===prefix.length),
          fullMeasure:full?ctx.measureText(full).width*m.a*k:null,dotMeasure:ctx.measureText("…").width*m.a*k,align:ctx.textAlign,clip:state(ctx).clip?.w*k,viewport:base.width})
    })
  },{detail:DETAIL,button:BUTTON,mixed:MIXED,legacy:LEGACY,cluster:CLUSTER})
  const ctl=name=>page.getByRole('button',{name,exact:true})
  const settle=()=>page.evaluate(()=>new Promise(r=>requestAnimationFrame(()=>requestAnimationFrame(r))))
  const state=()=>page.evaluate(()=>window.accepted??0)
  const hit=async el=>{await el.waitFor();const r=await el.boundingBox();assert.ok(r);await page.mouse.click(r.x+r.width/2,r.y+r.height/2);await settle()}
  const packet=async()=>page.evaluate(async lane=>{
    const {openWindow,loadTextFonts}=await import('./window.js'),{EV}=await import('./abi.js')
    const bytes=await(await fetch('./surface.wasm')).arrayBuffer(),r=document.querySelector('#surface').getBoundingClientRect()
    const fonts=lane==='font'?await loadTextFonts([{face:16,url:'Figtree.ttf',weight:500,range:[300,900]}]):null
    const ui=lane==='font'?await openWindow(bytes,r.width,r.height,true,fonts,1):await openWindow(bytes,r.width,r.height,true,0)
    try{
      const f=ui.step(1000,EV.tick)
      return {runs:f.runs.map(r=>({text:r.text,x:r.x,y:r.y,w:r.w,h:r.h,align:r.align})),
        controls:f.controls.map(c=>({name:c.name,rect:[...c.rect]})),
        names:new TextDecoder().decode(f.names)}
    }finally{ui.close();fonts?.close()}
  },lane)
  async function inspect(w){
    await page.waitForFunction(w=>window.drawTrace.some(d=>d.viewport===w&&d.key==='detail'),w)
    await settle()
    const found=await page.evaluate(w=>Object.fromEntries(window.drawTrace.filter(p=>p.viewport===w&&p.key).map(p=>[p.key,p])),w)
    for(const key of ['detail','button','mixed','legacy','cluster'])assert.ok(found[key],key)
    const expected={detail:DETAIL,button:BUTTON,mixed:MIXED,legacy:LEGACY,cluster:CLUSTER}
    for(const [key,p] of Object.entries(found)){
      assert.ok(Number.isFinite(p.clip),key)
      assert.notEqual(key,'tiny')
      if(key==='legacy'){
        assert.equal(p.text,LEGACY)
        assert.ok(p.measure>p.clip)
      }else if(key==='button'||key==='cluster'||w===358){
        assert.ok(p.text.endsWith('…')&&p.text!==expected[key])
        assert.ok(expected[key].startsWith(p.text.slice(0,-1))&&p.boundary)
        assert.ok(p.fullMeasure>p.clip-.1,key+" unnecessary truncation")
        assert.ok(p.measure<=p.clip+.1,key+':'+JSON.stringify(p))
        if(p.next!==null)assert.ok(p.next>p.clip-.1,key+': next cluster fits')
      }else assert.equal(p.text,expected[key])
    }
    assert.equal(found.cluster.text,'…')
    assert.ok(found.cluster.dotMeasure>4&&found.cluster.dotMeasure<=20)
    assert.equal([...new Intl.Segmenter(undefined,{granularity:'grapheme'}).segment(CLUSTER)].length,1)
    assert.equal(found.button.align,'center')
    const f=await packet()
    for(const [key,p] of Object.entries(found)){
      const run=f.runs.find(r=>r.text===p.text)
      assert.ok(run,key)
      assert.ok(near(run.w,p.clip),key+':'+JSON.stringify({run,p}))
    }
    // The raw logical name plane remains complete; only existing interactive names are claimed in AX.
    for(const full of [DETAIL,BUTTON,MIXED,LEGACY,CLUSTER,'Tiny text'])assert.ok(f.names.includes(full),full)
    const name=f.runs.find(r=>r.text==='Notes'),detail=f.runs.find(r=>r.text===found.detail.text)
    const button=f.controls.find(c=>c.name===BUTTON),apply=f.controls.find(c=>c.name==='Apply')
    assert.ok(name&&detail&&button&&apply)
    assert.ok(name.x+name.w<=detail.x+.1&&detail.x+detail.w<=apply.rect[0]+.1)
    assert.equal(button.rect[2],100)
    assert.ok(near(found.button.x,button.rect[0]+button.rect[2]/2))
    assert.ok(!f.runs.some(r=>r.text.startsWith('Tiny')))
    assert.equal(f.runs.filter(r=>r.text==='…').length,1)
    const nodes=(await cdp.send('Accessibility.getFullAXTree')).nodes.filter(n=>!n.ignored)
    assert.ok(nodes.some(n=>n.role?.value==='button'&&n.name?.value===BUTTON))
    assert.equal(await ctl(BUTTON).count(),1)
    return {found,apply:apply.rect,button:button.rect,detail}
  }
  try{
    await page.goto(origin+'/'+lane+'/index.html'+(lane==='font'?'?font=1':''))
    await page.evaluate(async()=>{await ready})
    await page.locator('#status').filter({hasText:backend}).waitFor({state:'attached'})
    await ctl(BUTTON).waitFor()
    assert.equal(await page.evaluate(()=>[...document.fonts].some(f=>f.status==='loaded'&&f.family.includes('BloodFace'))),lane==='font')
    const narrow=await inspect(358)
    await page.evaluate(()=>{window.drawTrace=[]})
    await page.setViewportSize({width:700,height:320})
    const wide=await inspect(700)
    await page.evaluate(()=>{window.drawTrace=[]})
    await page.setViewportSize({width:358,height:320})
    const restored=await inspect(358)
    assert.deepEqual(restored.apply,narrow.apply)
    assert.deepEqual(restored.button,narrow.button)
    assert.equal(restored.found.detail.text,narrow.found.detail.text)
    assert.equal(restored.found.mixed.text,narrow.found.mixed.text)
    await ctl(BUTTON).focus();await page.keyboard.press('Enter')
    await page.waitForFunction(()=>window.accepted===16)
    assert.equal(await ctl(BUTTON).evaluate(e=>e===document.activeElement),true)
    await hit(ctl('Apply'))
    await page.waitForFunction(()=>window.accepted===17)
    assert.equal(await state(),17)
    assert.deepEqual(errors,[])
    console.log('PASS',JSON.stringify({lane,backend,narrow,wide,restored}))
  }finally{await page.close()}
}
;(async()=>{
 await new Promise(resolve=>server.listen(0,'127.0.0.1',resolve))
 const browser=await chromium.launch({executablePath:process.env.CHROME,headless:true,args:['--enable-gpu',...(process.platform==='darwin'?['--use-angle=metal']:[])]})
 try{for(const lane of lanes)for(const backend of ['Canvas 2D','WebGPU'])await replay(browser,lane,backend)}
 finally{await browser.close();server.close()}
})().catch(e=>{console.error(e);server.close();process.exitCode=1})
