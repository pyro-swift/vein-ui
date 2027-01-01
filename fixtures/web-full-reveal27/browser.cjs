const assert=require('node:assert/strict')
const path=require('node:path')
const {chromium}=require(process.env.PLAYWRIGHT_MODULE||'playwright-core')
const root=path.resolve(process.argv[2])
const red=process.argv.includes('--red')
const near=(a,b)=>assert.ok(Math.abs(a-b)<.05,JSON.stringify({a,b}))
const active=(page,name)=>page.waitForFunction(n=>document.activeElement?.ariaLabel===n,name)
const field=(page,i)=>page.getByRole('textbox',{name:'Entry '+i,exact:true})

async function setup(browser,backend,profile,mode,width=358) {
  const page=await browser.newPage({viewport:{width,height:580},deviceScaleFactor:1,reducedMotion:'reduce'})
  page.setDefaultTimeout(5000)
  const site=path.join(root,profile),registered=profile==='font',requests=[],errors=[]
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
    const proto=CanvasRenderingContext2D.prototype,paint=proto.fillText,measure=proto.measureText
    window.actualPaintFonts=new Set()
    window.actualMeasureFonts=new Set()
    window.failNextPaint=false
    proto.fillText=function(text,...args) {
      if(window.failNextPaint){window.failNextPaint=false;throw Error('reveal paint refusal')}
      if(text)actualPaintFonts.add(this.font)
      return paint.call(this,text,...args)
    }
    proto.measureText=function(text,...args) {
      if(text)actualMeasureFonts.add(this.font)
      return measure.call(this,text,...args)
    }
  },backend)
  const query=new URLSearchParams()
  if(registered)query.set('font','1')
  if(mode!=='insert')query.set(mode,'1')
  await page.goto('http://127.0.0.1/?'+query.toString(),{waitUntil:'domcontentloaded'})
  await page.evaluate(async()=>{await ready})
  await page.waitForFunction(b=>document.querySelector('#status').textContent==='Blood / Wasm / '+b,backend)
  assert.deepEqual(requests,registered?['/Figtree.ttf']:[])
  const actual=await page.evaluate(()=>({paint:[...actualPaintFonts],measure:[...actualMeasureFonts],loaded:[...document.fonts].filter(f=>f.status==='loaded').map(f=>f.family)}))
  const fonts=[...actual.paint,...actual.measure]
  // Identity of the actual dependency is mandatory. Paint/measure witnesses
  // are supplementary because the renderer may use an offscreen glyph atlas.
  assert.equal(actual.loaded.some(f=>f.includes('BloodFace')),registered)
  if(fonts.length)assert.equal(fonts.some(f=>f.includes('BloodFace')),registered)
  return {page,errors,actual}
}
async function click(page,locator) {
  await locator.waitFor()
  const r=await locator.boundingBox()
  assert.ok(r&&r.width>0&&r.height>0)
  await page.mouse.click(r.x+r.width/2,r.y+r.height/2)
}
async function checkField(page,i,{bottom=true,value=null}={}) {
  const el=field(page,i)
  await active(page,'Entry '+i)
  await page.waitForFunction(n=>{
    const e=document.querySelector('input[aria-label="'+n+'"]')
    return e && !e.dataset.offscreen && Math.abs(e.getBoundingClientRect().height-32)<.05
  },'Entry '+i)
  assert.equal(await el.getAttribute('aria-required'),'true')
  const b=await el.boundingBox(),p=await page.locator('#surface').boundingBox()
  near(b.height,32)
  assert.ok(b.y>=p.y+32-.05&&b.y+b.height<=p.y+p.height+.05)
  if(bottom)near(b.y+b.height,p.y+p.height)
  if(value!==null)assert.equal(await el.inputValue(),value)
  return b
}
async function insert(browser,backend,profile,width) {
  const {page,errors,actual}=await setup(browser,backend,profile,'insert',width)
  try {
    assert.equal(await field(page,4).count(),0)
    await click(page,page.getByRole('button',{name:'Append',exact:true}))
    const b=await checkField(page,4)
    await page.keyboard.insertText('q')
    await page.waitForFunction(()=>document.activeElement?.value==='q'&&!document.activeElement?.hasAttribute('aria-invalid'))
    assert.equal(await field(page,4).inputValue(),'q')
    // The visible semantic field actually owns a pointer route and editing.
    await click(page,field(page,4));await active(page,'Entry 4')
    assert.equal(await field(page,4).inputValue(),'q')
    assert.equal(await field(page,5).count(),0)
    assert.deepEqual(errors,[])
    console.log('PASS INSERT',backend,profile,width,JSON.stringify({box:b,fontIdentity:actual}))
  } finally {await page.close()}
}
async function tab(browser,backend,profile,width) {
  const {page,errors}=await setup(browser,backend,profile,'tab',width)
  try {
    assert.equal(await field(page,4).count(),0);assert.equal(await field(page,5).count(),0)
    await click(page,field(page,0));await active(page,'Entry 0')
    for(let i=1;i<4;i++){await page.keyboard.press('Tab');await active(page,'Entry '+i)}
    assert.equal(await field(page,4).count(),0)
    // The next field is wholly clipped: if the optional handoff is armed,
    // modifiers and composition still must not consume a synthetic keydown.
    const blocked=await field(page,3).evaluate(e=>[
      new KeyboardEvent('keydown',{key:'Tab',ctrlKey:true,bubbles:true,cancelable:true}),
      new KeyboardEvent('keydown',{key:'Tab',metaKey:true,bubbles:true,cancelable:true}),
      new KeyboardEvent('keydown',{key:'Tab',altKey:true,bubbles:true,cancelable:true}),
      new KeyboardEvent('keydown',{key:'Tab',isComposing:true,bubbles:true,cancelable:true})
    ].map(k=>{e.dispatchEvent(k);return k.defaultPrevented}))
    assert.deepEqual(blocked,[false,false,false,false])
    await page.keyboard.press('Tab')
    if(red){
      const obs=await page.evaluate(()=>({active:document.activeElement?.ariaLabel??document.activeElement?.id,hidden:!!document.querySelector('input[aria-label="Entry 4"]')}))
      console.log('RED TAB',JSON.stringify(obs))
      assert.ok(obs.active==='Entry 4'&&obs.hidden,'ordinary Tab skipped a fully clipped field')
    }
    await checkField(page,4)
    assert.equal(await field(page,5).count(),0)
    await page.keyboard.press('Tab');const last=await checkField(page,5)
    await page.keyboard.insertText('t');await page.waitForFunction(()=>document.activeElement?.value==='t')
    assert.equal(await field(page,5).inputValue(),'t')
    // Manual wheel may park the already focused editor; it must not reveal
    // a new hidden control or make this parked editor pointer-active.
    const p=await page.locator('#surface').boundingBox()
    await page.mouse.move(p.x+30,p.y+100);await page.mouse.wheel(0,-500)
    const parked=page.locator('#access input[aria-label="Entry 5"][data-offscreen="1"]')
    await parked.waitFor({state:"attached"});await active(page,'Entry 5')
    assert.equal(await parked.evaluate(e=>getComputedStyle(e).pointerEvents),'none')
    assert.equal(await field(page,4).count(),0)
    await page.evaluate(()=>new Promise(done=>requestAnimationFrame(()=>requestAnimationFrame(done))))
    assert.equal(await parked.count(),1)
    await page.keyboard.press('Shift+Tab');await checkField(page,4)
    await page.keyboard.press('Tab');await checkField(page,5,{value:'t'})
    assert.deepEqual(await field(page,5).boundingBox(),last)
    // At the actual end of the surface, do not wrap to an earlier hidden item.
    await page.keyboard.press('Tab')
    await page.waitForFunction(()=>document.activeElement?.id==='after')
    await page.getByRole('button',{name:'Append',exact:true}).focus()
    await page.keyboard.press('Shift+Tab')
    // The established host may expose the surface container as a native
    // focus stop; it is not a hidden field or an engine wrap.
    if(await page.evaluate(()=>document.activeElement?.id==='surface'))await page.keyboard.press('Shift+Tab')
    await page.waitForFunction(()=>document.activeElement?.id==='before')
    assert.deepEqual(errors,[])
    console.log('PASS TAB',backend,profile,width,JSON.stringify(last))
  } finally {await page.close()}
}
async function disabled(browser,backend,profile,width) {
  const {page,errors}=await setup(browser,backend,profile,'disabled',width)
  try {
    const f=field(page,3)
    await click(page,f);await active(page,'Entry 3')
    assert.equal(await field(page,4).count(),0)
    // Modified and composition-marked synthetic keydowns are negative controls
    // only; actual navigation above uses real browser keyboard actions.
    const intercepted=await f.evaluate(e=>[
      new KeyboardEvent('keydown',{key:'Tab',ctrlKey:true,bubbles:true,cancelable:true}),
      new KeyboardEvent('keydown',{key:'Tab',isComposing:true,bubbles:true,cancelable:true})
    ].map(k=>{e.dispatchEvent(k);return k.defaultPrevented}))
    assert.deepEqual(intercepted,[false,false])
    await page.keyboard.press('Tab')
    await page.waitForFunction(()=>document.activeElement?.id==='after')
    assert.equal(await field(page,4).count(),0)
    assert.deepEqual(errors,[])
    console.log('PASS DISABLED/EXIT',backend,profile,width)
  } finally {await page.close()}
}
async function fault(browser) {
  const {page}=await setup(browser,'Canvas 2D','ordinary','tab')
  try {
    await click(page,field(page,0));await active(page,'Entry 0')
    for(let i=1;i<4;i++){await page.keyboard.press('Tab');await active(page,'Entry '+i)}
    assert.equal(await field(page,4).count(),0)
    await page.evaluate(()=>{window.failNextPaint=true})
    await page.keyboard.press('Tab')
    await page.waitForFunction(()=>!window.failNextPaint)
    const obs=await page.evaluate(()=>({active:document.activeElement?.ariaLabel??document.activeElement?.id,
      error:document.querySelector('#error')?.textContent}))
    assert.match(obs.error||'',/reveal paint refusal/)
    assert.notEqual(obs.active,'Entry 4')
    // The invalidated handoff cannot retain the browser indefinitely.
    if(obs.active!=='after')await page.keyboard.press('Tab')
    await page.waitForFunction(()=>document.activeElement?.id==='after')
    console.log('PASS FAULT/EXIT',JSON.stringify(obs))
  } finally {await page.close()}
}
async function main(){
  const browser=await chromium.launch({executablePath:process.env.CHROME,headless:true,
    args:['--disable-background-networking','--no-first-run','--enable-gpu','--use-angle=metal']})
  try{
    console.log(browser.version())
    if(red){await insert(browser,'Canvas 2D','ordinary',358);await tab(browser,'Canvas 2D','ordinary',358);throw Error('Expected red Tab to fail')}
    for(const backend of ['Canvas 2D','WebGPU'])for(const profile of ['ordinary','font']){
      const width=backend==='Canvas 2D'?358:700
      await insert(browser,backend,profile,width)
      await tab(browser,backend,profile,width)
      await disabled(browser,backend,profile,width)
    }
    await fault(browser)
  }finally{await browser.close()}
}
main().catch(e=>{console.error(e);process.exitCode=1})
