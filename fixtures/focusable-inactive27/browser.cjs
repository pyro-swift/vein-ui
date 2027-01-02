const assert=require('node:assert/strict'),path=require('node:path')
const {chromium}=require(process.env.PLAYWRIGHT_MODULE||'playwright-core')
const site=path.resolve(process.argv[2]),font=process.argv.includes('--font')
const loc=(p,n)=>p.locator('#surface [aria-label="'+n+'"]')
async function run(browser,backend,enclosing){
 const page=await browser.newPage({viewport:{width:520,height:340},reducedMotion:'reduce'})
 page.setDefaultTimeout(3500)
 const errors=[];page.on('pageerror',e=>errors.push(e.message))
 await page.route('**/*',route=>{
  const {origin,pathname}=new URL(route.request().url())
  if(origin!=='http://127.0.0.1')return route.abort()
  if(pathname==='/')return route.fulfill({path:path.join(site,'index.html')})
  if(!/^\/[\w-]+\.(js|wasm|wgsl|ttf)$/.test(pathname))return route.abort()
  return route.fulfill({path:path.join(site,pathname)})
 })
 if(backend==='Canvas 2D')await page.addInitScript(()=>{if(navigator.gpu)navigator.gpu.requestAdapter=async()=>null})
 try{
  await page.goto('http://127.0.0.1/?'+(font?'font=1&':'')+(enclosing?'enclosing=1':''))
  await page.evaluate(async()=>{await ready})
  await page.waitForFunction(b=>document.querySelector('#status').textContent==='Blood / Wasm / '+b,backend)
  if(font)assert(await page.evaluate(()=>[...document.fonts].some(f=>f.status==='loaded'&&f.family.includes('BloodFace'))))
  const settle=()=>page.evaluate(()=>new Promise(r=>requestAnimationFrame(()=>requestAnimationFrame(r))))
  const snapshot=()=>page.evaluate(()=>({
   focus:document.activeElement?.ariaLabel,state:states.at(-1),
   selected:[...document.querySelectorAll('[aria-pressed="true"]')].map(e=>e.ariaLabel),
   field:document.querySelector('[aria-label="Read-only field"]')?.value
  }))
  const focus=async name=>{await loc(page,name).evaluate(e=>e.focus());await settle();return snapshot()}
  const press=async key=>{await page.keyboard.press(key);await settle();return snapshot()}
  const point=async name=>{const b=await loc(page,name).boundingBox();assert(b);return [b.x+b.width/2,b.y+b.height/2]}
  const dom=await page.evaluate(()=>[...document.querySelectorAll('#surface [aria-label]')].map(e=>({
   name:e.ariaLabel,role:e.role,tag:e.tagName,disabled:e.disabled,tab:e.tabIndex,readOnly:e.readOnly
  })))
  const initial=await focus('Choice 2')
  const denied=await focus('Choice 3')
  const direction=await press('ArrowRight')
  await focus('Choice 2');await focus('Choice 3');const enter=await press('Enter'),space=await press('Space')
  const beforePointer=await snapshot()
  const [px,py]=await point('Choice 3')
  await page.mouse.move(px,py);await page.mouse.down();await settle();const pointerDown=await snapshot()
  await page.mouse.up();await settle();const pointerUp=await snapshot()
  const beforeHeld=await snapshot()
  const [ax,ay]=await point('Choice 2')
  await page.mouse.move(ax,ay);await page.mouse.down();await settle()
  const toggle=async()=>{await loc(page,'Toggle active state').evaluate(e=>e.click());await settle()}
  await toggle();const heldDisabled=await loc(page,'Choice 2').evaluate(e=>e.disabled)
  await toggle();const heldEnabled=await loc(page,'Choice 2').evaluate(e=>!e.disabled)
  await page.mouse.up();await settle();const afterHeld=await snapshot()
  await focus('Before')
  const tabs=[];for(let i=0;i<4;i++)tabs.push(await press('Tab'))
  const readonly=await focus('Read-only field');await page.keyboard.insertText('x');await settle();const afterEdit=await snapshot()
  const cdp=await page.context().newCDPSession(page)
  const axTree=(await cdp.send('Accessibility.getFullAXTree')).nodes.filter(n=>!n.ignored&&['Choice 2','Choice 3','Ordinary disabled','Read-only field'].includes(n.name?.value)).map(n=>({
   name:n.name.value,role:n.role?.value,properties:n.properties?.filter(x=>['disabled','focusable','focused','readonly','pressed'].includes(x.name))
  }))
  console.log('INACTIVE',JSON.stringify({backend,font,enclosing,dom,initial,denied,direction,enter,space,beforePointer,pointerDown,pointerUp,beforeHeld,heldDisabled,heldEnabled,afterHeld,tabs,readonly,afterEdit,axTree}))
  // Observe the ordinary contract rather than pretending a rejected focus request
  // can nominate a new owner. It may leave the previously active action armed.
  assert.equal(initial.focus,'Choice 2');assert.equal(denied.focus,'Choice 2')
  assert.equal(direction.focus,'Choice 4');assert.equal(direction.state,102)
  assert.equal(enter.state,10102);assert.equal(space.state,20102)
  assert(dom.find(e=>e.name==='Choice 3').disabled)
  assert(dom.find(e=>e.name==='Ordinary disabled').disabled)
  assert.notEqual(pointerDown.focus,'Choice 3');assert.notEqual(pointerUp.focus,'Choice 3')
  assert.equal(pointerUp.state%1000000,beforePointer.state%1000000)
  assert.equal(pointerDown.state,beforePointer.state)
  assert.equal(pointerUp.state-beforePointer.state,enclosing?1000000:0)
  assert.equal(pointerDown.focus,enclosing?'Choices':null)
  assert.equal(pointerUp.focus,enclosing?'Choices':null)
  assert(heldDisabled&&heldEnabled)
  assert.equal(afterHeld.state,beforeHeld.state)
  assert(!tabs.some(s=>s.focus==='Choice 3'||s.focus==='Ordinary disabled'))
  assert.equal(readonly.focus,'Read-only field');assert.equal(afterEdit.field,'fixed')
  assert(axTree.find(n=>n.name==='Choice 3')?.properties.some(p=>p.name==='disabled'&&p.value.value===true))
  assert.deepEqual(errors,[]);assert.equal(await page.locator('#error').isVisible(),false)
 }finally{await page.close()}
}
;(async()=>{
 const browser=await chromium.launch({executablePath:process.env.CHROME,headless:true,args:['--disable-background-networking','--no-first-run','--enable-gpu','--use-angle=metal']})
 try{for(const backend of ['Canvas 2D','WebGPU'])for(const enclosing of [false,true])await run(browser,backend,enclosing)}finally{await browser.close()}
})().catch(e=>{console.error(e);process.exitCode=1})
