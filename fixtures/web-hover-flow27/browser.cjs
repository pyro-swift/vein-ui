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

const names=['Guide','API','Help'],tip='Read the complete guide',delay=200
const near=(a,b)=>Math.abs(a-b)<0.1
const same=(a,b)=>a&&b&&['x','y','width','height'].every(k=>near(a[k],b[k]))
const stable=(a,b)=>a.every((r,i)=>same(r,b[i]))
const mid=r=>({x:r.x+r.width/2,y:r.y+r.height/2})
const decoded=value=>({hover:value&3,tip:!!(value&4),hits:[(value>>>4)&15,(value>>>8)&15,(value>>>12)&15],opened:value>>>16})
async function replay(b,backend,lane,width,legacy){
  const page=await b.newPage({viewport:{width,height:270},reducedMotion:'reduce'})
  page.setDefaultTimeout(3000)
  const cdp=await page.context().newCDPSession(page),errors=[]
  page.on('pageerror',e=>errors.push(e.message))
  const origin='http://127.0.0.1:'+server.address().port
  await page.route(u=>u.origin!==origin,r=>r.abort())
  await page.addInitScript(backend=>{
    if(backend==='Canvas 2D')Object.defineProperty(navigator,'gpu',{value:undefined})
  },backend)
  const settle=()=>page.evaluate(()=>new Promise(r=>requestAnimationFrame(()=>requestAnimationFrame(r))))
  const state=async()=>decoded(await page.evaluate(()=>window.accepted))
  const wait=async (test,args)=>page.waitForFunction(test,args)
  const action=name=>page.getByRole('button',{name,exact:true})
  const box=async name=>{const el=action(name);await el.waitFor();return el.boundingBox()}
  const rects=()=>Promise.all(names.map(box))
  const at=async name=>assert.equal(await action(name).evaluate(e=>document.activeElement===e),true)
  try{
    await page.goto(origin+'/'+lane+'/index.html?'+(lane==='font'?'font=1&':'')+(legacy?'legacy=1':''))
    await page.evaluate(async()=>await ready)
    await page.locator('#status').filter({hasText:backend}).waitFor({state:'attached'})
    assert.equal(await page.evaluate(()=>[...document.fonts].some(f=>f.status==='loaded'&&f.family.includes('BloodFace'))),lane==='font')
    const closed=await rects()
    await page.locator('#before').focus();await page.keyboard.press('Tab');await at('Guide')
    const first=mid(closed[0]),second=mid(closed[1])
    const t=Date.now()
    await page.mouse.move(first.x,first.y)
    await wait(()=>((window.accepted||0)&3)===1)
    assert.equal((await state()).tip,false,'tooltip opened before the delay')
    await wait(()=>!!(window.accepted&4));await settle()
    assert.ok(Date.now()-t>=delay-25,'tooltip opened too early')
    const opened=await rects()
    assert.equal(stable(closed,opened),!legacy,JSON.stringify({closed,opened,legacy}))
    await at('Guide')
    assert.deepEqual((await state()).hits,[0,0,0])
    assert.equal((await state()).opened,1)

    // Independent replay of the same measured module and actual pointer
    // coordinates. Match all three admitted controls with the real page;
    // inspect the render runs rather than infer text from a semantic proxy.
    const proof=await page.evaluate(async({names,tip,legacy,lane,delay})=>{
      const {openWindow,loadTextFonts}=await import('./window.js')
      const {EV}=await import('./abi.js')
      const surface=document.querySelector('#surface').getBoundingClientRect()
      const bytes=await(await fetch('./surface.wasm')).arrayBuffer()
      const fonts=lane==='font'?await loadTextFonts([{face:16,url:'Figtree.ttf',weight:500,range:[300,900]}]):null
      const init=(lane==='font'?1:0)+(legacy?2:0)
      const ui=lane==='font'?await openWindow(bytes,surface.width,surface.height,true,fonts,init):
        await openWindow(bytes,surface.width,surface.height,true,init)
      try{
        const rect=r=>({x:r[0]+surface.x,y:r[1]+surface.y,width:r[2],height:r[3]})
        const controls=f=>names.map(name=>{const c=f.controls.find(c=>c.name===name);return c?rect(c.rect):null})
        const frame0=ui.step(1000,EV.tick)
        const before=controls(frame0)
        const first=frame0.controls.find(c=>c.name===names[0])
        if(!first)throw Error('Missing first text action')
        const [x,y,w,h]=first.rect
        let frame=ui.step(1001,EV.move,0,Math.round((x+w/2)*16),Math.round((y+h/2)*16))
        const armed=ui.state()
        frame=ui.step(1001+delay-1,EV.tick)
        const early=ui.state()
        frame=ui.step(1001+delay,EV.tick)
        return {before,opened:controls(frame),armed,early,ready:ui.state(),
          tooltip:frame.runs.filter(r=>r.overlay&&r.text===tip).map(r=>({text:r.text,face:r.face,rect:rect([r.x,r.y,r.w,r.h])})),
          links:frame.runs.filter(r=>!r.overlay&&names.includes(r.text)).map(r=>r.text)}
      }finally{ui.close();fonts?.close()}
    },{names,tip,legacy,lane,delay})
    assert.ok(stable(closed,proof.before)&&stable(opened,proof.opened),JSON.stringify(proof))
    assert.equal(decoded(proof.armed).hover,1)
    assert.equal(decoded(proof.armed).tip,false)
    assert.equal(decoded(proof.early).tip,false)
    assert.equal(decoded(proof.ready).tip,true)
    assert.deepEqual(proof.links.sort(),[...names].sort())
    assert.equal(proof.tooltip.length,1)
    const r=proof.tooltip[0].rect,surface=await page.locator('#surface').boundingBox()
    assert.ok(r.width>0&&r.height>0&&r.y>=opened[0].y+opened[0].height&&r.x>=surface.x&&r.x+r.width<=surface.x+surface.width+.1&&r.y+r.height<=surface.y+surface.height+.1)
    assert.equal(proof.tooltip[0].face===16,lane==='font')
    const tree=(await cdp.send('Accessibility.getFullAXTree')).nodes.filter(n=>!n.ignored)
    for(const name of names)assert.equal(tree.filter(n=>n.role?.value==='button'&&n.name?.value===name).length,1)
    if(!legacy&&lane==='ordinary')await page.screenshot({path:path.join(root,`hover-${backend.replace(' ','')}-${width}.png`)})
    // Move directly in one event to the original sibling centre. Do not
    // reacquire its moved box, simulate hover, or click through DOM methods.
    await page.mouse.move(second.x,second.y)
    await wait(()=>!(window.accepted&4));await settle()
    const afterHop=await state(),afterClose=await rects()
    assert.equal(afterHop.opened,1)
    assert.deepEqual(afterHop.hits,[0,0,0])
    await at('Guide')
    if(!legacy){assert.equal(afterHop.hover,2);assert.ok(stable(closed,afterClose))}
    await page.mouse.click(second.x,second.y);await settle()
    const afterClick=await state()
    if(!legacy){assert.deepEqual(afterClick.hits,[0,1,0]);await at('API')}
    else assert.ok(afterClick.hits.reduce((a,b)=>a+b,0)<=1)
    await page.mouse.move(width-1,2)
    await wait(()=>!(window.accepted&3))
    if(!legacy){
      // Leave before the cold delay expires; the stale timer may not reopen.
      await page.mouse.move(first.x,first.y)
      await wait(()=>((window.accepted||0)&3)===1)
      assert.equal((await state()).tip,false)
      await page.mouse.move(second.x,second.y)
      await wait(()=>((window.accepted||0)&3)===2)
      await page.waitForTimeout(delay+50)
      assert.deepEqual(await state(),{hover:2,tip:false,hits:[0,1,0],opened:1})
      await page.mouse.move(width-1,2)
      await wait(()=>!(window.accepted&3))
    }
    assert.equal((await state()).tip,false)
    assert.deepEqual(errors,[])
    console.log('PASS',JSON.stringify({backend,lane,width,legacy,closed,opened,afterHop,afterClick,tooltip:proof.tooltip[0]}))
  }finally{await cdp.detach();await page.close()}
}
async function main(){
  await new Promise(r=>server.listen(0,'127.0.0.1',r))
  const b=await chromium.launch({executablePath:process.env.CHROME,headless:true,args:['--disable-background-networking','--no-first-run','--enable-gpu',...(process.platform==='darwin'?['--use-angle=metal']:[])]})
  try{
    console.log(b.version())
    const failures=[]
    for(const backend of ['Canvas 2D','WebGPU'])for(const lane of lanes)for(const width of [358,700])for(const legacy of [false,true]){
      try{await replay(b,backend,lane,width,legacy)}
      catch(e){failures.push({backend,lane,width,legacy,error:String(e)});console.error('FAIL',backend,lane,width,legacy,e)}
    }
    assert.deepEqual(failures,[])
  }finally{await b.close()}
}
main().catch(e=>{console.error(e);process.exitCode=1}).finally(()=>server.close())
