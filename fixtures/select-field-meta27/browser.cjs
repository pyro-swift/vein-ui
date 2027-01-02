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
   await page.locator('#error').filter({hasText:'Invalid field owner relation'}).waitFor({state:'visible'})
   assert.equal(await page.locator('#surface input,#surface button').count(),0)
   console.log('PASS preceding host refused select-only field record',backend);return
  }
  await page.waitForFunction(b=>document.querySelector('#status').textContent==='Blood / Wasm / '+b,backend)
  if(registered)assert(await page.evaluate(()=>[...document.fonts].some(f=>f.status==='loaded'&&f.family.includes('BloodFace'))))


  const region=loc(page,'Region'),notes=loc(page,'Notes')
  const cdp=await page.context().newCDPSession(page)
  const settle=()=>page.evaluate(()=>new Promise(r=>requestAnimationFrame(()=>requestAnimationFrame(r))))
  const press=async key=>{await page.keyboard.press(key);await settle()}
  const hit=async name=>{const b=await loc(page,name).boundingBox();assert(b);await page.mouse.click(b.x+b.width/2,b.y+b.height/2);await settle()}
  const state=()=>page.evaluate(()=>states.at(-1))
  const report=async(stage,open,required,hint=required)=>{
    assert.equal(await region.count(),1)
    const dom=await region.evaluate(e=>{
      const ids=(e.getAttribute('aria-describedby')||'').split(' ').filter(Boolean)
      return {tag:e.tagName,role:e.getAttribute('role'),name:e.getAttribute('aria-label'),expanded:e.getAttribute('aria-expanded'),
        required:e.getAttribute('aria-required'),invalid:e.getAttribute('aria-invalid'),legacyDescription:e.getAttribute('aria-description'),desc:ids.map(id=>document.getElementById(id)?.textContent??null),ids,
        safeRefs:ids.every(id=>{const n=document.getElementById(id);return n?.hidden&&n.tabIndex<0&&n.parentNode===e.parentNode&&[...document.querySelectorAll('[id]')].filter(x=>x.id===id).length===1}),
        controls:e.getAttribute('aria-controls'),controlsRole:document.getElementById(e.getAttribute('aria-controls'))?.role??null,
        text:e.textContent,value:e.value??null,tab:e.tabIndex}
    })
    const ax=(await cdp.send('Accessibility.getFullAXTree')).nodes.filter(n=>!n.ignored)
    const nodes=ax.filter(n=>n.name?.value==='Region')
    assert.equal(nodes.length,1);assert.equal(nodes[0].role.value,'combobox')
    const props=Object.fromEntries((nodes[0].properties??[]).map(p=>[p.name,p.value.value]))
    const observed={stage,requiredDeclared:required,hintCurrent:hint,dom,ax:{name:nodes[0].name?.value,value:nodes[0].value?.value??null,description:nodes[0].description?.value??null,required:props.required??null,expanded:props.expanded??null},focus:await page.evaluate(()=>document.activeElement?.ariaLabel),state:await state()}
    console.log('CHOICE',JSON.stringify(observed))
    assert.equal(dom.name,'Region');assert.equal(dom.expanded,String(open))
    assert.equal(dom.tag,open?'DIV':'BUTTON')
    if(open){assert.equal(dom.controlsRole,'listbox');assert.equal(dom.tab,-1)}
    else assert.equal(dom.controls,null)
    const expectedHint=strict&&hint,expectedRequired=strict&&required
    assert.equal(dom.required,expectedRequired?'true':null)
    assert.deepEqual(dom.desc,expectedHint?['Choose a region']:[])
    assert(dom.safeRefs)
    assert.equal(observed.ax.required===true,expectedRequired)
    assert.equal(observed.ax.value,null) // value remains the separately recorded gap
    const legacy=open?null:stage==='closed-clear'?'South':'North'
    assert.equal(dom.legacyDescription,legacy)
    assert.equal(observed.ax.description,expectedHint?'Choose a region':legacy)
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
  if(strict){
    const oldHint=initial.dom.ids[0]
    await page.evaluate(()=>window.initialTrigger=document.querySelector('[aria-label=Region]'))
    await hit('Hide hint');await report('required-only',false,true,false)
    assert.equal(await page.locator('[id="'+oldHint+'"]').count(),0)
    assert(await page.evaluate(()=>initialTrigger.isConnected))
    await hit('Restore requirement');await report('hint-reappears',false,true,true)
    await hit('Clear required only');await report('hint-only',false,false,true)
    await hit('Restore requirement');await report('both-restored',false,true,true)
    assert(await page.evaluate(()=>initialTrigger===document.querySelector('[aria-label=Region]')))
  }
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
  if(strict)assert.equal(await page.locator('[id="'+expanded.dom.ids[0]+'"]').count(),0)
  await press('Escape')
  assert.equal((await report('closed-clear',false,false)).focus,'Region');assert.equal(await state(),22001)
  await textControl()
  await hit('Restore requirement')
  await report('closed-restored',false,true)
  assert.equal(await state(),22010)
  assert.deepEqual(errors,[]);assert.equal(await page.locator('#error').isVisible(),false)
  // Raw wire distinguishes the loss of producer metadata from its host projection.
  const wire=await page.evaluate(async({registered,strict})=>{
    const {openWindow,loadTextFonts}=await import('./window.js'),{EV,A11Y_ACT,A11Y,STRIDE}=await import('./abi.js')
    const bytes=await(await fetch('./surface.wasm')).arrayBuffer()
    const fonts=registered?await loadTextFonts([{face:16,url:'Figtree.ttf',weight:500,range:[300,900]}]):null
    const make=(mode=0)=>registered?openWindow(bytes,520,280,true,fonts,16+mode):openWindow(bytes,520,280,true,mode)
    const {semantics}=await import('./host.js')
    const makeSync=()=>semantics(document.createElement('div'),document.createElement('div'),()=>{},()=>{})
    const ui=await make()
    const sync=makeSync()
    let observation
    try{
      const f=ui.step(1000,EV.tick),n=f.controls.find(c=>c.name==='Region')
      const closed=f.semanticOwners.find(m=>m.id===n.id)
      if(!n||!closed||closed.choice!==1||n.value!=='North'||closed.value!=='North'||n.field)throw Error('unexpected closed wire')
      ui.step(1001,EV.a11yAction,A11Y_ACT.focus,Number(n.id&0xffffffffn),Number(n.id>>32n))
      const opened=ui.step(1002,EV.key,0,63233)
      const covered=opened.semanticOwners.find(m=>m.id===n.id)
      if(!covered||covered.choice!==2||covered.value!==''||opened.controls.some(c=>c.id===n.id))throw Error('unexpected covered wire')
      observation={closed:{value:closed.value,kind:closed.choice,field:closed.field??null},covered:{value:covered.value,kind:covered.choice,real:false,field:covered.field??null}}
      if(strict){
        const check=(x,m)=>{if(!x)throw Error(m)}
        check(closed.field?.required&&closed.field.hint==='Choose a region','closed raw metadata')
        check(covered.field?.required&&covered.field.hint==='Choose a region','covered raw metadata')
        check(sync.prepare(f).triggers.get(n.id)?.field?.required,'closed accepted plan')
        check(sync.prepare(opened).covered.get(n.id)?.field?.hint==='Choose a region','covered accepted plan')
        check(!opened.controls.some(c=>c.choice&4&&c.field),'ordinary option gained a field owner')
        const bad=[
          {...f,semanticOwners:[...f.semanticOwners,closed]},
          {...f,semanticOwners:f.semanticOwners.map(m=>m===closed?{...m,id:0n}:m)},
          {...f,semanticOwners:f.semanticOwners.map(m=>m===closed?{...m,field:{...m.field,invalid:true}}:m)},
          {...f,semanticOwners:f.semanticOwners.map(m=>m===closed?{...m,field:{...m.field,feedback:'foreign'}}:m)},
          {...f,semanticOwners:f.semanticOwners.map(m=>m===closed?{...m,field:{...m.field,required:false,hint:''}}:m)},
          {...opened,modal:true},
        ]
        let refused=0
        for(const frame of bad){try{sync.prepare(frame)}catch(e){if(!/Invalid (semantic owner|choice field) relation/.test(String(e)))throw e;refused++}}
        check(refused===bad.length,'malformed choice plan accepted')
        observation.planRefused=refused
      }else if(closed.field||covered.field)throw Error('historical owner unexpectedly has metadata')
    }finally{sync.destroy();ui.close()}
    if(strict){
      const grouped=await make(1),gSync=makeSync()
      try{
        const f=grouped.step(1000,EV.tick),owner=f.semanticOwners.find(m=>m.name==='Region')
        if(!f.groupOwners.some(m=>m.id===owner.id&&m.choice===1)||!gSync.prepare(f).triggers.get(owner.id)?.field?.required)throw Error('group duplicate lost choice metadata')
        const malformed=[
          {...f,semanticOwners:f.semanticOwners.map(m=>m===owner?{...m,value:'Foreign selected value'}:m)},
          {...f,semanticOwners:f.semanticOwners.map(m=>m===owner?{...m,id:0n}:m)},
        ]
        let refused=0
        for(const frame of malformed){try{gSync.prepare(frame)}catch(e){if(!String(e).includes('Invalid choice field relation'))throw e;refused++}}
        if(refused!==malformed.length)throw Error('mismatched/orphan duplicate record accepted')
        observation.group=true
      }finally{gSync.destroy();grouped.close()}
      const modal=await make(2),mSync=makeSync()
      try{
        const f=modal.step(1000,EV.tick),owner=f.semanticOwners.find(m=>m.name==='Modal choice')
        if(!f.modal||!owner||owner.field||!mSync.prepare(f).triggers.has(owner.id))throw Error('modal choice control missing or granted metadata')
        let blocked=false
        const forged={...f,semanticOwners:f.semanticOwners.map(m=>m===owner?{...m,field:{required:true,invalid:false,hint:'Modal hint',feedback:''}}:m)}
        try{mSync.prepare(forged)}catch(e){if(!String(e).includes('Invalid choice field relation'))throw e;blocked=true}
        if(!blocked)throw Error('modal fabricated field accepted')
        observation.modal=true
      }finally{mSync.destroy();modal.close()}
      // Corrupt only the actual exported field-owner records in a local test
      // instance, before the real window decoder consumes them.
      const original=WebAssembly.instantiate
      const edits=[
        (v,c)=>v.setBigUint64(c+A11Y.id,0n,true),
        (v,c)=>v.setBigUint64(c+A11Y.parent,v.getBigUint64(c+A11Y.parent,true)^1n,true),
        (v,c)=>v.setUint16(c+A11Y.reserved,2,true),
        (v,c)=>v.setUint32(c+A11Y.pad,1,true),
        (v,c)=>v.setUint8(c+A11Y.flags,v.getUint8(c+A11Y.flags)^128),
        (v,c)=>v.setFloat32(c+A11Y.w,0,true),
        (v,c)=>v.setUint32(c+A11Y.valueLen,1,true),
        (v,c,other)=>new Uint8Array(v.buffer).copyWithin(other,c,c+STRIDE.control),
        (v,c)=>v.setUint32(c+A11Y.posInSet,v.getUint32(c+A11Y.posInSet,true)^1,true),
      ]
      let refused=0
      for(const edit of edits){
        let touched=false,instance
        WebAssembly.instantiate=async(...args)=>{
          const real=await original(...args),e=real.exports
          return {exports:{...e,read_surface_field_owners:(handle,ptr,cap)=>{
            const count=e.read_surface_field_owners(handle,ptr,cap)
            if(count>=2&&count<=cap){
              const v=new DataView(e.memory.buffer),rows=Array.from({length:count},(_,i)=>ptr+i*STRIDE.control)
              const c=rows.find(p=>v.getUint8(p+A11Y.role)===7),other=rows.find(p=>v.getUint8(p+A11Y.role)===8)
              if(c===undefined||other===undefined)throw Error('expected actual choice and text owner')
              edit(v,c,other);touched=true
            }
            return count
          }}}
        }
        try{
          instance=await make()
          try{instance.step(1000,EV.tick)}catch(e){if(!String(e).includes('Invalid field owner relation'))throw e;refused++}
          if(!touched)throw Error('raw mutation did not reach actual record')
        }finally{WebAssembly.instantiate=original;instance?.close()}
      }
      if(refused!==edits.length)throw Error('malformed raw field records accepted')
      observation.wireRefused=refused
    }
    return observation
  },{registered,strict})
  console.log('RESULT',JSON.stringify({backend,registered,wire}))
 }finally{await page.close()}
}
;(async()=>{
 const browser=await chromium.launch({executablePath:process.env.CHROME,headless:true,args:['--disable-background-networking','--no-first-run','--enable-gpu','--use-angle=metal']})
 try{for(const backend of ['Canvas 2D','WebGPU'])await run(browser,backend)}finally{await browser.close()}
})().catch(e=>{console.error(e);process.exitCode=1})
