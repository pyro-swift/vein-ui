const assert=require('node:assert/strict'),path=require('node:path')
const {chromium}=require(process.env.PLAYWRIGHT_MODULE||'playwright-core')
const site=path.resolve(process.argv[2]),font=process.argv.includes('--font'),requireTyped=process.argv.includes('--require-typed'),requireHorizontal=process.argv.includes('--require-horizontal')
const requireVertical=process.argv.includes('--require-vertical'),rejectionOnly=process.argv.includes('--rejections-only')
const oldHost=process.argv.includes('--old-host')?path.resolve(process.argv[process.argv.indexOf('--old-host')+1],'host.js'):null
const hostOverride=process.argv.includes('--host-override')?path.resolve(process.argv[process.argv.indexOf('--host-override')+1]):null
let productFailures=0
const loc=(p,n)=>p.locator('#surface [aria-label="'+n+'"]')
async function run(browser,backend,mode,negative=0){
 const page=await browser.newPage({viewport:{width:520,height:400},reducedMotion:'reduce'})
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
  await page.goto('http://127.0.0.1/?'+(font?'font=1&':'')+'mode='+mode+'&negative='+negative)
  await page.evaluate(async()=>{await ready})
  if(oldHost&&mode%2){
   await page.locator('#error').filter({hasText:'Invalid roving Tab relation'}).waitFor({state:'visible'})
   assert.equal(await page.locator('#access [aria-label]').count(),0)
   assert.deepEqual(await page.evaluate(()=>({state:states,counter:document.querySelector('#counter').textContent})),{state:[],counter:''})
   console.log('PREDECESSOR_REFUSED_VERTICAL',backend,font,mode)
   return
  }
  await page.waitForFunction(b=>document.querySelector('#status').textContent==='Blood / Wasm / '+b,backend)
  if(font)assert(await page.evaluate(()=>[...document.fonts].some(f=>f.status==='loaded'&&f.family.includes('BloodFace'))))
  const settle=()=>page.evaluate(()=>new Promise(r=>requestAnimationFrame(()=>requestAnimationFrame(r))))
  const snapshot=()=>page.evaluate(()=>({focus:document.activeElement?.ariaLabel,state:states.at(-1)}))
  const focus=async n=>{await loc(page,n).evaluate(e=>e.focus());await settle();return snapshot()}
  const press=async k=>{await page.keyboard.press(k);await settle();return snapshot()}
  if(await loc(page,'Choice 2').count())await focus('Choice 2')
  const dom=await page.evaluate(()=>[...document.querySelectorAll('#surface [aria-label]')].map(e=>({
   name:e.ariaLabel,role:e.role,checked:e.getAttribute('aria-checked'),pressed:e.getAttribute('aria-pressed'),
   tab:e.tabIndex,disabled:e.disabled,orientation:e.getAttribute('aria-orientation')
  })))
  const cdp=await page.context().newCDPSession(page)
  const ax=(await cdp.send('Accessibility.getFullAXTree')).nodes.filter(n=>!n.ignored&&
   (n.name?.value==='Display choices'||n.name?.value?.startsWith('Choice '))).map(n=>({name:n.name.value,role:n.role?.value,props:Object.fromEntries((n.properties??[]).map(p=>[p.name,p.value.value]))}))
  await page.evaluate(()=>{window.keyEvents=[];document.addEventListener('keydown',e=>keyEvents.push({key:e.key,prevented:e.defaultPrevented}))})
  await focus('Before')
  const tab=[];for(let i=0;i<4;i++)tab.push(await press('Tab'))
  await focus('After');const reverse=await press('Shift+Tab')
  const wire=!negative||mode<2?await page.evaluate(async({font,mode,negative,requireVertical})=>{
   const {openWindow,loadTextFonts}=await import('./window.js'),{EV,A11Y_ACT}=await import('./abi.js'),{semantics}=await import('./host.js')
   const bytes=await(await fetch('./surface.wasm')).arrayBuffer()
   const fonts=font?await loadTextFonts([{face:16,url:'Figtree.ttf',weight:500,range:[300,900]}]):null
   const ui=font?await openWindow(bytes,520,340,true,fonts,16+mode+negative*32):await openWindow(bytes,520,340,true,mode+negative*32)
   try{
    const f=ui.step(1000,EV.tick),id=f.controls.find(c=>c.name==='Choice 2').id
    const g=ui.step(1001,EV.a11yAction,A11Y_ACT.focus,Number(id&0xffffffffn),Number(id>>32n))
    let refused=0
    if(requireVertical&&!negative){
     const rows=g.groupOwners.filter(m=>m.choice===15),entry=rows.find(m=>m.list&1),disabled=rows.find(m=>m.flags&8),other=rows.find(m=>m!==entry&&m!==disabled)
     if(rows.length!==4||!entry||!disabled||!other)throw Error('missing Radio records')
     const access=document.createElement('div'),overlay=document.createElement('div'),dispatches=[],sync=semantics(access,overlay,(...args)=>dispatches.push(args),()=>{})
     try{
      assertFrame(g)
      sync(g,false)
      const before=[access.innerHTML,overlay.innerHTML,dispatches.length]
      if(!access.querySelector('[role=radiogroup]'))throw Error('missing accepted DOM before rejection')
      function assertFrame(f){
       const plan=sync.prepare(f)
       if(plan.radioMembers.size!==4||plan.radioGroups.get(entry.parent)!==(mode%2?'vertical':'horizontal'))throw Error('missing Radio plan')
      }
      const edit=(row,changes)=>g.groupOwners.map(m=>m===row?{...m,...changes}:m)
      const axis=mode%2?2:0
      const bad=[edit(other,{list:other.list^2}),edit(entry,{list:entry.list|4}),edit(entry,{list:axis}),
       edit(disabled,{list:axis|1}),edit(other,{list:axis|1}),[...g.groupOwners,entry],
       g.groupOwners.filter(m=>m!==disabled),edit(entry,{parent:0n}),edit(entry,{choice:14,list:axis|1}),
       edit(entry,{flags:entry.flags^1}),edit(entry,{name:'Foreign'})]
      for(const groupOwners of bad){
       try{sync({...g,groupOwners},false)}catch(e){if(!String(e).includes('Invalid roving Tab relation'))throw e;refused++}
       if(access.innerHTML!==before[0]||overlay.innerHTML!==before[1]||dispatches.length!==before[2])throw Error('rejected frame mutated accepted DOM or dispatched')
      }
      if(refused!==bad.length)throw Error('malformed Radio record accepted '+refused)
     }finally{sync.destroy()}
    }
    return {refused,focus:g.focus===id,controls:g.controls.map(c=>({name:c.name,role:c.role,flags:c.flags,nav:c.ownedNav})),
     radio:g.groupOwners.filter(m=>m.choice===15).map(m=>({name:m.name,entry:m.list&1,axis:m.list&2,word:m.list,flags:m.flags})),ordinary:g.groupOwners.filter(m=>m.choice===14).map(m=>({name:m.name,word:m.list}))}
   }finally{ui.close()}
  },{font,mode,negative,requireVertical}):null
  if(rejectionOnly){console.log('REJECTED_FRAME_PRESERVED',backend,font,mode,wire.refused);assert.equal(wire.refused,11);return}
  if(negative){
   const typed=ax.find(a=>a.name==='Display choices')?.role==='radiogroup'
   const entry=tab[0].focus
   const own=dom.filter(c=>/^Choice [1234]$/.test(c.name))
   console.log('CUSTOM_RADIO_ADVERSARIAL',JSON.stringify({backend,font,negative,typed,entry,dom,ax,tab}))
   assert.equal(typed,negative===10)
   const ordinary=mode<2&&negative===13
   assert.equal(entry,negative===10||ordinary?'Choice 2':'Choice 1')
   if(ordinary){
    assert.deepEqual(wire.ordinary.map(r=>r.word),[0,1,0])
    assert.equal(wire.radio.length,0)
    assert.equal(tab[1].focus,'After')
   }
   assert(own.length>=3&&own.length<=4)
   assert.deepEqual(errors,[]);assert.equal(await page.locator('#error').isVisible(),false)
   return
  }
  await focus('Choice 2');const direction=await press(mode%2?'ArrowDown':'ArrowRight')
  if(requireVertical||oldHost&&! (mode%2)){
   assert.equal(direction.state,102)
   const current=await page.evaluate(()=>[...document.querySelectorAll('[aria-label^="Choice "]')].filter(e=>!e.disabled&&e.tabIndex===0).map(e=>e.ariaLabel))
   assert.deepEqual(current,['Choice 4'])
   const opposite=await press(mode%2?'ArrowRight':'ArrowDown')
   assert.deepEqual(opposite,direction)
   assert.equal(await page.evaluate(()=>keyEvents.at(-1).prevented),false)
   const mod=await press(mode%2?'Shift+ArrowUp':'Shift+ArrowLeft')
   assert.deepEqual(mod,direction)
   assert.equal(await page.evaluate(()=>keyEvents.at(-1).prevented),false)
  }
  const b=await loc(page,'Choice 4').boundingBox();assert(b)
  await page.mouse.click(b.x+(mode>=2?9:b.width/2),b.y+b.height/2);await settle()
  const activated=await snapshot()
  const requirements={
   typedRadio:ax.filter(a=>a.name.startsWith('Choice ')).length===4 && ax.filter(a=>a.name.startsWith('Choice ')).every(a=>a.role==='radio'&&a.props.checked===String(a.name==='Choice 2')),
   orientation:dom.find(d=>d.name==='Display choices')?.role==='radiogroup' && dom.find(d=>d.name==='Display choices')?.orientation===(mode%2?'vertical':'horizontal'),
   oneEntry:wire.radio.length===4&&wire.radio.every(r=>r.axis===(mode%2?2:0))&&wire.radio.filter(r=>r.entry).length===1&&wire.radio.find(r=>r.entry)?.name==='Choice 2'&&tab[0].focus==='Choice 2'&&tab[1].focus==='After'&&reverse.focus==='Choice 2',
   direction:direction.focus==='Choice 4'&&direction.state===102&&!!(wire.controls.find(c=>c.name==='Choice 2')?.nav&(mode%2?2:32))
  }
  const missing=Object.entries(requirements).filter(([,ok])=>!ok).map(([name])=>name)
  if(requireVertical||requireTyped||!requireHorizontal||mode%2===0)productFailures+=missing.length
  console.log('CUSTOM_RADIO',JSON.stringify({backend,font,mode,dom,ax,tab,reverse,direction,activated,wire,requirements,missing}))
  const qualified=mode===0
  assert.deepEqual(dom.filter(d=>d.name.startsWith('Choice ')).map(d=>d.name),['Choice 1','Choice 2','Choice 3','Choice 4'])
  assert.equal(dom.find(d=>d.name==='Choice 3').disabled,true)
  assert.equal(wire.focus,true)
  assert.equal(activated.focus,'Choice 4')
  assert.equal(activated.state,direction.state+10002)
  if(!requireVertical && !oldHost && !requireTyped && !(requireHorizontal&&mode%2===0)){
   // Only the explicit diagnostic mode asserts the observed predecessor
   // regressions. The strict mode above remains suitable for a successor.
   for(let i=1;i<=4;i++){
    const item=ax.find(a=>a.name==='Choice '+i)
    assert.equal(item?.role,qualified?'radio':'button')
    if(qualified)assert.equal(item.props.checked,String(i===2))
   }
   assert.equal(ax.find(a=>a.name==='Display choices')?.role,qualified?'radiogroup':'group')
   if(qualified){
    assert.deepEqual(wire.radio.filter(r=>r.entry).map(r=>r.name),['Choice 2'])
    assert.equal(wire.radio.length,4)
    assert.deepEqual(tab.slice(0,2).map(f=>f.focus),['Choice 2','After'])
    assert.equal(reverse.focus,'Choice 2')
   }else{
    assert.equal(wire.radio.length,0)
    assert.deepEqual(tab.map(f=>f.focus),['Choice 1','Choice 2','Choice 4','After'])
    assert.equal(reverse.focus,'Choice 4')
   }
   const nav=wire.controls.find(c=>c.name==='Choice 2').nav
   if(mode===2){
    assert.equal(nav,0);assert.equal(direction.focus,'Choice 2');assert.equal(direction.state,2)
    assert.equal(activated.state,10004)
   }else{
    assert(nav&(mode%2?2:32));assert.equal(direction.focus,'Choice 4');assert.equal(direction.state,102)
    assert.equal(activated.state,10104)
   }
  }
  if(oldHost&&! (mode%2))assert.deepEqual(missing,[])
  if(requireVertical){
   assert.deepEqual(wire.radio.map(r=>r.word),mode%2?[2,3,2,2]:[0,1,0,0])
   assert.equal(wire.controls.find(c=>c.name==='Choice 3').nav,0)
   assert.equal(wire.controls.find(c=>c.name==='Choice 2').nav,mode%2?3:48)
  }
  if(requireHorizontal&&mode%2===1)assert(missing.includes('typedRadio')&&missing.includes('oneEntry'))
  assert.deepEqual(errors,[]);assert.equal(await page.locator('#error').isVisible(),false)
 }finally{await page.close()}
}
;(async()=>{
 const browser=await chromium.launch({executablePath:process.env.CHROME,headless:true,args:['--disable-background-networking','--no-first-run','--enable-gpu','--use-angle=metal']})
 try{
  const modes=rejectionOnly?(oldHost?[1,3]:[0,3]):[0,1,2,3]
  for(const backend of ['Canvas 2D','WebGPU'])for(const mode of modes)await run(browser,backend,mode)
  if(rejectionOnly)return
  if((requireVertical||requireHorizontal)&&!font)for(const negative of [1,2,6,9,10,11,12,13,14])await run(browser,'Canvas 2D',2,negative)
  if(requireVertical&&!font){
   for(const negative of [1,2,6,9,10,11,12,13,14])await run(browser,'Canvas 2D',3,negative)
   await run(browser,'Canvas 2D',1,13)
  }
 }finally{await browser.close()}
 if((requireVertical||requireTyped||requireHorizontal)&&productFailures){console.error('PRODUCT REQUIREMENTS NOT MET:',productFailures);process.exitCode=1}
})().catch(e=>{console.error(e);process.exitCode=1})
