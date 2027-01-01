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
  const state=()=>page.evaluate(()=>states.at(-1)), settle=()=>page.evaluate(()=>new Promise(r=>requestAnimationFrame(()=>requestAnimationFrame(r))))
  const click=async name=>{const b=await loc(page,name).boundingBox();assert(b);await page.mouse.click(b.x+b.width/2,b.y+b.height/2);await settle()}
  const press=async key=>{await page.keyboard.press(key);await settle()}
  const axes=async()=>num.evaluate(e=>({role:e.getAttribute('role'),min:e.getAttribute('aria-valuemin'),max:e.getAttribute('aria-valuemax'),now:e.getAttribute('aria-valuenow'),type:e.type,value:e.value}))
  const start=await axes();assert.equal(start.type,'text');assert.equal(start.value,'12.5')
  if(strict){
   assert.equal(await loc(page,'Filter').getAttribute('role'),null)
   assert.equal(await loc(page,'Filter').getAttribute('aria-valuenow'),null)
  }
  assert.equal(await state(),30000000)
  await num.focus();await settle()
  const before=await state();await press('ArrowUp');const up=await state(),afterUp=await axes()
  await press('ArrowDown');const down=await state(),afterDown=await axes()
  const arrows=up===before+1010000&&down===before+20000
  const semantic=start.role==='spinbutton'&&start.min==='-2.5'&&start.max==='15'&&start.now==='12.5'&&afterUp.now==='13'&&afterDown.now==='12.5'
  if(strict){assert(arrows);assert(semantic)}else {assert.equal(up,before);assert.equal(down,before);assert.equal(start.role,null)}
  const cdp=await page.context().newCDPSession(page)
  if(strict){
   const wire=await page.evaluate(async(registered)=>{
    const {openWindow,loadTextFonts}=await import('./window.js'),{EV,A11Y_ACT}=await import('./abi.js')
    const {semantics}=await import('./host.js'),bytes=await(await fetch('./surface.wasm')).arrayBuffer()
    const fonts=registered?await loadTextFonts([{face:16,url:'Figtree.ttf',weight:500,range:[300,900]}]):null
    const ui=registered?await openWindow(bytes,520,280,true,fonts,16):await openWindow(bytes,520,280,true,0)
    const sync=semantics(document.createElement('div'),document.createElement('div'),()=>{},()=>{})
    const check=(x,m)=>{if(!x)throw Error(m)}
    try{
     const f=ui.step(1000,EV.tick),n=f.controls.find(c=>c.name==='Quantity'),owner=f.groupOwners.find(m=>m.choice===11)
     check(n&&owner&&n.id===owner.id,'numeric owner missing')
     let p=sync.prepare(f)
     check(p.numberEditors.get(n.id)?.now===12.5&&p.numberEditors.get(n.id)?.min===-2.5&&p.numberEditors.get(n.id)?.max===15&&
       !p.numberEditors.get(n.id).mask&&p.groups.size>0&&p.liveValues.size>0,'mixed owner plan')
     const focused=ui.step(1001,EV.a11yAction,A11Y_ACT.focus,Number(n.id&0xffffffffn),Number(n.id>>32n))
     p=sync.prepare(focused)
     check(p.numberEditors.get(n.id)?.mask===3,'accepted directed key ownership missing')
     const rows=f.groupOwners,edit=change=>rows.map(m=>m===owner?{...m,...change}:m)
     const bad=[
      {...f,groupOwners:[...rows,owner]},
      {...f,groupOwners:edit({id:0n})},
      {...f,groupOwners:edit({role:7})},
      {...f,groupOwners:edit({parent:0n})},
      {...f,groupOwners:edit({name:'Wrong editor'})},
      {...f,groupOwners:edit({value:'fabricated'})},
      {...f,groupOwners:edit({list:0x7fc00000})},
      {...f,groupOwners:edit({posInSet:0x7f800000})},
      {...f,groupOwners:edit({setSize:0xbf800000})},
      {...f,groupOwners:edit({list:0x42c80000})},
      {...f,controls:f.controls.filter(c=>c.id!==owner.id)},
      {...f,controls:f.controls.map(c=>c.id===owner.id?{...c,listAutocomplete:true}:c)},
      {...f,controls:f.controls.map(c=>c.id===owner.id?{...c,ownedNav:1}:c)},
      {...focused,controls:focused.controls.map(c=>c.id===owner.id?{...c,ownedNav:8}:c)},
      {...f,groupOwners:[...rows,{...owner,choice:7}]}
     ]
     let refused=0
     for(const candidate of bad){try{sync.prepare(candidate)}catch(e){if(!String(e).includes('Invalid number editor owner'))throw e;refused++}}
     check(refused===bad.length,'malformed numeric owner accepted')
     return {refused,groups:p.groups.size,live:p.liveValues.size,mask:p.numberEditors.get(n.id).mask}
    }finally{sync.destroy();ui.close()}
   },registered)
   console.log('PASS numeric wire and mixed legacy controls',JSON.stringify(wire))
  }
  const ax=await cdp.send('Accessibility.getFullAXTree')
  const native=ax.nodes.find(n=>!n.ignored&&n.name?.value==='Quantity')
  assert.equal(native.role.value,strict?'spinbutton':'textbox')
  const saved=await state()
  for(const key of ['Shift+ArrowUp','Control+ArrowDown','Alt+ArrowUp','Meta+ArrowDown']){await press(key);assert.equal(await state(),saved)}
  const blocked=async init=>{
   assert.equal(await num.evaluate((e,init)=>!e.dispatchEvent(new KeyboardEvent('keydown',{key:'ArrowUp',bubbles:true,cancelable:true,...init})),init),false)
   await settle();assert.equal(await state(),saved)
  }
  for(const init of [{ctrlKey:true},{metaKey:true},{altKey:true},{shiftKey:true},{isComposing:true},{keyCode:229}])await blocked(init)
  await plain.focus();await press('ArrowUp');await press('ArrowDown');assert.equal(await state(),saved)
  await page.keyboard.insertText('x');await settle();assert.equal(await state(),saved+10)
  assert.equal(await plain.getAttribute('role'),null);assert.equal(await plain.getAttribute('aria-valuenow'),null)
  await num.focus();await num.evaluate(e=>e.setSelectionRange(0,e.value.length));await settle()
  await cdp.send('Input.imeSetComposition',{text:'仮',selectionStart:1,selectionEnd:1});await settle()
  assert(await num.evaluate(e=>e.isComposing()))
  const composing=await state()
  assert.equal(await num.evaluate(e=>!e.dispatchEvent(new KeyboardEvent('keydown',{key:'ArrowUp',bubbles:true,cancelable:true}))),false)
  await settle();assert.equal(await state(),composing)
  await cdp.send('Input.insertText',{text:'仮'});await settle()
  assert.equal(await num.inputValue(),'仮');assert(!await num.evaluate(e=>e.isComposing()))
  assert.equal(Math.floor((await state())/10000),Math.floor(saved/10000))
  await click('Set negative')
  assert.equal(await num.inputValue(),'-2.5')
  if(strict)assert.equal((await axes()).now,'-2.5')
  if(strict){
   const atBound=await state();await press('ArrowDown');assert.equal(await state(),atBound+10000)
   assert.equal(await num.inputValue(),'-2.5');assert.equal((await axes()).now,'-2.5')
  }
  const neg=await state();await press('ArrowUp')
  assert.equal(await state(),strict?neg+1010000:neg)
  await click('Toggle up');const disabledDirection=await state();await press('ArrowUp');assert.equal(await state(),disabledDirection)
  await click('Toggle up')
  await click('Next shape')
  assert.equal(await num.getAttribute('role'),null);assert.equal(await num.getAttribute('aria-valuenow'),null)
  const plainMode=await state();await press('ArrowUp');assert.equal(await state(),plainMode)
  await page.evaluate(()=>window.oldInput=document.querySelector('input[aria-label="Quantity"]'))
  await click('Next shape')
  assert.equal(await page.evaluate(()=>!oldInput.isConnected),true)
  if(strict){
   assert.equal(await num.getAttribute('role'),'spinbutton')
   assert.equal(await loc(page,'Filter').count(),0)
   assert.equal(await plain.getAttribute('aria-valuenow'),null)
  }
  await click('Next shape');assert(await num.isDisabled())
  const disabled=await state()
  await num.evaluate(e=>e.dispatchEvent(new KeyboardEvent('keydown',{key:'ArrowUp',bubbles:true,cancelable:true})));await settle()
  assert.equal(await state(),disabled)
  await click('Next shape');assert.equal(await num.getAttribute('role'),null);assert.equal(await num.getAttribute('aria-valuenow'),null)
  const invalid=await state();await press('ArrowUp');assert.equal(await state(),invalid)
  if(strict){
   for(const mode of [5,6,7]){
    await click('Next shape')
    assert.equal((await state())%10,mode)
    assert.equal(await num.getAttribute('role'),mode===7?'combobox':null)
    assert.equal(await num.getAttribute('aria-valuemin'),null)
    assert.equal(await num.getAttribute('aria-valuemax'),null)
    assert.equal(await num.getAttribute('aria-valuenow'),null)
    const other=await state();await press('ArrowUp');assert.equal(await state(),other)
   }
   await click('Next shape')
   assert.equal(await num.getAttribute('role'),'spinbutton')
   assert.equal(await loc(page,'Filter').getAttribute('aria-valuenow'),null)
   const repeat=await state()
   await page.keyboard.down('ArrowUp');await settle()
   assert.equal(await state(),repeat+1010000)
   await page.keyboard.down('ArrowUp');await settle()
   assert.equal(await state(),repeat+1010000)
   await page.keyboard.up('ArrowUp')
   assert.equal(await page.locator('[role=group][aria-label="Adjustments"]').count(),1)
  }
  await press('Tab');assert.equal(await page.evaluate(()=>document.activeElement?.ariaLabel),'Notes')
  assert.deepEqual(errors,[]);assert.equal(await page.locator('#error').isVisible(),false)
  console.log('RESULT',JSON.stringify({backend,registered,arrows,semantic,start,afterUp,afterDown,controls:true}))
 }finally{await page.close()}
}
;(async()=>{
 const browser=await chromium.launch({executablePath:process.env.CHROME,headless:true,args:['--disable-background-networking','--no-first-run','--enable-gpu','--use-angle=metal']})
 try{for(const backend of ['Canvas 2D','WebGPU'])await run(browser,backend)}finally{await browser.close()}
})().catch(e=>{console.error(e);process.exitCode=1})
