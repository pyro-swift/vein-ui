const assert=require('node:assert/strict')
const path=require('node:path')
const {chromium}=require(process.env.PLAYWRIGHT_MODULE||'playwright-core')
const site=path.resolve(process.argv[2]),registered=process.argv.includes('--font')
const faultOnly=process.argv.includes('--fault')
const persistentFault=process.argv.includes('--fault-persistent')
const gapProof=process.argv.includes('--gap')
const loc=(page,name)=>page.locator('#surface [aria-label="'+name+'"]')
const active=page=>page.evaluate(()=>document.activeElement?.ariaLabel??document.activeElement?.id)
async function point(page,name){
  const r=await loc(page,name).boundingBox()
  assert.ok(r&&r.width>0&&r.height>0)
  return {x:r.x+r.width/2,y:r.y+r.height/2}
}
const clickPoint=(page,p)=>page.mouse.click(p.x,p.y)
async function click(page,name){await clickPoint(page,await point(page,name))}
async function setup(browser,backend,mode){
  const page=await browser.newPage({viewport:{width:620,height:560},deviceScaleFactor:1,reducedMotion:'reduce'})
  page.setDefaultTimeout(4000)
  const errors=[],requests=[]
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
    const proto=CanvasRenderingContext2D.prototype,measure=proto.measureText,paint=proto.fillText
    window.fontWitness=new Set()
    window.failNextPaint=false
    window.failPersistentPaint=false
    window.failedPainters=0
    window.paintCalls=0
    window.lastPointerId=null
    window.addEventListener('pointerdown',e=>{window.lastPointerId=e.pointerId},{capture:true})
    proto.measureText=function(text,...args){if(text)fontWitness.add(this.font);return measure.call(this,text,...args)}
    proto.fillText=function(text,...args){
      window.paintCalls++
      if(window.failNextPaint||window.failPersistentPaint){window.failNextPaint=false;window.failedPainters++;throw Error('modal authority paint refusal')}
      if(text)fontWitness.add(this.font)
      return paint.call(this,text,...args)
    }
  },backend)
  await page.goto('http://127.0.0.1/?mode='+mode+(registered?'&font=1':''),{waitUntil:'domcontentloaded'})
  await page.evaluate(async()=>{await ready})
  await page.waitForFunction(b=>document.querySelector('#status').textContent==='Blood / Wasm / '+b,backend)
  assert.deepEqual(requests,registered?['/Figtree.ttf']:[])
  const fonts=await page.evaluate(()=>({actual:[...fontWitness],loaded:[...document.fonts].filter(f=>f.status==='loaded').map(f=>f.family)}))
  assert.equal(fonts.loaded.some(f=>f.includes('BloodFace')),registered)
  if(fonts.actual.length) assert.equal(fonts.actual.some(f=>f.includes('BloodFace')),registered)
  const cdp=await page.context().newCDPSession(page)
  const snap=async()=>{
    const dom=await page.evaluate(()=>({inert:document.querySelector('#access').inert,
      hidden:document.querySelector('#access').getAttribute('aria-hidden'),
      modal:!!document.querySelector('#surface [aria-modal="true"]'),
      active:document.activeElement?.ariaLabel??document.activeElement?.id,
      accepted:document.querySelector('#counter').textContent,failedPainters:window.failedPainters,
      status:document.querySelector('#status').textContent,error:document.querySelector('#error').textContent,
      errorHidden:document.querySelector('#error').hidden,
      names:[...document.querySelectorAll('#surface [aria-label]')].map(e=>e.getAttribute('aria-label'))}))
    const {nodes}=await cdp.send('Accessibility.getFullAXTree')
    return {dom,ax:nodes.filter(n=>!n.ignored&&n.name?.value).map(n=>({name:n.name.value,role:n.role?.value}))}
  }
  return {page,errors,fonts,snap}
}
async function normal(browser,backend,mode){
  const {page,errors,fonts,snap}=await setup(browser,backend,mode)
  try{
    const base=await point(page,'Base action 0')
    await click(page,'Open dialog')
    await page.waitForFunction(()=>document.activeElement?.ariaLabel==='Modal action 0')
    const opened=await snap(),modal=mode!==0
    assert.equal(opened.dom.inert,modal)
    assert.equal(opened.dom.modal,modal)
    assert.equal(opened.ax.some(n=>n.name==='Base action 0'),!modal)
    assert.equal(opened.ax.some(n=>n.name==='Lower 0'),!modal)
    assert(opened.ax.some(n=>n.name==='Upper 0'&&n.role==='button'))
    if(modal){
      const admitted=new Set(['Modal action 0','Close dialog','Upper 0'])
      for(let i=0;i<7;i++){await page.keyboard.press('Tab');assert(admitted.has(await active(page)))}
      for(let i=0;i<7;i++){await page.keyboard.press('Shift+Tab');assert(admitted.has(await active(page)))}
      assert.equal(await active(page),'Modal action 0','reverse traversal must restore the starting owner')
      await page.keyboard.press('Enter')
      await loc(page,'Modal action 1').waitFor({state:'attached'})
      assert.equal(await loc(page,'Modal action 2').count(),0,'keyboard activation dispatched twice')
      const before=await active(page)
      await clickPoint(page,base)
      assert.equal(await active(page),before,'blocked pointer cleared allowed modal focus')
      assert.equal(await loc(page,'Base action 1').count(),0)
    }else{
      await clickPoint(page,base)
      await loc(page,'Base action 1').waitFor({state:'attached'})
      await click(page,'Lower 0')
      await loc(page,'Lower 1').waitFor({state:'attached'})
    }
    await click(page,modal?'Modal action 1':'Modal action 0')
    await loc(page,modal?'Modal action 2':'Modal action 1').waitFor({state:'attached'})
    await click(page,'Upper 0')
    await loc(page,'Upper 1').waitFor({state:'attached'})
    await click(page,'Close dialog')
    await page.waitForFunction(()=>document.activeElement?.ariaLabel==='Open dialog')
    const closed=await snap()
    assert.equal(closed.dom.inert,false)
    assert.equal(closed.dom.modal,false)
    assert(closed.ax.some(n=>n.name===(modal?'Base action 0':'Base action 1')))
    assert.equal(await loc(page,'Modal action 1').count()+await loc(page,'Modal action 2').count(),0)
    assert.deepEqual(errors,[])
    console.log('PASS ACTUAL MODAL',backend,registered?'font':'ordinary',mode,JSON.stringify({opened,closed,fonts}))
  }finally{await page.close()}
}
async function fault(browser){
  const {page,snap}=await setup(browser,'Canvas 2D',1)
  try{
    const base=await point(page,'Base action 0'),open=await point(page,'Open dialog')
    await page.mouse.move(open.x,open.y);await page.mouse.down()
    await page.evaluate(()=>{window.failNextPaint=true});await page.mouse.up()
    await page.waitForFunction(()=>!window.failNextPaint)
    const error=await page.locator('#error').textContent()
    assert.match(error,/modal authority paint refusal/)
    const rejected=await snap()
    assert.equal(rejected.dom.inert,false)
    assert(rejected.dom.names.includes('Base action 0')&&!rejected.dom.names.includes('Modal action 0'))
    // The old accepted visible base action should not be revoked by the
    // rejected modal presentation. This is a real pointer, not a DOM action.
    await clickPoint(page,base)
    await page.evaluate(()=>new Promise(done=>requestAnimationFrame(()=>requestAnimationFrame(done))))
    const next=await snap()
    if(await loc(page,'Close dialog').count())await click(page,'Close dialog')
    const returned=await snap()
    console.log('FAULT NEXT ACTION',JSON.stringify({error,rejected,next,returned}))
    assert(returned.dom.names.includes('Base action 1'),'rejected modal revoked the old displayed base pointer')
  }finally{await page.close()}
}
async function continuousFault(browser){
  // Derive the candidate's pointer position from an actual successful
  // surface at the same size, never from an assumed layout.
  const oracle=await setup(browser,'Canvas 2D',1)
  let future
  try{
    await click(oracle.page,'Open dialog')
    await oracle.page.waitForFunction(()=>document.activeElement?.ariaLabel==='Modal action 0')
    future=await point(oracle.page,'Modal action 0')
  }finally{await oracle.page.close()}
  const {page,snap}=await setup(browser,'Canvas 2D',1)
  try{
    const base=await point(page,'Base action 0'),open=await point(page,'Open dialog')
    await page.mouse.move(open.x,open.y);await page.mouse.down()
    const serial=await page.evaluate(()=>{
      window.failPersistentPaint=true
      return document.querySelector('#counter').textContent
    })
    const unchanged=observed=>{
      assert.equal(observed.dom.accepted,serial,'candidate unexpectedly accepted during refusal')
      assert.equal(observed.dom.inert,false)
      assert.equal(observed.dom.modal,false)
      assert(observed.dom.names.includes('Base action 0'))
      assert(!observed.dom.names.some(n=>n.startsWith('Modal action ')))
      assert(!observed.ax.some(n=>n.name.startsWith('Modal action ')))
    }
    await page.mouse.up()
    const rejected=await snap()
    unchanged(rejected)
    assert.match(await page.locator('#error').textContent(),/modal authority paint refusal/)
    assert(rejected.dom.failedPainters>0)
    // Keep paint failing through every pointer event. A move must not
    // silently accept the modal just before the click.
    await page.mouse.move(future.x,future.y)
    const moved=await snap();unchanged(moved)
    await page.mouse.down()
    const pressed=await snap();unchanged(pressed)
    assert(pressed.dom.failedPainters>moved.dom.failedPainters)
    await page.mouse.up()
    const released=await snap();unchanged(released)
    assert(released.dom.failedPainters>pressed.dom.failedPainters)
    // The first successful subsequent frame is requested by an unrelated
    // pointer move, never a press or release at the candidate coordinates.
    await page.evaluate(()=>{window.failPersistentPaint=false})
    await page.mouse.move(base.x,base.y)
    await page.waitForFunction(()=>document.querySelector('#access').inert)
    const recovered=await snap()
    assert.notEqual(recovered.dom.accepted,serial)
    const hiddenDispatched=recovered.dom.names.includes('Modal action 1')
    console.log('PERSISTENT FAULT TRACE',JSON.stringify({future,serial,rejected,moved,pressed,released,recovered,hiddenDispatched}))
    assert(!hiddenDispatched,'unpresented modal action ran during persistent paint refusal')
    assert(recovered.dom.names.includes('Modal action 0'))
  }finally{await page.close()}
}
const failureMessage=/modal authority paint refusal/
const size=(page,height)=>page.evaluate(h=>{document.querySelector('#surface').style.height=h+'px'},height)
async function verifyStopped(page,backend,mode){
  const before=await page.evaluate(async()=>{
    const stop=await ready;stop();stop()
    return {serial:document.querySelector('#counter').textContent,paint:window.paintCalls}
  })
  await page.mouse.click(50,41)
  await page.keyboard.press('Enter')
  await size(page,346)
  await page.evaluate(()=>new Promise(done=>requestAnimationFrame(()=>requestAnimationFrame(done))))
  const after=await page.evaluate(()=>({
    serial:document.querySelector('#counter').textContent,paint:window.paintCalls,
    names:document.querySelectorAll('#access [aria-label]').length,
    overlays:document.querySelectorAll('#overlay,#overlay-labels,#access-overlay').length,
    faces:[...document.fonts].filter(f=>f.family.includes('BloodFace')).length
  }))
  assert.deepEqual(after,{...before,names:0,overlays:0,faces:0})
  await page.evaluate(async({mode,registered})=>{
    const {start}=await import('./host.js')
    const opts={initialState:mode+(registered?4:0)}
    if(registered)opts.fonts=[{face:16,url:'Figtree.ttf',weight:500,range:[300,900]}]
    window.ready=start(opts);await ready
  },{mode,registered})
  await page.waitForFunction(b=>document.querySelector('#status').textContent==='Blood / Wasm / '+b,backend)
  await loc(page,'Base action 0').waitFor({state:'attached'})
  await click(page,'Base action 0')
  await loc(page,'Base action 1').waitFor({state:'attached'})
  await page.evaluate(async()=>{(await ready)()})
}
async function gapModal(browser,backend){
  const oracle=await setup(browser,backend,1)
  let future
  try{
    await click(oracle.page,'Open dialog')
    await oracle.page.waitForFunction(()=>document.activeElement?.ariaLabel==='Modal action 0')
    future=await point(oracle.page,'Modal action 0')
  }finally{await oracle.page.close()}
  const {page,snap,errors}=await setup(browser,backend,1)
  try{
    const open=await point(page,'Open dialog')
    await page.mouse.move(open.x,open.y);await page.mouse.down()
    const serial=await page.evaluate(()=>{
      window.failPersistentPaint=true
      return document.querySelector('#counter').textContent
    })
    const unchanged=observed=>{
      assert.equal(observed.dom.accepted,serial)
      assert.equal(observed.dom.inert,false)
      assert.equal(observed.dom.modal,false)
      assert.match(observed.dom.error,failureMessage)
      assert(observed.dom.names.includes('Base action 0'))
      assert(!observed.dom.names.some(n=>n.startsWith('Modal action ')))
      assert(!observed.ax.some(n=>n.name.startsWith('Modal action ')))
    }
    await page.mouse.up()
    const rejected=await snap();unchanged(rejected)
    await page.mouse.move(future.x,future.y)
    const moved=await snap();unchanged(moved)
    await page.mouse.down()
    const pressed=await snap();unchanged(pressed)
    await page.mouse.up()
    const released=await snap();unchanged(released)
    await loc(page,'Open dialog').focus()
    await page.keyboard.down('Enter');await page.keyboard.down('Enter');await page.keyboard.up('Enter')
    const repeated=await snap();unchanged(repeated)
    const input=loc(page,'Base input')
    assert.equal(await input.evaluate(e=>e.readOnly),true)
    await input.focus();await page.keyboard.insertText('stale')
    assert.equal(await input.inputValue(),'')
    await page.mouse.wheel(0,120)
    await page.getByRole('button',{name:'After surface',exact:true}).click()
    const editedAndBlurred=await snap();unchanged(editedAndBlurred)
    await size(page,341)
    await page.waitForFunction(n=>window.failedPainters>n,editedAndBlurred.dom.failedPainters)
    const resizeRejected=await snap();unchanged(resizeRejected)
    await page.evaluate(()=>{window.failPersistentPaint=false})
    await size(page,342)
    await page.waitForFunction(()=>document.querySelector('#access').inert)
    const recovered=await snap()
    assert.notEqual(recovered.dom.accepted,serial)
    assert(recovered.dom.names.includes('Modal action 0'))
    assert(!recovered.dom.names.includes('Modal action 1'))
    assert.deepEqual([recovered.dom.status,recovered.dom.error,recovered.dom.errorHidden],
      ['Blood / Wasm / '+backend,'',true])
    await click(page,'Modal action 0')
    await loc(page,'Modal action 1').waitFor({state:'attached'})
    await click(page,'Close dialog')
    await loc(page,'Base action 0').waitFor({state:'attached'})
    assert.equal(await loc(page,'Base input').inputValue(),'')
    assert.equal(await loc(page,'Base input').evaluate(e=>e.readOnly),false)
    await verifyStopped(page,backend,1)
    assert.deepEqual(errors,[])
    console.log('PASS GAP MODAL',backend,registered?'font':'ordinary',
      JSON.stringify({serial,rejected:rejected.dom,moved:moved.dom,pressed:pressed.dom,released:released.dom,
        repeated:repeated.dom,editedAndBlurred:editedAndBlurred.dom,resizeRejected:resizeRejected.dom,recovered:recovered.dom}))
  }finally{await page.close()}
}
async function gapHeld(browser,backend){
  const {page,snap,errors}=await setup(browser,backend,0)
  try{
    const base=await point(page,'Base action 0')
    await page.mouse.move(base.x,base.y)
    const serial=await page.evaluate(()=>{
      window.failPersistentPaint=true
      return document.querySelector('#counter').textContent
    })
    // Refuse the Down frame after the host has acquired pointer capture.
    await page.mouse.down()
    const rejected=await snap()
    assert.equal(rejected.dom.accepted,serial)
    assert.match(rejected.dom.error,failureMessage)
    assert.equal(await page.evaluate(()=>document.querySelector('#surface').hasPointerCapture(window.lastPointerId)),false)
    await page.evaluate(()=>{window.failPersistentPaint=false})
    await size(page,341)
    await page.waitForFunction(s=>document.querySelector('#counter').textContent!==s,serial)
    const recovered=await snap()
    assert.equal(recovered.dom.errorHidden,true)
    // Physical Up from the failed, released capture is still outstanding.
    await page.mouse.up()
    await page.evaluate(()=>new Promise(done=>requestAnimationFrame(done)))
    assert.equal(await loc(page,'Base action 1').count(),0)
    await click(page,'Base action 0')
    await loc(page,'Base action 1').waitFor({state:'attached'})
    assert.equal(await loc(page,'Base action 2').count(),0)
    // Also let a Down itself request a successful recovery: it must not
    // establish a new press whose following Up becomes a deferred click.
    await page.mouse.move(base.x,base.y+40)
    const secondSerial=await page.evaluate(()=>{
      window.failPersistentPaint=true
      return document.querySelector('#counter').textContent
    })
    await page.mouse.move(base.x,base.y)
    const movedRejected=await snap()
    assert.equal(movedRejected.dom.accepted,secondSerial)
    assert.match(movedRejected.dom.error,failureMessage)
    await page.evaluate(()=>{window.failPersistentPaint=false})
    await page.mouse.down()
    const downRecovered=await snap()
    assert.notEqual(downRecovered.dom.accepted,secondSerial)
    assert(downRecovered.dom.names.includes('Base action 1'))
    assert.equal(await page.evaluate(()=>document.querySelector('#surface').hasPointerCapture(window.lastPointerId)),false)
    await page.mouse.up()
    assert.equal(await loc(page,'Base action 2').count(),0)
    await click(page,'Base action 1')
    await loc(page,'Base action 2').waitFor({state:'attached'})
    assert.equal(await loc(page,'Base action 3').count(),0)
    assert.deepEqual(errors,[])
    console.log('PASS GAP HELD',backend,registered?'font':'ordinary',JSON.stringify({rejected:rejected.dom,recovered:recovered.dom,movedRejected:movedRejected.dom,downRecovered:downRecovered.dom}))
  }finally{await page.close()}
}
async function gapIme(browser,backend){
  const {page,snap,errors}=await setup(browser,backend,0)
  try{
    const field=loc(page,'Base input')
    await field.focus()
    await page.keyboard.insertText('seed')
    await page.waitForFunction(()=>document.querySelector('[aria-label="Base input"]').value==='seed')
    const cdp=await page.context().newCDPSession(page)
    await cdp.send('Input.imeSetComposition',{text:'候補',selectionStart:2,selectionEnd:2})
    assert.equal(await field.evaluate(e=>e.isComposing()),true)
    assert((await field.inputValue()).includes('候補'))
    const serial=await page.evaluate(()=>{
      window.failPersistentPaint=true
      return document.querySelector('#counter').textContent
    })
    await size(page,341)
    await page.waitForFunction(()=>window.failedPainters>0)
    const rejected=await snap()
    assert.equal(rejected.dom.accepted,serial)
    assert.equal(await field.evaluate(e=>e.readOnly),true)
    assert.equal(await field.evaluate(e=>e.isComposing()),false)
    assert.equal(await field.inputValue(),'seed')
    // Deliver a genuine native text event while the prior composition is
    // no longer accepted. It may not become a queued model edit.
    await page.keyboard.insertText('stale')
    assert.equal(await field.inputValue(),'seed')
    await page.evaluate(()=>{window.failPersistentPaint=false})
    await size(page,342)
    await page.waitForFunction(s=>document.querySelector('#counter').textContent!==s,serial)
    const recovered=await snap()
    assert.equal(recovered.dom.errorHidden,true)
    assert.equal(await field.evaluate(e=>e.readOnly),false)
    assert.equal(await field.inputValue(),'seed')
    await field.focus()
    await page.keyboard.insertText('!')
    assert.equal(await field.inputValue(),'seed!')
    assert.deepEqual(errors,[])
    console.log('PASS GAP IME',backend,registered?'font':'ordinary',JSON.stringify({rejected:rejected.dom,recovered:recovered.dom}))
  }finally{await page.close()}
}
async function main(){
  const browser=await chromium.launch({executablePath:process.env.CHROME,headless:true,
    args:['--disable-background-networking','--no-first-run','--enable-gpu','--use-angle=metal']})
  try{
    console.log(browser.version())
    if(gapProof)for(const backend of ['Canvas 2D','WebGPU']){
      await gapModal(browser,backend)
      await gapHeld(browser,backend)
      await gapIme(browser,backend)
    }
    else if(persistentFault)await continuousFault(browser)
    else if(faultOnly)await fault(browser)
    else for(const backend of ['Canvas 2D','WebGPU'])for(const mode of [0,1,2])await normal(browser,backend,mode)
  }finally{await browser.close()}
}
main().catch(e=>{console.error(e);process.exitCode=1})
