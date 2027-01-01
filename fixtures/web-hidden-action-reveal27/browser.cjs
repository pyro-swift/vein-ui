const assert=require('node:assert/strict')
const path=require('node:path')
const {chromium}=require(process.env.PLAYWRIGHT_MODULE||'playwright-core')
const root=path.resolve(process.argv[2])
const button=(page,name)=>page.getByRole('button',{name,exact:true})
const field=(page,name)=>page.getByRole('textbox',{name,exact:true})
async function focus(page,loc) {
  await loc.waitFor()
  await page.waitForFunction(e=>document.activeElement===e,await loc.elementHandle())
}
async function geometry(page,loc,top) {
  await loc.waitFor()
  await page.waitForFunction(({e,y})=>{
    const b=e.getBoundingClientRect(),s=document.querySelector('#surface').getBoundingClientRect()
    return Math.abs(b.height-32)<.05&&Math.abs(b.y-s.y-y)<.05
  },{e:await loc.elementHandle(),y:top})
  const b=await loc.boundingBox(),surface=await page.locator('#surface').boundingBox()
  assert.ok(b.y>=surface.y-.05&&b.y+b.height<=surface.y+surface.height+.05)
  return {b,surface}
}
async function greenPixel(page,box) {
  const b64=(await page.screenshot()).toString('base64')
  const pixel=await page.evaluate(async({b64,x,y})=>{
    const bitmap=await createImageBitmap(await (await fetch('data:image/png;base64,'+b64)).blob())
    const c=document.createElement('canvas');c.width=1;c.height=1
    const ctx=c.getContext('2d');ctx.drawImage(bitmap,x,y,1,1,0,0,1,1)
    const pix=Array.from(ctx.getImageData(0,0,1,1).data);bitmap.close();return pix
  },{b64,x:Math.floor(box.x+box.width*.8),y:Math.floor(box.y+box.height/2)})
  assert.ok(pixel[0]<35&&pixel[1]>220&&pixel[2]<35,JSON.stringify(pixel))
}
async function setup(browser,backend,profile,mode) {
  const page=await browser.newPage({viewport:{width:358,height:420},deviceScaleFactor:1,reducedMotion:'reduce'})
  page.setDefaultTimeout(4000)
  const site=path.join(root,profile),errors=[],requests=[]
  page.on('pageerror',e=>errors.push(e.message))
  await page.route('**/*',route=>{
    const {origin,pathname}=new URL(route.request().url())
    if(origin!=='http://127.0.0.1')return route.abort()
    if(pathname==='/')return route.fulfill({path:path.join(site,'index.html')})
    if(!/^\/[\w-]+\.(js|wasm|wgsl|ttf)$/.test(pathname))return route.abort()
    if(pathname.endsWith('.ttf'))requests.push(pathname)
    return route.fulfill({path:path.join(site,pathname)})
  })
  await page.addInitScript(backend=>{
    if(backend==='Canvas 2D'&&navigator.gpu)navigator.gpu.requestAdapter=async()=>null
    const proto=CanvasRenderingContext2D.prototype,paint=proto.fillText
    window.faultMode=null
    window.paintFaults=[]
    window.paintRecoveries=[]
    function snapshot(text) {
      return {text,counter:document.querySelector('#counter')?.textContent,
        active:document.activeElement?.ariaLabel||document.activeElement?.id||document.activeElement?.tagName,
        controls:[...document.querySelectorAll('#access input,#access button')].map(e=>e.ariaLabel)}
    }
    proto.fillText=function(text,...args){
      if(faultMode==='persistent'||(faultMode==='once'&&paintFaults.length===0)){
        paintFaults.push(snapshot(text))
        throw Error('hidden press paint refusal')
      }
      const result=paint.call(this,text,...args)
      if(faultMode&&paintFaults.length)paintRecoveries.push(snapshot(text))
      return result
    }
  },backend)
  await page.goto('http://127.0.0.1/?'+(profile==='font'?'font=1&':'')+mode+'=1',{waitUntil:'domcontentloaded'})
  await page.evaluate(async()=>{await ready})
  await page.waitForFunction(b=>document.querySelector('#status').textContent==='Blood / Wasm / '+b,backend)
  assert.deepEqual(requests,profile==='font'?['/Figtree.ttf']:[])
  return {page,errors}
}
async function firstTab(page,loc){
  await page.keyboard.press('Tab');await focus(page,page.locator('#before'))
  await page.keyboard.press('Tab');await focus(page,loc)
}
async function rows(browser,backend,profile){
  const {page,errors}=await setup(browser,backend,profile,'rows')
  try{
    await firstTab(page,field(page,'Entry 0'))
    for(let i=0;i<4;i++){
      await focus(page,field(page,'Entry '+i))
      await page.keyboard.press('Tab');await focus(page,button(page,'Remove '+i))
      await page.keyboard.press('Tab')
    }
    await focus(page,button(page,'Append'));await geometry(page,button(page,'Append'),268)
    await page.keyboard.press('Enter');await focus(page,field(page,'Entry 4'))
    await geometry(page,field(page,'Entry 4'),268)
    await page.keyboard.insertText('q')
    await page.waitForFunction(()=>document.activeElement?.value==='q')
    await page.keyboard.press('Tab');await focus(page,button(page,'Remove 4'))
    assert.equal(await button(page,'Append').count(),0)
    // No pointer, extra PageDown, synthetic key or hidden DOM proxy.
    await page.keyboard.press('Tab');await focus(page,button(page,'Append'))
    const shown=await geometry(page,button(page,'Append'),268);await greenPixel(page,shown.b)
    await page.keyboard.press('Enter');await focus(page,field(page,'Entry 5'))
    await geometry(page,field(page,'Entry 5'),268)
    assert.equal(await field(page,'Entry 4').inputValue(),'q')
    assert.equal(await field(page,'Entry 6').count(),0)
    assert.deepEqual(errors,[])
    console.log('PASS ROWS',backend,profile,JSON.stringify(shown.b))
  }finally{await page.close()}
}
async function direct(browser,backend,profile,disabled){
  const {page,errors}=await setup(browser,backend,profile,disabled?'disabled':'field')
  try{
    await firstTab(page,field(page,'Name'))
    assert.equal(await button(page,'Apply 0').count(),0)
    await page.keyboard.press('PageDown')
    await focus(page,field(page,'Name'));await geometry(page,field(page,'Name'),0)
    assert.equal(await button(page,'Apply 0').count(),0)
    await page.keyboard.press('Tab')
    if(disabled){
      await focus(page,page.locator('#after'))
      assert.equal(await button(page,'Apply 0').count(),0)
    }else{
      await focus(page,button(page,'Apply 0'))
      const after=await geometry(page,button(page,'Apply 0'),268)
      await greenPixel(page,after.b)
      await page.keyboard.press('Enter');await focus(page,button(page,'Apply 1'))
      await page.keyboard.press('Tab');await focus(page,page.locator('#after'))
      await page.keyboard.press('Shift+Tab');await focus(page,button(page,'Apply 1'))
      await page.keyboard.press('Shift+Tab');await focus(page,field(page,'Name'))
      await geometry(page,field(page,'Name'),0)
      assert.equal(await button(page,'Apply 1').count(),0)
      await page.keyboard.press('Tab');await focus(page,button(page,'Apply 1'))
      await geometry(page,button(page,'Apply 1'),268)
      // Preserve the existing explicit keyboard scrolling path from a real
      // ordinary action and do not force a stationary owner back into place.
      await page.keyboard.press('PageDown');await focus(page,button(page,'Apply 1'))
      await geometry(page,button(page,'Apply 1'),168)
      await page.mouse.move(after.surface.x+75,after.surface.y+150)
      await page.mouse.wheel(0,-500)
      await button(page,'Apply 1').waitFor({state:'detached'})
      await page.evaluate(()=>new Promise(done=>requestAnimationFrame(()=>requestAnimationFrame(done))))
      assert.equal(await button(page,'Apply 1').count(),0)
    }
    assert.deepEqual(errors,[])
    console.log('PASS '+(disabled?'DISABLED':'DIRECT'),backend,profile)
  }finally{await page.close()}
}
async function nested(browser,backend,profile,mode){
  const {page,errors}=await setup(browser,backend,profile,mode)
  try{
    await firstTab(page,button(page,'Outer'))
    const outerBefore=(await geometry(page,button(page,'Outer'),100)).b
    await page.keyboard.press('Tab');await focus(page,field(page,'Name'))
    await geometry(page,field(page,'Name'),150)
    await page.keyboard.press('Tab');await focus(page,button(page,'Inner'))
    const innerBefore=(await geometry(page,button(page,'Inner'),230)).b
    assert.equal(await button(page,'Nested 0').count(),0)
    await geometry(page,button(page,'Done 0'),268)
    await page.keyboard.press('Tab')
    if(mode==='nested'){
      await focus(page,button(page,'Nested 0'))
      const action=(await geometry(page,button(page,'Nested 0'),236)).b
      const outerAfter=(await geometry(page,button(page,'Outer'),38)).b
      const innerAfter=(await geometry(page,button(page,'Inner'),114)).b
      const outerDelta=outerBefore.y-outerAfter.y
      const innerDelta=innerBefore.y-innerAfter.y-outerDelta
      assert.equal(outerDelta,62);assert.equal(innerDelta,54)
      await greenPixel(page,action)
      await page.keyboard.press('Enter');await focus(page,button(page,'Nested 1'))
      // Actual pointer activation is available after, not before, reveal.
      await page.mouse.click(action.x+action.width/2,action.y+action.height/2)
      await focus(page,button(page,'Nested 2'))
      await page.keyboard.press('Tab')
      await focus(page,button(page,'Done 0'))
      await geometry(page,button(page,'Outer'),38)
      await geometry(page,button(page,'Inner'),114)
      await geometry(page,button(page,'Nested 2'),236)
      await page.keyboard.press('Enter');await focus(page,button(page,'Done 1'))
      await page.keyboard.press('Tab');await focus(page,page.locator('#after'))
      console.log('PASS NESTED',backend,profile,JSON.stringify({outerDelta,innerDelta,action}))
    }else{
      await focus(page,button(page,'Done 0'))
      assert.equal(await button(page,'Nested 0').count(),0)
      await geometry(page,button(page,'Outer'),100)
      await geometry(page,button(page,'Inner'),230)
      await page.keyboard.press('Enter');await focus(page,button(page,'Done 1'))
      await page.keyboard.press('Tab');await focus(page,page.locator('#after'))
      assert.equal(await button(page,'Nested 1').count(),0)
      console.log('PASS NESTED REFUSED',backend,profile,mode)
    }
    assert.deepEqual(errors,[])
  }finally{await page.close()}
}
async function composed(browser,backend,profile,mode,wheel){
  const {page,errors}=await setup(browser,backend,profile,mode)
  try{
    await firstTab(page,field(page,'Entry 0'))
    async function key(k,label) {
      await page.keyboard.press(k)
      await page.evaluate(()=>new Promise(done=>requestAnimationFrame(()=>requestAnimationFrame(done))))
      const actual=await page.evaluate(()=>document.activeElement?.ariaLabel||document.activeElement?.id)
      assert.equal(actual,label)
      const target=page.getByLabel(label,{exact:true}),r=await target.boundingBox(),surface=await page.locator('#surface').boundingBox()
      assert(r&&r.y>=surface.y&&r.y+r.height<=surface.y+surface.height&&r.height===32,label)
    }
    for(let i=0;i<6;i++){
      await page.keyboard.insertText(String(i))
      await key('Tab','Remove '+i)
      if(i===5)break
      if(i<3)await key('Tab','Entry '+(i+1))
      else {await key('Tab','Append');await key('Enter','Entry '+(i+1))}
    }
    if(wheel){
      const r=await page.locator('#surface').boundingBox()
      await page.mouse.move(r.x+r.width/2,r.y+r.height/2)
      await page.mouse.wheel(0,1000)
      await page.evaluate(()=>new Promise(done=>requestAnimationFrame(()=>requestAnimationFrame(done))))
    }
    for(let i=5;i>0;i--){
      await key('Shift+Tab','Entry '+i)
      if(i===1){
        const prev=button(page,'Remove 0'), before=await prev.count()
        if(wheel)assert.equal(before,0,'wheel did not hide preceding action')
        console.log('REVERSE',backend,profile,mode,wheel,JSON.stringify({before,focus:await page.evaluate(()=>document.activeElement.ariaLabel)}))
      }
      await key('Shift+Tab','Remove '+(i-1))
    }
    await key('Shift+Tab','Entry 0')
    assert.equal(await field(page,'Entry 0').inputValue(),'0')
    await key('Tab','Remove 0')
    await page.keyboard.press('Enter')
    await page.evaluate(()=>new Promise(done=>requestAnimationFrame(()=>requestAnimationFrame(done))))
    assert.equal(await field(page,'Entry 0').inputValue(),'1','wrong record removed')
    assert.deepEqual(errors,[])
    console.log('PASS COMPOSED',backend,profile,mode,wheel)
  }finally{await page.close()}
}
async function fault(browser,backend,mode){
  const {page}=await setup(browser,backend,'ordinary','field')
  try{
    await firstTab(page,field(page,'Name'))
    assert.equal(await button(page,'Apply 0').count(),0)
    const before=await page.locator('#counter').textContent()
    await page.evaluate(mode=>{window.faultMode=mode},mode)
    // Separate the rejecting keydown from keyup and the next accepted frame.
    await page.keyboard.down('Tab')
    await page.waitForFunction(()=>window.paintFaults.length>0)
    let faults=await page.evaluate(()=>window.paintFaults)
    assert.equal(faults[0].active,'Name')
    assert.equal(faults[0].counter,before)
    assert.deepEqual(faults[0].controls,['Name'])
    assert.equal(faults[0].text,'Apply 0')
    await page.keyboard.up('Tab')
    await focus(page,page.locator('#after'))
    await page.evaluate(()=>new Promise(done=>requestAnimationFrame(()=>requestAnimationFrame(done))))
    if(mode==='persistent'||!process.argv.includes('--presentation-gap')){
      assert.match(await page.locator('#error').textContent(),/hidden press paint refusal/)
    }else{
      // The opt-in presentation-gap successor explicitly clears a rejected
      // status only after its later healthy accepted frame. Earlier profiles
      // keep their original error contract, including successful repaint.
      assert.equal(await page.locator('#status').textContent(),'Blood / Wasm / '+backend)
      assert.equal(await page.locator('#error').textContent(),'')
      assert.equal(await page.locator('#error').evaluate(e=>e.hidden),true)
    }
    const after=await page.locator('#counter').textContent()
    const recovered=await page.evaluate(()=>window.paintRecoveries)
    faults=await page.evaluate(()=>window.paintFaults)
    if(mode==='persistent'){
      for(const f of faults){assert.equal(f.counter,before);assert.deepEqual(f.controls,['Name'])}
      assert.equal(after,before)
      assert.equal(recovered.length,0)
      assert.equal(await button(page,'Apply 0').count(),0)
    }else{
      // The browser's actual focus-out can yield a new successful paint.
      // The old error text remains, but the new accepted counter and actual
      // pixels establish that this proxy was not exposed by the refused frame.
      assert.equal(faults.length,1)
      assert.ok(Number(after.split(' ')[0])>Number(before.split(' ')[0]))
      assert.ok(recovered.some(f=>f.text==='Apply 0'&&f.counter===before))
      const visible=await geometry(page,button(page,'Apply 0'),268)
      await greenPixel(page,visible.b)
    }
    await page.keyboard.press('Enter')
    await focus(page,page.locator('#after'))
    assert.equal(await page.locator('#counter').textContent(),after)
    assert.equal(await button(page,'Apply 1').count(),0)
    assert.equal(await button(page,'Apply 0').count(),mode==='persistent'?0:1)
    console.log('PASS FAULT/EXIT',backend,mode,JSON.stringify({before,after,throws:faults.length,successfulFills:recovered.length}))
  }finally{await page.close()}
}
(async()=>{
  const browser=await chromium.launch({executablePath:process.env.CHROME,headless:true,
    args:['--disable-background-networking','--no-first-run','--enable-gpu','--use-angle=metal']})
  try{
    console.log(browser.version())
    if(process.argv.includes('--composed-only')){
      let failures=0
      for(const backend of ['Canvas 2D','WebGPU'])for(const profile of ['ordinary','font'])
        for(const [mode,wheel] of [['leaf',true],['composed',false],['composed',true]]){
          try{await composed(browser,backend,profile,mode,wheel)}
          catch(e){console.error('FAIL COMPOSED',backend,profile,mode,wheel,e.message);failures++}
        }
      if(failures)process.exitCode=1
      return
    }
    const nestedOnly=process.argv.includes('--nested-only')
    if(!nestedOnly){
      if(!process.argv.includes('--fault-only')){
        for(const backend of ['Canvas 2D','WebGPU'])for(const profile of ['ordinary','font']){
          await rows(browser,backend,profile)
          await direct(browser,backend,profile,false)
          await direct(browser,backend,profile,true)
        }
      }
      for(const backend of ['Canvas 2D','WebGPU'])for(const mode of ['once','persistent'])await fault(browser,backend,mode)
    }
    if(nestedOnly||process.argv.includes('--include-nested')){
      for(const backend of ['Canvas 2D','WebGPU'])for(const profile of ['ordinary','font'])
        for(const mode of ['nested','nested-impossible','nested-disabled'])await nested(browser,backend,profile,mode)
    }
  }finally{await browser.close()}
})().catch(e=>{console.error(e);process.exitCode=1})
