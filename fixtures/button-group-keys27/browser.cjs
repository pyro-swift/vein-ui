const assert=require('node:assert/strict'),path=require('node:path')
const {chromium}=require(process.env.PLAYWRIGHT_MODULE||'playwright-core')
const site=path.resolve(process.argv[2]),font=process.argv.includes('--font')
const loc=(p,n)=>p.locator('#surface [aria-label="'+n+'"]')
async function run(browser,backend){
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
  await page.goto('http://127.0.0.1/'+(font?'?font=1':''))
  await page.evaluate(async()=>{await ready})
  await page.waitForFunction(b=>document.querySelector('#status').textContent==='Blood / Wasm / '+b,backend)
  if(font)assert(await page.evaluate(()=>[...document.fonts].some(f=>f.status==='loaded'&&f.family.includes('BloodFace'))))
  const cdp=await page.context().newCDPSession(page)
  const settle=()=>page.evaluate(()=>new Promise(r=>requestAnimationFrame(()=>requestAnimationFrame(r))))
  const focus=async name=>{await loc(page,name).focus();await settle()}
  await page.evaluate(()=>{window.keyEvents=[];document.addEventListener('keydown',e=>keyEvents.push({key:e.key,defaultPrevented:e.defaultPrevented,shift:e.shiftKey,ctrl:e.ctrlKey}))})
  const snapshot=()=>page.evaluate(()=>({focus:document.activeElement?.ariaLabel,state:states.at(-1),pressed:[...document.querySelectorAll('[aria-pressed=true]')].map(e=>e.ariaLabel),event:keyEvents.at(-1)}))
  const press=async key=>{await page.keyboard.press(key);await settle();return snapshot()}
  const b=await loc(page,'Action 2').boundingBox();assert(b)
  await page.mouse.click(b.x+b.width/2,b.y+b.height/2);await settle()
  assert.equal((await snapshot()).state,10002)
  const observed={}
  for(const key of ['ArrowRight','ArrowLeft','Home','End','Shift+ArrowRight','Control+Home','ArrowUp']){
   await focus('Action 2');observed[key]=await press(key)
  }
  // Start with a real external Tab stop. Do not conflate current sequential
  // group membership with a declared roving policy (there is no such grant).
  await focus('Before');const tab=[]
  for(let i=0;i<6;i++)tab.push(await press('Tab'))
  await focus('After');const reverse=await press('Shift+Tab')
  await focus('Plain A');const plainArrow=await press('ArrowRight')
  const plainTab=await press('Tab')
  const ax=(await cdp.send('Accessibility.getFullAXTree')).nodes.filter(n=>!n.ignored)
  const groups=['Explicit directions','Ordinary group'].map(name=>{
   const group=ax.find(n=>n.role?.value==='group'&&n.name?.value===name)
   return {name,children:group?ax.filter(n=>n.parentId===group.nodeId).map(n=>({name:n.name?.value,role:n.role?.value})):null}
  })
  const dom=await page.evaluate(()=>[...document.querySelectorAll('#surface button')].map(e=>({name:e.ariaLabel,role:e.role,disabled:e.disabled,tab:e.tabIndex,pressed:e.getAttribute('aria-pressed')})))
  const wire=await page.evaluate(async font=>{
   const {openWindow,loadTextFonts}=await import('./window.js'),{EV,A11Y_ACT}=await import('./abi.js')
   const bytes=await(await fetch('./surface.wasm')).arrayBuffer()
   const fonts=font?await loadTextFonts([{face:16,url:'Figtree.ttf',weight:500,range:[300,900]}]):null
   const ui=font?await openWindow(bytes,520,280,true,fonts,16):await openWindow(bytes,520,280,true,0)
   try{
    const first=ui.step(1000,EV.tick),id=first.controls.find(c=>c.name==='Action 2').id
    const f=ui.step(1001,EV.a11yAction,A11Y_ACT.focus,Number(id&0xffffffffn),Number(id>>32n))
    return {focus:f.focus===id,button:f.controls.find(c=>c.id===id).ownedNav,owners:f.groupOwners.map(c=>({name:c.name,kind:c.choice,role:c.role}))}
   }finally{ui.close()}
  },font)
  console.log('GROUP',JSON.stringify({backend,font,observed,tab,reverse,plainArrow,plainTab,groups,dom,wire}))
  assert.deepEqual(groups[0].children?.map(n=>n.name),['Action 1','Action 2','Action 3','Action 4'])
  assert.deepEqual(groups[1].children?.map(n=>n.name),['Plain A','Plain B'])
  assert(groups.every(g=>g.children.every(c=>c.role==='button')))
  assert.equal(dom.find(d=>d.name==='Action 3').disabled,true)
  assert.equal(wire.focus,true);assert.equal(wire.button,12)
  assert.equal(observed.ArrowRight.focus,'Action 2');assert.equal(observed.ArrowLeft.focus,'Action 2')
  assert.equal(observed.Home.focus,'Action 1');assert.equal(observed.End.focus,'Action 4')
  assert.equal(observed.ArrowRight.event.defaultPrevented,false);assert.equal(observed.ArrowLeft.event.defaultPrevented,false)
  assert.equal(observed.Home.event.defaultPrevented,true);assert.equal(observed.End.event.defaultPrevented,true)
  assert.equal(observed.Home.state,10102);assert.equal(observed.End.state,10202)
  for(const key of ['Shift+ArrowRight','Control+Home','ArrowUp']){
   assert.equal(observed[key].state,10202);assert.equal(observed[key].focus,'Action 2');assert.equal(observed[key].event.defaultPrevented,false)
  }
  assert(observed.End.pressed.includes('Action 2'))
  assert.deepEqual(tab.map(s=>s.focus),['Action 1','Action 2','Action 4','After','Plain A','Plain B'])
  assert.equal(reverse.focus,'Action 4');assert.equal(plainArrow.focus,'Plain A');assert.equal(plainArrow.event.defaultPrevented,false);assert.equal(plainTab.focus,'Plain B')
  assert.deepEqual(errors,[]);assert.equal(await page.locator('#error').isVisible(),false)
 }finally{await page.close()}
}
;(async()=>{
 const browser=await chromium.launch({executablePath:process.env.CHROME,headless:true,args:['--disable-background-networking','--no-first-run','--enable-gpu','--use-angle=metal']})
 try{for(const backend of ['Canvas 2D','WebGPU'])await run(browser,backend)}finally{await browser.close()}
})().catch(e=>{console.error(e);process.exitCode=1})
