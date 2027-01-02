const assert=require('node:assert/strict'),path=require('node:path')
const {chromium}=require(process.env.PLAYWRIGHT_MODULE||'playwright-core')
const site=path.resolve(process.argv[2]),strict=process.argv.includes('--strict'),registered=process.argv.includes('--font')
const hostOverride=process.argv.includes('--host-override')?path.resolve(process.argv[process.argv.indexOf('--host-override')+1]):null
const oldHost=null
const loc=(p,n)=>p.locator('#surface [aria-label="'+n+'"]')
async function run(browser,backend){
 const page=await browser.newPage({viewport:{width:520,height:340},reducedMotion:'reduce'})
 page.setDefaultTimeout(3500)
 const errors=[];page.on('pageerror',e=>errors.push(e.message))
 await page.route('**/*',route=>{
  const {origin,pathname}=new URL(route.request().url())
  if(origin!=='http://127.0.0.1')return route.abort()
  if(pathname==='/')return route.fulfill({path:path.join(site,'index.html')})
  if(pathname==='/host.js'&&(oldHost||hostOverride))return route.fulfill({path:oldHost||hostOverride})
  if(!/^\/[\w-]+\.(js|wasm|wgsl|ttf)$/.test(pathname))return route.abort()
  return route.fulfill({path:path.join(site,pathname)})
 })
 if(backend==='Canvas 2D')await page.addInitScript(()=>{if(navigator.gpu)navigator.gpu.requestAdapter=async()=>null})
 try{
  await page.goto('http://127.0.0.1/'+(registered?'?font=1':''))
  await page.evaluate(async()=>{await ready})
  if(oldHost){
   await page.locator('#error').filter({hasText:'Invalid passive group relation'}).waitFor({state:'visible'})
   assert.equal(await page.locator('#surface input').count(),0)
   console.log('PASS preceding host refused numeric record',backend);return
  }
  await page.waitForFunction(b=>document.querySelector('#status').textContent==='Blood / Wasm / '+b,backend)
  if(registered)assert(await page.evaluate(()=>[...document.fonts].some(f=>f.status==='loaded'&&f.family.includes('BloodFace'))))

  const num=loc(page,'Quantity'),plain=loc(page,'Notes')
  const state=async()=>{const n=await page.evaluate(()=>states.at(-1));return {number:Math.floor(n/1000000)-10,masked:Math.floor(n/10000)%100,static:Math.floor(n/1000)%10,edits:Math.floor(n/10)%100,mode:n%10}}
  const settle=()=>page.evaluate(()=>new Promise(r=>requestAnimationFrame(()=>requestAnimationFrame(r))))
  const press=async key=>{await page.keyboard.press(key);await settle()}
  const click=async name=>{const b=await loc(page,name).boundingBox();assert(b);await page.mouse.click(b.x+b.width/2,b.y+b.height/2);await settle()}
  const cdp=await page.context().newCDPSession(page)
  const axes=()=>num.evaluate(e=>({role:e.getAttribute('role'),min:e.getAttribute('aria-valuemin'),max:e.getAttribute('aria-valuemax'),now:e.getAttribute('aria-valuenow'),value:e.value}))
  const cases=[]
  for(const mode of [0,1,2]){
    if(mode)await click('Next')
    await num.focus();await settle()
    const before=await state(),start=await axes()
    assert.equal(start.role,'spinbutton');assert.equal(start.min,'-10');assert.equal(start.max,'20')
    await press('ArrowUp');const up=await state()
    await press('ArrowDown');const down=await state()
    if(mode===0)assert.deepEqual(down,before);else assert.equal(down.static,before.static+2)
    assert.equal(down.number,before.number)
    for(const key of ['Shift+ArrowUp','Control+ArrowDown','Alt+ArrowUp','Meta+ArrowDown']){
      await press(key);assert.deepEqual(await state(),down)
    }
    await num.evaluate(e=>e.setSelectionRange(0,e.value.length));await settle()
    await cdp.send('Input.imeSetComposition',{text:'仮',selectionStart:1,selectionEnd:1});await settle()
    assert(await num.evaluate(e=>e.isComposing()))
    const marked=await state()
    await num.evaluate(e=>e.dispatchEvent(new KeyboardEvent('keydown',{key:'ArrowUp',bubbles:true,cancelable:true})));await settle()
    const after=await state()
    assert.deepEqual(after,marked);assert(await num.evaluate(e=>e.isComposing()))
    await cdp.send('Input.insertText',{text:'仮'});await settle()
    assert.equal(await num.inputValue(),'仮');assert(!await num.evaluate(e=>e.isComposing()))
    const recovered=await state();await press('ArrowUp');const stepped=await state()
    if(mode===0)assert.deepEqual(stepped,recovered);else assert.equal(stepped.static,recovered.static+1)
    cases.push({mode,before,start,up,down,marked,after,recovered,stepped})
  }
  await plain.focus();const prior=await state();await press('ArrowUp');assert.deepEqual(await state(),prior)
  await plain.evaluate(e=>e.setSelectionRange(e.value.length,e.value.length));await settle()
  await page.keyboard.insertText('x');assert.equal(await plain.inputValue(),'textx')
  await page.evaluate(()=>window.oldField=document.querySelector('[aria-label=Quantity]'))
  await click('Next');assert(await page.evaluate(()=>!oldField.isConnected))
  await click('Next');assert(await num.isDisabled())
  await click('Next');assert(await num.evaluate(e=>e.readOnly))
  const ro=await state();await num.evaluate(e=>e.dispatchEvent(new KeyboardEvent('keydown',{key:'ArrowUp',bubbles:true,cancelable:true})));await settle()
  assert.deepEqual(await state(),ro)
  assert.deepEqual(errors,[]);assert.equal(await page.locator('#error').isVisible(),false)
  console.log('RESULT',JSON.stringify({backend,registered,cases}))
 }finally{await page.close()}
}
;(async()=>{
 const browser=await chromium.launch({executablePath:process.env.CHROME,headless:true,args:['--disable-background-networking','--no-first-run','--enable-gpu','--use-angle=metal']})
 try{for(const backend of ['Canvas 2D','WebGPU'])await run(browser,backend)}finally{await browser.close()}
})().catch(e=>{console.error(e);process.exitCode=1})
