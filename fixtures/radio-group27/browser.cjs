const assert=require('node:assert/strict'),path=require('node:path')
const {chromium}=require(process.env.PLAYWRIGHT_MODULE||'playwright-core')
const site=path.resolve(process.argv[2]),font=process.argv.includes('--font')
const loc=(p,n)=>p.locator('#surface [aria-label="'+n+'"]')
async function run(browser,backend,roving){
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
  await page.goto('http://127.0.0.1/?'+[...(font?['font=1']:[]),...(roving?['roving=1']:[])].join('&'))
  await page.evaluate(async()=>{await ready})
  await page.waitForFunction(b=>document.querySelector('#status').textContent==='Blood / Wasm / '+b,backend)
  if(font)assert(await page.evaluate(()=>[...document.fonts].some(f=>f.status==='loaded'&&f.family.includes('BloodFace'))))
  const cdp=await page.context().newCDPSession(page)
  const settle=()=>page.evaluate(()=>new Promise(r=>requestAnimationFrame(()=>requestAnimationFrame(r))))
  const focus=async name=>{await loc(page,name).focus();await settle()}
  const hit=async name=>{const b=await loc(page,name).boundingBox();assert(b);await page.mouse.click(b.x+b.width/2,b.y+b.height/2);await settle()}
  const state=()=>page.evaluate(()=>states.at(-1))
  await page.evaluate(()=>{window.keyEvents=[];document.addEventListener('keydown',e=>keyEvents.push({key:e.key,prevented:e.defaultPrevented,shift:e.shiftKey,ctrl:e.ctrlKey}))})
  const press=async key=>{await page.keyboard.press(key);await settle();return page.evaluate(()=>({focus:document.activeElement?.ariaLabel,state:states.at(-1),event:keyEvents.at(-1)}))}
  const capture=async stage=>{
   const nodes=(await cdp.send('Accessibility.getFullAXTree')).nodes.filter(n=>!n.ignored)
   const group=nodes.find(n=>n.name?.value==='Display choices')
   const dom=await page.evaluate(()=>[...document.querySelectorAll('#surface [aria-label]')].map(e=>({name:e.ariaLabel,tag:e.tagName,role:e.role,checked:e.getAttribute('aria-checked'),pressed:e.getAttribute('aria-pressed'),tab:e.tabIndex,disabled:e.disabled??null,owns:e.getAttribute('aria-owns')})))
   const ax=nodes.filter(n=>n.name?.value?.startsWith('Choice ')||['Display choices','Ordinary pressed','Ordinary toggle','Legacy radio'].includes(n.name?.value)).map(n=>({name:n.name.value,role:n.role?.value,parent:n.parentId,properties:Object.fromEntries((n.properties??[]).map(p=>[p.name,p.value.value]))}))
   return {stage,dom,ax,group:group?{role:group.role?.value,children:nodes.filter(n=>n.parentId===group.nodeId).map(n=>n.name?.value)}:null}
  }
  const initial=await capture('initial');assert.equal(await state(),1)
  await hit('Choice 2');assert.equal(await state(),10002)
  const clicked=await capture('clicked')
  const keys={}
  for(const key of ['ArrowRight','ArrowLeft','Home','End','Shift+ArrowRight','Control+Home']){
   await focus('Choice 2');keys[key]=await press(key)
  }
  await focus('Before');const tab=[];for(let i=0;i<4;i++)tab.push(await press('Tab'))
  await focus('After');const reverse=await press('Shift+Tab')
  await hit('Ordinary toggle');const toggle=await capture('toggle')
  const wire=await page.evaluate(async({font,roving})=>{
   const {openWindow,loadTextFonts}=await import('./window.js'),{EV,A11Y_ACT}=await import('./abi.js')
   const bytes=await(await fetch('./surface.wasm')).arrayBuffer()
   const fonts=font?await loadTextFonts([{face:16,url:'Figtree.ttf',weight:500,range:[300,900]}]):null
   const mode=+roving,ui=font?await openWindow(bytes,520,280,true,fonts,16+mode):await openWindow(bytes,520,280,true,mode)
   try {
    const f=ui.step(1000,EV.tick),focus=f.controls.find(c=>c.name==='Choice 2').id
    const g=ui.step(1001,EV.a11yAction,A11Y_ACT.focus,Number(focus&0xffffffffn),Number(focus>>32n))
    const shape=c=>({name:c.name,role:c.role,flags:c.flags,kind:c.choice,ownedNav:c.ownedNav,list:c.list,parent:c.parent.toString()})
    return {controls:g.controls.map(shape),owners:g.groupOwners.map(shape),legacy:g.semanticOwners.map(shape)}
   }finally{ui.close()}
  },{font,roving})
  console.log('RADIO',JSON.stringify({backend,font,roving,initial,clicked,keys,tab,reverse,toggle,wire}))
  const dom=n=>clicked.dom.find(d=>d.name===n)
  const ax=n=>clicked.ax.find(d=>d.name===n)
  for(let i=1;i<=4;i++){
   assert.equal(ax('Choice '+i).role,'button');assert.equal(dom('Choice '+i).checked,null)
  }
  assert.equal(dom('Choice 2').pressed,'true');assert.equal(dom('Choice 3').disabled,true)
  assert.equal(ax('Ordinary pressed').role,'button');assert.equal(dom('Ordinary pressed').pressed,'true')
  assert.equal(ax('Ordinary toggle').role,'switch')
  assert.equal(toggle.dom.find(d=>d.name==='Ordinary toggle').checked,'true')
  assert.equal(keys.ArrowRight.focus,'Choice 2');assert.equal(keys.ArrowLeft.focus,'Choice 2')
  assert.equal(keys.ArrowRight.event.prevented,false);assert.equal(keys.ArrowLeft.event.prevented,false)
  assert.equal(keys.Home.focus,'Choice 1');assert.equal(keys.End.focus,'Choice 4');assert.equal(keys.End.state,10202)
  assert.equal(keys['Shift+ArrowRight'].state,10202);assert.equal(keys['Control+Home'].state,10202)
  assert.deepEqual(tab.map(x=>x.focus),['Choice 1','Choice 2','Choice 4','After']);assert.equal(reverse.focus,'Choice 4')
  assert.equal(wire.controls.find(c=>c.name==='Choice 2').ownedNav,12)
  assert(wire.owners.every(m=>m.kind!==14))
  assert.deepEqual(errors,[]);assert.equal(await page.locator('#error').isVisible(),false)
 }finally{await page.close()}
}
;(async()=>{
 const browser=await chromium.launch({executablePath:process.env.CHROME,headless:true,args:['--disable-background-networking','--no-first-run','--enable-gpu','--use-angle=metal']})
 try{for(const backend of ['Canvas 2D','WebGPU'])for(const roving of [false,true])await run(browser,backend,roving)}finally{await browser.close()}
})().catch(e=>{console.error(e);process.exitCode=1})
