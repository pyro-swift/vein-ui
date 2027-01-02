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


  const region=loc(page,'Region'),notes=loc(page,'Notes')
  const cdp=await page.context().newCDPSession(page)
  const settle=()=>page.evaluate(()=>new Promise(r=>requestAnimationFrame(()=>requestAnimationFrame(r))))
  const press=async key=>{await page.keyboard.press(key);await settle()}
  const hit=async name=>{const b=await loc(page,name).boundingBox();assert(b);await page.mouse.click(b.x+b.width/2,b.y+b.height/2);await settle()}
  const state=()=>page.evaluate(()=>states.at(-1))
  const report=async(stage,open,metadata)=>{
    assert.equal(await region.count(),1)
    const dom=await region.evaluate(e=>{
      const ids=(e.getAttribute('aria-describedby')||'').split(' ').filter(Boolean)
      return {tag:e.tagName,role:e.getAttribute('role'),name:e.getAttribute('aria-label'),expanded:e.getAttribute('aria-expanded'),
        required:e.getAttribute('aria-required'),invalid:e.getAttribute('aria-invalid'),legacyDescription:e.getAttribute('aria-description'),desc:ids.map(id=>document.getElementById(id)?.textContent??null),
        controls:e.getAttribute('aria-controls'),controlsRole:document.getElementById(e.getAttribute('aria-controls'))?.role??null,
        text:e.textContent,value:e.value??null,tab:e.tabIndex}
    })
    const ax=(await cdp.send('Accessibility.getFullAXTree')).nodes.filter(n=>!n.ignored)
    const nodes=ax.filter(n=>n.name?.value==='Region')
    assert.equal(nodes.length,1);assert.equal(nodes[0].role.value,'combobox')
    const props=Object.fromEntries((nodes[0].properties??[]).map(p=>[p.name,p.value.value]))
    const observed={stage,metadataDeclared:metadata,dom,ax:{name:nodes[0].name?.value,value:nodes[0].value?.value??null,description:nodes[0].description?.value??null,required:props.required??null,expanded:props.expanded??null},focus:await page.evaluate(()=>document.activeElement?.ariaLabel),state:await state()}
    console.log('CHOICE',JSON.stringify(observed))
    assert.equal(dom.name,'Region');assert.equal(dom.expanded,String(open))
    assert.equal(dom.tag,open?'DIV':'BUTTON')
    if(open){assert.equal(dom.controlsRole,'listbox');assert.equal(dom.tab,-1)}
    else assert.equal(dom.controls,null)
    // Capture the missing attributes even when native declaration remains true.
    assert.equal(dom.required,null);assert.deepEqual(dom.desc,[])
    assert.notEqual(observed.ax.description,'Choose a region');assert.notEqual(observed.ax.required,true)
    assert.equal(observed.ax.value,null)
    assert.equal(observed.ax.description,open?null:stage==='closed-clear'?'South':'North')
    return observed
  }
  const textControl=async()=>{
    assert.equal(await notes.getAttribute('aria-required'),'true')
    const description=await notes.evaluate(e=>document.getElementById(e.getAttribute('aria-describedby'))?.textContent)
    assert.equal(description,'Optional comment text')
    assert.equal(await loc(page,'Ordinary choice').getAttribute('role'),'combobox')
    assert.equal(await loc(page,'Ordinary choice').getAttribute('aria-required'),null)
    assert(await loc(page,'Disabled choice').isDisabled())
  }
  await textControl()
  const initial=await report('closed',false,true)
  await region.focus();await settle();await press('ArrowDown')
  const expanded=await report('covered',true,true)
  assert.equal(expanded.focus,'North');assert.equal(await state(),10110)
  // The passive covered owner cannot dispatch a hidden trigger action.
  await region.evaluate(e=>e.click());await settle();assert.equal(await state(),10110)
  await press('Escape');const restored=await report('escape-restored',false,true)
  assert.equal(restored.focus,'Region');assert.equal(await state(),11010)
  await textControl()
  await hit('Region');await settle()
  assert.equal((await report('pointer-covered',true,true)).focus,'North')
  await press('ArrowDown');assert.equal(await page.evaluate(()=>document.activeElement?.ariaLabel),'South')
  await press('Enter');assert.equal(await state(),21101)
  const cleared=await report('covered-clear',true,false);assert.equal(cleared.focus,'South')
  await press('Escape')
  assert.equal((await report('closed-clear',false,false)).focus,'Region');assert.equal(await state(),22001)
  await textControl()
  await hit('Restore requirement')
  await report('closed-restored',false,true)
  assert.equal(await state(),22010)
  assert.deepEqual(errors,[]);assert.equal(await page.locator('#error').isVisible(),false)
  // Raw wire distinguishes the loss of producer metadata from its host projection.
  const wire=await page.evaluate(async registered=>{
    const {openWindow,loadTextFonts}=await import('./window.js'),{EV,A11Y_ACT}=await import('./abi.js')
    const bytes=await(await fetch('./surface.wasm')).arrayBuffer()
    const fonts=registered?await loadTextFonts([{face:16,url:'Figtree.ttf',weight:500,range:[300,900]}]):null
    const ui=registered?await openWindow(bytes,520,280,true,fonts,16):await openWindow(bytes,520,280,true,0)
    try{
      const f=ui.step(1000,EV.tick),n=f.controls.find(c=>c.name==='Region')
      const closed=f.semanticOwners.find(m=>m.id===n.id)
      if(!n||!closed||closed.choice!==1||n.value!=='North'||closed.value!=='North'||n.field)throw Error('unexpected closed wire')
      ui.step(1001,EV.a11yAction,A11Y_ACT.focus,Number(n.id&0xffffffffn),Number(n.id>>32n))
      const opened=ui.step(1002,EV.key,0,63233)
      const covered=opened.semanticOwners.find(m=>m.id===n.id)
      if(!covered||covered.choice!==2||covered.value!==''||opened.controls.some(c=>c.id===n.id))throw Error('unexpected covered wire')
      return {closed:{value:closed.value,kind:closed.choice,field:!!n.field},covered:{value:covered.value,kind:covered.choice,real:false}}
    }finally{ui.close()}
  },registered)
  console.log('RESULT',JSON.stringify({backend,registered,wire}))
 }finally{await page.close()}
}
;(async()=>{
 const browser=await chromium.launch({executablePath:process.env.CHROME,headless:true,args:['--disable-background-networking','--no-first-run','--enable-gpu','--use-angle=metal']})
 try{for(const backend of ['Canvas 2D','WebGPU'])await run(browser,backend)}finally{await browser.close()}
})().catch(e=>{console.error(e);process.exitCode=1})
