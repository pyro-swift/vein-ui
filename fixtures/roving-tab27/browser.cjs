const assert=require('node:assert/strict'),path=require('node:path')
const {chromium}=require(process.env.PLAYWRIGHT_MODULE||'playwright-core')
const site=path.resolve(process.argv[2]),font=process.argv.includes('--font')
const oldHost=process.argv.includes('--old-host')?path.resolve(process.argv[process.argv.indexOf('--old-host')+1],'host.js'):null
const loc=(p,n)=>p.locator('#surface [aria-label="'+n+'"]')
async function run(browser,backend){
 const page=await browser.newPage({viewport:{width:520,height:340},reducedMotion:'reduce'})
 page.setDefaultTimeout(3500)
 const errors=[];page.on('pageerror',e=>errors.push(e.message))
 await page.route('**/*',route=>{
  const {origin,pathname}=new URL(route.request().url())
  if(origin!=='http://127.0.0.1')return route.abort()
  if(pathname==='/')return route.fulfill({path:path.join(site,'index.html')})
  if(pathname==='/host.js'&&oldHost)return route.fulfill({path:oldHost})
  if(!/^\/[\w-]+\.(js|wasm|wgsl|ttf)$/.test(pathname))return route.abort()
  return route.fulfill({path:path.join(site,pathname)})
 })
 if(backend==='Canvas 2D')await page.addInitScript(()=>{if(navigator.gpu)navigator.gpu.requestAdapter=async()=>null})
 try{
  await page.goto('http://127.0.0.1/'+(font?'?font=1':''))
  await page.evaluate(async()=>{await ready})
  if(oldHost){
   await page.locator('#error').filter({hasText:'Invalid passive group relation'}).waitFor({state:'visible'})
   assert.equal(await page.locator('#surface button').count(),0)
   console.log('PASS preceding host refused roving owners',backend,font);return
  }
  await page.waitForFunction(b=>document.querySelector('#status').textContent==='Blood / Wasm / '+b,backend)
  if(font)assert(await page.evaluate(()=>[...document.fonts].some(f=>f.status==='loaded'&&f.family.includes('BloodFace'))))
  const cdp=await page.context().newCDPSession(page)
  const settle=()=>page.evaluate(()=>new Promise(r=>requestAnimationFrame(()=>requestAnimationFrame(r))))
  const focus=async name=>{await loc(page,name).focus();await settle()}
  const focusName=()=>page.evaluate(()=>document.activeElement?.ariaLabel)
  const key=async(k,n)=>{await page.keyboard.press(k);await settle();assert.equal(await focusName(),n,k)}
  const hit=async name=>{const b=await loc(page,name).boundingBox();assert(b);await page.mouse.click(b.x+b.width/2,b.y+b.height/2);await settle()}
  const state=()=>page.evaluate(()=>states.at(-1))
  const stops=()=>page.evaluate(()=>[...document.querySelectorAll('#surface button[aria-label^="Action "]')].filter(e=>!e.disabled&&e.tabIndex===0).map(e=>e.ariaLabel))
  const expectStops=async(...names)=>assert.deepEqual(await stops(),names)
  const ax=(await cdp.send('Accessibility.getFullAXTree')).nodes.filter(n=>!n.ignored)
  for(const [name,children] of [['Command group',['Action 1','Action 2','Action 3','Action 4']],['Ordinary group',['Plain A','Plain B']]]){
   const g=ax.find(n=>n.role?.value==='group'&&n.name?.value===name)
   assert(g);assert.deepEqual(ax.filter(n=>n.parentId===g.nodeId).map(n=>n.name?.value),children)
   assert(ax.filter(n=>n.parentId===g.nodeId).every(n=>n.role?.value==='button'))
  }
  assert.equal(await loc(page,'Action 3').isDisabled(),true)
  assert.equal(await state(),1)
  await expectStops('Action 2')
  await focus('Before');await key('Tab','Action 2');await key('Tab','After')
  await key('Shift+Tab','Action 2');await key('Shift+Tab','Before')
  // Accessibility focus on a non-entry member must change only the
  // effective stop for the current focus. It is not selection or activation.
  await focus('Action 4');await expectStops('Action 4')
  assert.equal(await state(),1);await key('Shift+Tab','Before')
  await expectStops('Action 2');await key('Tab','Action 2')
  await key('ArrowRight','Action 4');assert.equal(await state(),101);await expectStops('Action 4')
  await key('Tab','After');await key('Shift+Tab','Action 4')
  await key('Enter','Action 4');assert.equal(await state(),10104)
  await hit('Action 1');assert.equal(await focusName(),'Action 1');assert.equal(await state(),20101)
  await expectStops('Action 1');await key('Tab','After');await key('Shift+Tab','Action 1')
  await hit('Disabled entry');await expectStops('Action 1')
  await focus('Before');await key('Tab','Action 1');await key('Tab','After')
  await hit('Missing entry');await expectStops('Action 1')
  await page.evaluate(()=>window.oldNode=document.querySelector('[aria-label="Action 4"]'))
  await hit('Reverse order');await expectStops('Action 4')
  assert(await page.evaluate(()=>oldNode===document.querySelector('[aria-label="Action 4"]')))
  await focus('After');await key('Shift+Tab','Action 4');await key('Shift+Tab','Before')
  await page.evaluate(()=>window.removed=document.querySelector('[aria-label="Action 2"]'))
  await hit('Remove entry');assert(await page.evaluate(()=>!removed.isConnected));await expectStops('Action 4')
  await focus('Before');await key('Tab','Action 4');await key('Tab','After')
  await hit('Disable all');await expectStops();await focus('Before');await key('Tab','After')
  await hit('Disable all');await expectStops('Action 4')
  await hit('Toggle roving');await expectStops('Action 4','Action 1')
  await focus('Before');await key('Tab','Action 4');await key('Tab','Action 1');await key('Tab','After')
  await key('Tab','Plain A');await key('Tab','Plain B')
  await hit('Toggle roving');await expectStops('Action 4')
  assert.equal(await state(),20101)
  const wire=await page.evaluate(async font=>{
   const {openWindow,loadTextFonts}=await import('./window.js'),{EV,A11Y_ACT}=await import('./abi.js')
   const {semantics}=await import('./host.js')
   const bytes=await(await fetch('./surface.wasm')).arrayBuffer()
   const fonts=font?await loadTextFonts([{face:16,url:'Figtree.ttf',weight:500,range:[300,900]}]):null
   const ui=font?await openWindow(bytes,520,280,true,fonts,16):await openWindow(bytes,520,280,true,0)
   const sync=semantics(document.createElement('div'),document.createElement('div'),()=>{},()=>{})
   try {
    const f=ui.step(1000,EV.tick),members=f.groupOwners.filter(m=>m.choice===14)
    const snapshot=members.map(m=>({name:m.name,stop:m.list}))
    if(JSON.stringify(snapshot)!==JSON.stringify([{name:'Action 1',stop:0},{name:'Action 2',stop:1},{name:'Action 4',stop:0}]))throw Error('unexpected actual roving membership')
    const plan=sync.prepare(f)
    if(plan.rovingTabs.size!==3)throw Error('missing accepted plan')
    const entry=members[1],first=members[0]
    const mutate=(row,changes)=>f.groupOwners.map(m=>m===row?{...m,...changes}:m)
    const bad=[
     [...f.groupOwners,entry],
     mutate(entry,{list:0}),mutate(first,{list:1}),mutate(entry,{list:2}),
     mutate(entry,{parent:0n}),mutate(entry,{id:0n}),mutate(entry,{name:'Foreign'}),
     f.groupOwners.filter(m=>m!==first),
     mutate(entry,{flags:entry.flags^128}),
    ]
    let refused=0
    for(const groupOwners of bad)try{sync.prepare({...f,groupOwners})}catch(e){if(!String(e).includes('Invalid roving Tab relation'))throw e;refused++}
    if(refused!==bad.length)throw Error('Malformed roving owner accepted')
    const id=members[2].id
    const next=ui.step(1001,EV.a11yAction,A11Y_ACT.focus,Number(id&0xffffffffn),Number(id>>32n))
    const changed=next.groupOwners.filter(m=>m.choice===14).map(m=>({name:m.name,stop:m.list}))
    if(changed.some(m=>m.stop!==+(m.name==='Action 4')))throw Error('effective entry not current focus')
    return {snapshot,changed,refused}
   }finally{sync.destroy();ui.close()}
  },font)
  console.log('ROVING',JSON.stringify({backend,font,wire,finalState:await state(),stops:await stops()}))
  assert.deepEqual(errors,[]);assert.equal(await page.locator('#error').isVisible(),false)
 }finally{await page.close()}
}
;(async()=>{
 const browser=await chromium.launch({executablePath:process.env.CHROME,headless:true,args:['--disable-background-networking','--no-first-run','--enable-gpu','--use-angle=metal']})
 try{for(const backend of ['Canvas 2D','WebGPU'])await run(browser,backend)}finally{await browser.close()}
})().catch(e=>{console.error(e);process.exitCode=1})
