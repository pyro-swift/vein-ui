const assert=require('node:assert/strict')
const fs=require('node:fs')
const http=require('node:http')
const path=require('node:path')
const crypto=require('node:crypto')
const {chromium}=require(process.env.PLAYWRIGHT_MODULE||'playwright-core')
const root=path.resolve(process.argv[2])
const lanes=(process.argv[3]||'ordinary,font').split(',')
const types={js:'text/javascript',wasm:'application/wasm',html:'text/html',wgsl:'text/plain',ttf:'font/ttf'}
for(const lane of lanes){
  const dir=path.join(root,lane), manifest=fs.readFileSync(dir+'.sha256','utf8')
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

const near=(a,b)=>Math.abs(a-b)<0.1
const same=(a,b)=>a&&b&&['x','y','width','height'].every(k=>near(a[k],b[k]))
const inside=(p,r)=>p&&r&&r.x>=p.x-.1&&r.y>=p.y-.1&&r.x+r.width<=p.x+p.width+.1&&r.y+r.height<=p.y+p.height+.1
const first='First, A description with several short words and enough copy to wrap.'
const second='Second, A second description whose complete text must remain accessible and whose action must be inside the panel.'
async function replay(b,backend,lane,mode,legacy,reducedMotion){
  const width=mode===0?420:358
  const page=await b.newPage({viewport:{width,height:920},reducedMotion})
  page.setDefaultTimeout(5000)
  const cdp=await page.context().newCDPSession(page),errors=[]
  page.on('pageerror',e=>errors.push(e.message))
  const origin='http://127.0.0.1:'+server.address().port
  await page.route(u=>u.origin!==origin,r=>r.abort())
  await page.addInitScript(backend=>{
    if(backend==='Canvas 2D')Object.defineProperty(navigator,'gpu',{value:undefined})
  },backend)
  const combo=()=>page.getByRole('combobox',{name:/^Choice, /})
  const button=name=>page.getByRole('button',{name,exact:true})
  const list=()=>page.getByRole('listbox',{name:'Choice',exact:true})
  const option=name=>page.getByRole('option',{name,exact:true})
  const box=async el=>{await el.waitFor();return el.boundingBox()}
  const settle=()=>page.evaluate(()=>new Promise(r=>requestAnimationFrame(()=>requestAnimationFrame(()=>requestAnimationFrame(r)))))
  const hit=async el=>{const r=await box(el);assert.ok(r);await page.mouse.click(r.x+r.width/2,r.y+r.height/2);await settle()}
  const at=async el=>assert.equal(await el.evaluate(e=>document.activeElement===e),true)
  const rects=async()=>({trigger:await box(combo()),save:mode===0?null:await box(button('Save')),after:await box(button('After'))})
  const stable=(a,b)=>same(a.trigger,b.trigger)&&(!a.save||same(a.save,b.save))&&same(a.after,b.after)
  async function rows(){
    // The listbox is a deliberately tiny passive AX owner, not a paint proxy.
    // Independently step the exact committed public Wasm binder using the same
    // initial state and resize sequence, then match its admitted option rects
    // to those rendered by the actual host. No host/DOM instrumentation.
    const data=await page.evaluate(async({mode,lane,reducedMotion,names})=>{
      const {openWindow,loadTextFonts}=await import('./window.js')
      const {EV,A11Y_ACT,STRIDE,QUAD,QUAD_OVERLAY}=await import('./abi.js')
      const root=document.querySelector('#surface'),r=root.getBoundingClientRect()
      let probe=window.anchorFlowProbe
      let frame
      if(!probe){
        const bytes=await (await fetch('./surface.wasm')).arrayBuffer()
        const fonts=lane==='font'?await loadTextFonts([{face:16,url:'Figtree.ttf',weight:500,range:[300,900]}]):null
        const init=(lane==='font'?1:0)+2*mode
        const ui=lane==='font'?await openWindow(bytes,r.width,r.height,reducedMotion==='reduce',fonts,init):
          await openWindow(bytes,r.width,r.height,reducedMotion==='reduce',init)
        window.anchorFlowProbe=probe={ui,fonts,width:r.width,now:1}
        frame=ui.step(probe.now)
        const t=frame.controls.find(c=>c.name==='Choice, First')
        if(!t)throw Error('missing admitted trigger')
        frame=ui.step(++probe.now,EV.a11yAction,A11Y_ACT.press,Number(t.id&0xffffffffn),Number(t.id>>32n))
      }else{
        probe.width=r.width
        frame=probe.ui.step(++probe.now,EV.resize,0,Math.round(r.width*16),Math.round(r.height*16))
      }
      // A single opaque white overlay quad is the declared panel background.
      // Its actual accepted geometry comes from the render plane.
      const q=new DataView(frame.quads.buffer,frame.quads.byteOffset,frame.quads.byteLength)
      const rect=(x,y,width,height)=>({x:x+r.x,y:y+r.y,width,height})
      const panels=[]
      for(let j=0;j<frame.count;j++){
        const i=j*STRIDE.quad
        if((q.getUint32(i+QUAD.flags,true)&QUAD_OVERLAY)&&
          [0,2,4,6].every(k=>q.getUint16(i+QUAD.fill+k,true)===0x3c00)){
          panels.push(rect(...[0,4,8,12].map(k=>q.getFloat32(i+QUAD.rect+k,true))))
        }
      }
      return {panels,options:names.map(name=>{
        const c=frame.controls.find(c=>c.name===name)
        return c?rect(...c.rect):null
      }),runs:frame.runs.filter(run=>run.overlay).map(run=>({text:run.text,face:run.face,rect:rect(run.x,run.y,run.w,run.h)}))}
    },{mode,lane,reducedMotion,names:[first,second]})
    assert.equal(data.panels.length,1,JSON.stringify(data))
    assert.ok(data.options.every(Boolean),JSON.stringify({data,visibleOptions:[await option(first).count(),await option(second).count()]}))
    const p=data.panels[0],one=await box(option(first)),two=await box(option(second))
    assert.ok(same(one,data.options[0])&&same(two,data.options[1]),JSON.stringify(data))
    assert.ok(inside(p,one)&&inside(p,two),JSON.stringify({p,one,two}))
    assert.ok(two.y>=one.y+one.height-.1)
    for(const [name,optionBox] of [[first,one],[second,two]]){
      const visible=data.runs.filter(run=>inside(optionBox,run.rect))
      const text=visible.map(run=>run.text).join(' ').replace(/\s+/g,' ').trim()
      assert.equal(text,name.replace(',',''),JSON.stringify({p,optionBox,runs:data.runs,reason:'full visible copy must fit its admitted row'}))
      assert.ok(visible.every(run=>lane==='font'?run.face===16:run.face!==16))
    }
    const tree=(await cdp.send('Accessibility.getFullAXTree')).nodes.filter(n=>!n.ignored)
    const role=(r,n)=>tree.find(x=>x.role?.value===r&&x.name?.value===n)
    assert.ok(role('listbox','Choice')&&role('option',first)&&role('option',second))
    console.log('ROWS',JSON.stringify({backend,lane,mode,reducedMotion,legacy,p,one,two}))
    return p
  }
  try{
    await page.goto(origin+'/'+lane+'/index.html?mode='+mode+(legacy?'&legacy=1':'')+(lane==='font'?'&font=1':''))
    await page.evaluate(async()=>await ready)
    await page.locator('#status').filter({hasText:backend}).waitFor({state:'attached'})
    assert.equal(await page.evaluate(()=>[...document.fonts].some(f=>f.status==='loaded'&&f.family.includes('BloodFace'))),lane==='font')
    const closed=await rects()
    await hit(combo());await at(option(first))
    const opened=await rects()
    console.log('GEOMETRY',JSON.stringify({backend,lane,mode,reducedMotion,legacy,closed,opened}))
    if(legacy){
      assert.equal(stable(closed,opened),false,'legacy declaration must still participate in flow')
      await page.keyboard.press('Escape');await settle();assert.ok(stable(closed,await rects()))
      assert.deepEqual(errors,[])
      console.log('PASS',backend,lane,mode,reducedMotion,'legacy flow counterexample retained')
      return
    }
    assert.ok(stable(closed,opened),'opening perturbed normal flow')
    const wide=await rows()
    const narrowWidth=mode===0?160:260
    await page.setViewportSize({width:narrowWidth,height:920});await settle()
    const narrow=await rows()
    assert.ok(narrow.width<wide.width&&narrow.height>wide.height,'narrow panel did not reflow')
    await page.setViewportSize({width,height:920});await settle()
    assert.ok(same(wide,await rows()),'restored panel geometry changed')
    assert.ok(stable(closed,await rects()),'restored open geometry changed')
    await hit(option(second));await page.getByRole('combobox',{name:'Choice, Second',exact:true}).waitFor()
    await at(combo())
    assert.equal(await list().count(),0)
    // Same independent surface, current and stale action tokens. The actual
    // page above selected using a real pointer; this checks frame authority.
    const staleRefused=await page.evaluate(async({first,second})=>{
      const {EV,A11Y_ACT}=await import('./abi.js')
      const p=window.anchorFlowProbe
      let frame=p.ui.step(++p.now)
      const one=frame.controls.find(c=>c.name===first),two=frame.controls.find(c=>c.name===second)
      if(!one||!two)return false
      const act=id=>p.ui.step(++p.now,EV.a11yAction,A11Y_ACT.press,Number(id&0xffffffffn),Number(id>>32n))
      frame=act(two.id)
      const closed=()=>frame.controls.some(c=>c.name==='Choice, Second')&&
        !frame.controls.some(c=>c.name===first||c.name===second)
      if(!closed())return false
      frame=act(one.id)
      return closed()
    },{first,second})
    assert.equal(staleRefused,true,'retired option must not change selection')
    const selected=await rects()
    await hit(combo());await page.keyboard.press('Escape');await settle()
    assert.equal(await list().count(),0);await at(combo())
    assert.ok(stable(selected,await rects()),'Escape perturbed the selected trigger geometry')
    assert.deepEqual(errors,[])
    console.log('PASS',backend,lane,mode,reducedMotion,'stable sibling geometry, measured resize/restore, AX, pointer, Escape')
  }finally{await page.evaluate(()=>{const p=window.anchorFlowProbe;if(p){p.ui.close();p.fonts?.close()}}).catch(()=>{});await cdp.detach();await page.close()}
}
async function main(){
  await new Promise(r=>server.listen(0,'127.0.0.1',r))
  const b=await chromium.launch({executablePath:process.env.CHROME,headless:true,args:['--disable-background-networking','--no-first-run','--enable-gpu',...(process.platform==='darwin'?['--use-angle=metal']:[])]})
  try{
    console.log(b.version())
    const failures=[]
    async function run(...args){
      try{await replay(b,...args)}catch(e){failures.push({args,error:String(e)});console.error('FAIL',...args,e)}
    }
    for(const backend of ['Canvas 2D','WebGPU'])for(const lane of lanes){
      for(const mode of [0,1,2])await run(backend,lane,mode,false,'no-preference')
      await run(backend,lane,1,true,'reduce')
    }
    await run('Canvas 2D','ordinary',1,false,'reduce')
    assert.deepEqual(failures,[])
  }finally{await b.close()}
}
main().catch(e=>{console.error(e);process.exitCode=1}).finally(()=>server.close())
