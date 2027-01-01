const assert=require('node:assert/strict'),path=require('node:path')
const {chromium}=require(process.env.PLAYWRIGHT_MODULE||'playwright-core')
const site=path.resolve(process.argv[2]),registered=process.argv.includes('--font')
const oldHost=process.argv.includes('--old-host')?path.resolve(process.argv[process.argv.indexOf('--old-host')+1]):null
const loc=(p,n)=>p.locator('#surface [aria-label="'+n+'"]')
async function run(browser,backend){
  const page=await browser.newPage({viewport:{width:520,height:500},deviceScaleFactor:1,reducedMotion:'reduce'})
  page.setDefaultTimeout(4000)
  const errors=[]
  page.on('pageerror',e=>errors.push(e.message))
  await page.route('**/*',route=>{
    const {origin,pathname}=new URL(route.request().url())
    if(origin!=='http://127.0.0.1')return route.abort()
    if(pathname==='/')return route.fulfill({path:path.join(site,'index.html')})
    if(pathname==='/host.js'&&oldHost)return route.fulfill({path:oldHost})
    if(!/^\/[\w-]+\.(js|wasm|wgsl|ttf)$/.test(pathname))return route.abort()
    return route.fulfill({path:path.join(site,pathname)})
  })
  await page.addInitScript(backend=>{
    if(backend==='Canvas 2D'&&navigator.gpu)navigator.gpu.requestAdapter=async()=>null
    window.writes=[]
    window.failPaint=false
    const p=CanvasRenderingContext2D.prototype,fill=p.fillText
    p.fillText=function(...args){
      if(window.failPaint)throw Error('event notice paint refusal')
      return fill.apply(this,args)
    }
    new MutationObserver(rs=>{
      for(const r of rs)if(r.target.id==='blood-ui-live-polite'||r.target.parentElement?.id==='blood-ui-live-polite'){
        for(const n of r.addedNodes)if(n.textContent)writes.push(n.textContent)
        if(r.type==='characterData'&&r.target.textContent)writes.push(r.target.textContent)
      }
    }).observe(document,{subtree:true,childList:true,characterData:true})
  },backend)
  try{
    await page.goto('http://127.0.0.1/'+(registered?'?font=1':''))
    await page.evaluate(async()=>{await ready})
    if(oldHost){
      await page.locator('#error').filter({hasText:/Invalid number editor owner|Invalid passive group relation/}).waitFor({state:'visible'})
      assert.equal(await page.locator('#surface input').count(),0)
      assert.equal(await page.evaluate(()=>states.length),0)
      assert.deepEqual(await page.evaluate(()=>writes),[])
      console.log('PASS preceding host refuses event owner',backend)
      return
    }
    await page.waitForFunction(b=>document.querySelector('#status').textContent==='Blood / Wasm / '+b,backend)
    if(registered)assert(await page.evaluate(()=>[...document.fonts].some(f=>f.status==='loaded'&&f.family.includes('BloodFace'))))
    assert.equal(await page.locator('#blood-ui-live-polite').getAttribute('aria-live'),'polite')
    // Validate a real exported frame and both existing semantic kinds,
    // not fabricated user-facing controls.
    const wire=await page.evaluate(async(registered)=>{
      const {openWindow,loadTextFonts}=await import('./window.js'),{EV}=await import('./abi.js')
      const {semantics}=await import('./host.js')
      const bytes=await(await fetch('./surface.wasm')).arrayBuffer()
      const fonts=registered?await loadTextFonts([{face:16,url:'Figtree.ttf',weight:500,range:[300,900]}]):null
      const ui=registered?await openWindow(bytes,520,420,true,fonts,16):await openWindow(bytes,520,420,true,0)
      const sync=semantics(document.createElement('div'),document.createElement('div'),()=>{},()=>{})
      const check=(ok,message)=>{if(!ok)throw Error(message)}
      try{
        const f=ui.step(1000,EV.tick),rows=f.groupOwners
        const query=f.controls.find(c=>c.name==='Query'),quantity=f.controls.find(c=>c.name==='Quantity')
        const notice=rows.find(m=>m.choice===12&&m.id===query.id)
        const number=rows.find(m=>m.choice===11&&m.id===quantity.id)
        const numNotice=rows.find(m=>m.choice===12&&m.id===quantity.id)
        const live=rows.find(m=>m.choice===10)
        const p=sync.prepare(f)
        check(p.noticeEvents.size===2&&p.numberEditors.size===1&&p.liveValues.size===1&&
          p.noticeEvents.has(quantity.id)&&p.numberEditors.get(quantity.id)?.now===-2.5&&p.noticeEvents.get(query.id)?.sequence===0n,'coexisting owner plan')
        check(notice&&number&&numNotice&&live&&query.value==='draft'&&quantity.value==='-2.5'&&notice.value===''&&numNotice.value==='','actual wire payload')
        const edit=(target,change)=>rows.map(m=>m===target?{...m,...change}:m)
        const bad=[
          {...f,groupOwners:[...rows,notice]},
          {...f,groupOwners:edit(notice,{id:0n})},
          {...f,groupOwners:edit(notice,{role:7})},
          {...f,groupOwners:edit(notice,{parent:notice.id})},
          {...f,groupOwners:edit(notice,{name:'Wrong'})},
          {...f,groupOwners:edit(notice,{flags:notice.flags^8})},
          {...f,groupOwners:edit(notice,{rect:[0,0,0,0]})},
          {...f,groupOwners:edit(notice,{list:1})},
          {...f,groupOwners:edit(notice,{value:'Not baseline'})},
          {...f,groupOwners:edit(notice,{posInSet:1,value:''})},
          {...f,groupOwners:edit(notice,{posInSet:-1,value:'Wrong'})},
          {...f,controls:f.controls.filter(c=>c.id!==query.id)}
        ]
        let refused=0
        for(const b of bad){try{sync.prepare(b)}catch(e){if(!String(e).includes('Invalid polite event notice'))throw e;refused++}}
        check(refused===bad.length,'malformed event owners admitted')
        let numericRejected=false,liveRejected=false
        try{sync.prepare({...f,groupOwners:edit(number,{list:0x7fc00000})})}catch(e){numericRejected=String(e).includes('Invalid number editor owner')}
        try{sync.prepare({...f,groupOwners:[...rows,live]})}catch(e){liveRejected=String(e).includes('Invalid live status owner')}
        check(numericRejected&&liveRejected,'existing strict owner checks weakened')
        return {refused,numericRejected,liveRejected,notices:p.noticeEvents.size}
      }finally{sync.destroy();ui.close()}
    },registered)
    console.log('PASS actual wire validation',backend,registered?'font':'ordinary',JSON.stringify(wire))

    const query=loc(page,'Query'),number=loc(page,'Quantity')
    const writes=()=>page.evaluate(()=>[...window.writes])
    const state=()=>page.evaluate(()=>states.at(-1))
    const counts=n=>({query:Math.floor(n/1000000),number:Math.floor(n/10000)%100})
    const settle=()=>page.evaluate(()=>new Promise(r=>setTimeout(r,90)))
    const click=async name=>{
      const b=await loc(page,name).boundingBox();assert(b&&b.width>0&&b.height>0)
      await page.mouse.click(b.x+b.width/2,b.y+b.height/2);await settle()
    }
    const focus=async n=>assert(await loc(page,n).evaluate(e=>e===document.activeElement),n+' lost focus')
    const expect=async text=>{await settle();assert.deepEqual(await writes(),text)}
    let messages=[]
    await expect(messages)
    const original=await query.elementHandle()
    await click('Query');await focus('Query')
    assert.equal(await query.inputValue(),'draft')
    assert.equal(await query.getAttribute('role'),'combobox')
    await page.keyboard.press('Tab');await focus('Quantity')
    await page.keyboard.press('Shift+Tab');await focus('Query')
    const complete=async n=>{
      const draft=await query.inputValue()
      await page.keyboard.press('Enter')
      await page.waitForFunction(n=>Math.floor(states.at(-1)/1000000)===n,n)
      messages.push('Operation completed');await expect(messages)
      assert.equal(await query.inputValue(),draft);await focus('Query')
      assert.equal(await query.getAttribute('aria-label'),'Query')
    }
    await complete(1);await complete(2)
    assert(await query.evaluate((e,old)=>e===old,original))
    for(const name of ['Unrelated frame','Older event','Repeat event','Clear notice','Repeat event']){
      const before=await state();await click(name)
      assert.notEqual(await state(),before);await expect(messages)
    }
    await click('Query');await complete(3)
    assert(await query.evaluate((e,old)=>e===old,original))
    const cdp=await page.context().newCDPSession(page)
    await query.evaluate(e=>e.setSelectionRange(0,e.value.length))
    await cdp.send('Input.imeSetComposition',{text:'仮',selectionStart:1,selectionEnd:1})
    await settle()
    assert(await query.evaluate(e=>e.isComposing()))
    await page.keyboard.press('Enter');await settle()
    assert.equal(counts(await state()).query,3)
    await expect(messages)
    if(await query.evaluate(e=>e.isComposing()))await cdp.send('Input.insertText',{text:'仮'})
    await settle()
    assert(!await query.evaluate(e=>e.isComposing()))
    assert.equal(await query.inputValue(),'仮')
    await complete(4)
    await cdp.detach()
    await page.evaluate(()=>{window.failPaint=true})
    const before=await state()
    await page.keyboard.press('Enter')
    await page.waitForFunction(()=>document.querySelector('#error').textContent.includes('event notice paint refusal'))
    await expect(messages)
    assert.equal(await state(),before)
    await page.evaluate(()=>{window.failPaint=false;document.querySelector('#surface').style.height='421px'})
    await page.waitForFunction(()=>Math.floor(states.at(-1)/1000000)===5)
    messages.push('Operation completed');await expect(messages)
    await focus('Query');assert.equal(await query.inputValue(),'仮')
    await click('Unrelated frame');await expect(messages)
    await click('Hide editor');await query.waitFor({state:'detached'});await expect(messages)
    await click('Show editor');await query.waitFor();await expect(messages)
    assert(!await query.evaluate((e,old)=>e===old,original))
    await click('Query');await complete(6)
    await original.dispose()
    await click('Process')
    messages.push('Working');await expect(messages)
    assert.equal(await loc(page,'Process').getAttribute('aria-description'),'Working')
    await focus('Process')
    await click('Quantity')
    const numOriginal=await number.elementHandle()
    const range=async()=>({
      role:await number.getAttribute('role'),now:await number.getAttribute('aria-valuenow'),
      min:await number.getAttribute('aria-valuemin'),max:await number.getAttribute('aria-valuemax'),
      text:await number.inputValue(),
    })
    assert.deepEqual(await range(),{role:'spinbutton',now:'-2.5',min:'-2.5',max:'15',text:'-2.5'})
    await number.evaluate(e=>e.setSelectionRange(0,e.value.length))
    await page.keyboard.insertText('-');await settle();await expect(messages)
    assert.equal(await number.inputValue(),'-');assert.equal((await range()).now,'-2.5')
    await page.keyboard.insertText('2');await settle();await expect(messages)
    assert.equal(await number.inputValue(),'-2');assert.equal((await range()).now,'-2.5')
    await page.keyboard.press('ArrowUp');await page.waitForFunction(()=>Math.floor(states.at(-1)/10000)%100===1)
    messages.push('Quantity adjusted');await expect(messages)
    assert.equal((await range()).now,'-2');assert.equal(Number(await number.inputValue()),-2)
    const draft=await number.inputValue()
    await page.keyboard.press('Enter');await page.waitForFunction(()=>Math.floor(states.at(-1)/10000)%100===2)
    messages.push('Quantity confirmed');await expect(messages)
    assert.equal(await number.inputValue(),draft);assert.equal((await range()).now,'-2')
    await focus('Quantity')
    assert(await number.evaluate((e,old)=>e===old,numOriginal))
    await numOriginal.dispose()
    await page.evaluate(async()=>{(await ready)();ready=boot(1);await ready})
    await page.waitForFunction(()=>states.at(-1)===0)
    await expect(messages)
    await click('Query');await complete(1)
    await expect(messages)
    assert.deepEqual(errors,[])
    console.log('PASS event, stale/clear, IME, rejection/recovery, remount, numeric and existing live behavior',backend,registered?'font':'ordinary',JSON.stringify(messages))
  }finally{await page.close()}
}
;(async()=>{
  const browser=await chromium.launch({executablePath:process.env.CHROME,headless:true,args:['--disable-background-networking','--no-first-run','--enable-gpu','--use-angle=metal']})
  try{for(const backend of ['Canvas 2D','WebGPU'])await run(browser,backend)}finally{await browser.close()}
})().catch(e=>{console.error(e);process.exitCode=1})
