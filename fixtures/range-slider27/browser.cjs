const assert=require('node:assert/strict'),path=require('node:path')
const {chromium}=require(process.env.PLAYWRIGHT_MODULE||'playwright-core')
const site=path.resolve(process.argv[2]),strict=process.argv.includes('--strict'),registered=process.argv.includes('--font')
const hostOverride=process.argv.includes('--host-override')?path.resolve(process.argv[process.argv.indexOf('--host-override')+1]):null
const oldHost=process.argv.includes('--old-host')?path.resolve(process.argv[process.argv.indexOf('--old-host')+1]):null
const loc=(p,n)=>p.locator('#surface [aria-label="'+n+'"]')
async function run(browser,backend){
 const page=await browser.newPage({viewport:{width:520,height:340},reducedMotion:'reduce'})
 page.setDefaultTimeout(3500)
 const errors=[];page.on('pageerror',e=>errors.push(e.message))
 await page.route('**/*',route=>{
  const {origin,pathname}=new URL(route.request().url())
  if(origin!=='http://127.0.0.1')return route.abort()
  if(pathname==='/')return route.fulfill({path:path.join(site,'index.html')})
  if((oldHost||hostOverride)&&['/host.js','/window.js'].includes(pathname))return route.fulfill({path:path.join(oldHost||hostOverride,pathname.slice(1))})
  if(!/^\/[\w-]+\.(js|wasm|wgsl|ttf)$/.test(pathname))return route.abort()
  return route.fulfill({path:path.join(site,pathname)})
 })
 if(backend==='Canvas 2D')await page.addInitScript(()=>{if(navigator.gpu)navigator.gpu.requestAdapter=async()=>null})
 try{
  await page.goto('http://127.0.0.1/'+(registered?'?font=1':''))
  await page.evaluate(async()=>{await ready})
  if(oldHost){
   await page.locator('#error').filter({hasText:/Invalid (passive group relation|group owner kind)/}).waitFor({state:'visible'})
   assert.equal(await page.locator('#surface input').count(),0)
   console.log('PASS preceding host refused slider record',backend);return
  }
  await page.waitForFunction(b=>document.querySelector('#status').textContent==='Blood / Wasm / '+b,backend)
  if(registered)assert(await page.evaluate(()=>[...document.fonts].some(f=>f.status==='loaded'&&f.family.includes('BloodFace'))))

  const lower=loc(page,'Lower'),upper=loc(page,'Upper')
  const state=async()=>{const n=await page.evaluate(()=>states.at(-1));return {lo:Math.floor(n/10000000),hi:Math.floor(n/100000)%100,steps:Math.floor(n/100)%1000,drags:Math.floor(n/10)%10,mode:n%10}}
  const settle=()=>page.evaluate(()=>new Promise(r=>requestAnimationFrame(()=>requestAnimationFrame(r))))
  const axes=e=>e.evaluate(b=>({role:b.getAttribute('role'),min:b.getAttribute('aria-valuemin'),max:b.getAttribute('aria-valuemax'),now:b.getAttribute('aria-valuenow')}))
  const press=async k=>{await page.keyboard.press(k);await settle()}
  const click=async e=>{const b=await e.boundingBox();assert(b);await page.mouse.click(b.x+b.width/2,b.y+b.height/2);await settle()}
  const cdp=await page.context().newCDPSession(page)
  const axroles=async()=>Object.fromEntries((await cdp.send('Accessibility.getFullAXTree')).nodes.filter(n=>!n.ignored&&['Lower','Upper','Progress','Notes'].includes(n.name?.value)).map(n=>[n.name.value,n.role.value]))
  const initial=await state(),initialAxes=[await axes(lower),await axes(upper)],initialAX=await axroles()
  assert.equal(initial.lo,25);assert.equal(initial.hi,39)
  await click(lower)
  assert.equal(await page.evaluate(()=>document.activeElement?.ariaLabel),'Lower')
  const keys=[]
  for(const [key,delta] of [['ArrowRight',1],['ArrowLeft',-1],['ArrowUp',1],['ArrowDown',-1],['PageUp',4],['Shift+PageDown',-10],['Shift+PageUp',10],['Home',null],['End',null]]){
    const before=await state();await press(key);const after=await state()
    const want=key==='Home'?0:key==='End'?before.hi:Math.max(0,Math.min(before.hi,before.lo+delta))
    keys.push({key,before:before.lo,after:after.lo,expected:want,dispatch:after.steps-before.steps})
    if(strict){assert.equal(after.lo,want,key);assert.equal(after.steps,before.steps+1,key);assert.equal((await axes(lower)).now,String(after.lo*0.5-5))}
  }
  if(strict){
    assert.deepEqual(initialAxes,[{role:'slider',min:'-5',max:'14.5',now:'7.5'},{role:'slider',min:'7.5',max:'20',now:'14.5'}])
    assert.equal(initialAX.Lower,'slider');assert.equal(initialAX.Upper,'slider')
  }
  else {assert.equal(initialAX.Lower,'button');assert.equal(initialAxes[0].now,null);assert(keys.some(k=>!k.dispatch),'expected legacy key failure')}
  const beforeBlocked=await state()
  for(const key of ['Shift+ArrowRight','Control+ArrowRight','Alt+ArrowLeft','Meta+ArrowUp']){
    await press(key);assert.deepEqual(await state(),beforeBlocked,key)
  }
  const b=await lower.boundingBox()
  await page.mouse.move(b.x+b.width*.8,b.y+b.height/2);await page.mouse.down();await page.mouse.move(b.x+b.width*.3,b.y+b.height/2,{steps:3});await page.mouse.up();await settle()
  const afterDrag=await state();assert(afterDrag.drags>0);assert(afterDrag.lo<beforeBlocked.lo)
  await lower.focus();await settle();await press('Tab');assert.equal(await page.evaluate(()=>document.activeElement?.ariaLabel),'Upper')
  const upperBefore=await state();await press('ArrowRight');const upperAfter=await state()
  if(strict){assert.equal(upperAfter.hi,upperBefore.hi+1);assert.equal(upperAfter.lo,upperBefore.lo);assert.equal((await axes(upper)).now,String(upperAfter.hi*.5-5));assert.equal((await axes(lower)).max,String(upperAfter.hi*.5-5))}
  const progress=loc(page,'Progress'),notes=loc(page,'Notes')
  assert.equal((await axes(progress)).role,null);assert.equal((await axes(progress)).now,null)
  await notes.focus();await page.keyboard.insertText('x');assert.equal(await notes.inputValue(),'textx')
  const textBefore=await state();await press('ArrowRight');assert.deepEqual(await state(),textBefore)
  await click(loc(page,'Next shape'));assert.equal((await axes(lower)).now,null)
  await click(loc(page,'Next shape'));if(strict)assert.equal((await axes(lower)).role,'slider')
  await click(loc(page,'Next shape'));assert(await lower.isDisabled())
  const disabled=await state()
  await lower.evaluate(e=>e.dispatchEvent(new KeyboardEvent('keydown',{key:'ArrowRight',bubbles:true,cancelable:true})));await settle();assert.deepEqual(await state(),disabled)
  await click(loc(page,'Next shape'));assert.equal((await axes(lower)).now,null)
  await click(loc(page,'Next shape'));assert.equal(await upper.count(),0)
  await click(loc(page,'Next shape'));assert.equal(await upper.count(),1)
  assert.deepEqual(errors,[]);assert.equal(await page.locator('#error').isVisible(),false)
  console.log('RESULT',JSON.stringify({backend,registered,initialAxes,initialAX,keys,afterDrag,upperBefore,upperAfter,controls:true}))
 }finally{await page.close()}
}
;(async()=>{
 const browser=await chromium.launch({executablePath:process.env.CHROME,headless:true,args:['--disable-background-networking','--no-first-run','--enable-gpu','--use-angle=metal']})
 try{for(const backend of ['Canvas 2D','WebGPU'])await run(browser,backend)}finally{await browser.close()}
})().catch(e=>{console.error(e);process.exitCode=1})
