const assert=require('node:assert/strict')
const path=require('node:path')
const fs=require('node:fs')
const crypto=require('node:crypto')
const {chromium}=require(process.env.PLAYWRIGHT_MODULE||'playwright-core')
const site=path.resolve(process.argv[2])
const manifest=fs.readFileSync(site+'.sha256','utf8').trim().split('\n')
assert.deepEqual(fs.readdirSync(site).map(name=>crypto.createHash('sha256').update(fs.readFileSync(path.join(site,name))).digest('hex')+'  '+name).sort(),manifest.slice().sort())
const expected=process.argv[3]==='fixed'
const controls=process.argv[4]==='controls'
const registered=process.argv.includes('--font')
const combined=process.argv.includes('--combined')
async function run(browser,backend,owned){
  const claimed=expected&&owned
  const page=await browser.newPage({viewport:{width:358,height:580},reducedMotion:'reduce'})
  page.setDefaultTimeout(5000)
  const errors=[];page.on('pageerror',e=>errors.push(e.message))
  try{
    const requests=[]
    await page.route('**/*',r=>{
      const {origin,pathname}=new URL(r.request().url())
      if(origin!=='http://127.0.0.1')return r.abort()
      if(pathname==='/')return r.fulfill({path:path.join(site,'index.html')})
      if(!/^\/[\w-]+\.(js|wasm|wgsl|ttf)$/.test(pathname))return r.abort()
      if(pathname.endsWith('.ttf'))requests.push(pathname)
      return r.fulfill({path:path.join(site,pathname)})
    })
    await page.addInitScript(backend=>{
      if(backend==='Canvas 2D'&&navigator.gpu)navigator.gpu.requestAdapter=async()=>null
      if (typeof CanvasRenderingContext2D!=='undefined'){
        const proto=CanvasRenderingContext2D.prototype,paint=proto.fillText
        window.overviewFonts=[]
        proto.fillText=function(text,...args){if(text==='Overview')overviewFonts.push(this.font);return paint.call(this,text,...args)}
      }
      window.compositionListeners=new WeakMap()
      const add=EventTarget.prototype.addEventListener,remove=EventTarget.prototype.removeEventListener
      const track=(target,type,callback,adding)=>{
        if(!(target instanceof HTMLInputElement)||!['compositionstart','compositionend'].includes(type))return
        let entry=compositionListeners.get(target)
        if(!entry){entry={compositionstart:new Set(),compositionend:new Set()};compositionListeners.set(target,entry)}
        if(adding)entry[type].add(callback);else entry[type].delete(callback)
      }
      EventTarget.prototype.addEventListener=function(type,callback,...rest){track(this,type,callback,true);return add.call(this,type,callback,...rest)}
      EventTarget.prototype.removeEventListener=function(type,callback,...rest){track(this,type,callback,false);return remove.call(this,type,callback,...rest)}
      window.compositionGuardSamples=[]
      document.addEventListener('compositionstart',e=>{
        if(e.target?.ariaLabel!=='Entry'||e.target.value!=='')return
        const prevented=!e.target.dispatchEvent(new KeyboardEvent('keydown',{key:'Backspace',bubbles:true,cancelable:true}))
        compositionGuardSamples.push({composing:e.target.isComposing(),prevented})
      })
      window.events=[]
      for(const kind of ['keydown','beforeinput','input','compositionstart','compositionupdate','compositionend'])
        document.addEventListener(kind,e=>events.push({kind,key:e.key||'',type:e.inputType||'',repeat:!!e.repeat,
          composing:!!e.isComposing,value:e.target?.value??null,prevented:e.defaultPrevented}))
    },backend)
    const query=new URLSearchParams()
    if(combined)query.set('key','1')
    if(owned)query.set('owned','1')
    if(registered)query.set('font','1')
    await page.goto('http://127.0.0.1/?'+query.toString(),{waitUntil:'domcontentloaded'})
    await page.evaluate(async()=>{await ready})
    await page.waitForFunction(b=>document.querySelector('#status').textContent==='Blood / Wasm / '+b,backend)
    if(combined){
      assert.deepEqual(requests,registered?['/Figtree.ttf']:[])
      const measurement=await page.evaluate(async registered=>{
        const render=await import('./render.js'),fonts=[...new Set(overviewFonts)]
        if(fonts.length!==1)throw Error('expected one actual paint font')
        const ctx=document.createElement('canvas').getContext('2d');ctx.font=fonts[0]
        return {font:fonts[0],reference:(registered?render.registeredTextExtent(ctx,'Overview'):ctx.measureText('Overview')).width+24,
          loaded:[...document.fonts].filter(f=>f.status==='loaded').map(f=>f.family),
          widths:[...document.querySelectorAll('#access button[aria-label=Overview]')].map(b=>parseFloat(b.style.width))}
      },registered)
      assert.equal(measurement.widths.length,2)
      for(const width of measurement.widths)assert.ok(Math.abs(width-measurement.reference)<.03,JSON.stringify(measurement))
      assert.equal(measurement.font.includes('BloodFace'),registered)
      assert.equal(measurement.loaded.some(f=>f.includes('BloodFace')),registered)
      if(registered)assert.ok(measurement.font.startsWith('500 13px'))
      console.log('MEASURE',JSON.stringify(measurement))
    }
    const field=page.getByRole('textbox',{name:'Entry'})
    await field.click()
    const settle=()=>page.evaluate(()=>new Promise(done=>requestAnimationFrame(()=>requestAnimationFrame(done))))
    const state=async n=>{await settle();const receipt=await page.evaluate(()=>({states:[...states],events:[...events]}));assert.equal(receipt.states.at(-1),n,JSON.stringify(receipt))}
    const take=()=>page.evaluate(()=>events.splice(0))
    const press=async (key,n,claim=false,edit=false)=>{
      await take();await page.keyboard.press(key);await state(n)
      const log=await take(),down=log.find(e=>e.kind==='keydown'&&e.key==='Backspace')
      assert.equal(down?.prevented,claim,JSON.stringify(log))
      if (claim) assert.ok(!log.some(e=>e.kind==='beforeinput'||e.kind==='input'),JSON.stringify(log))
      if (edit||(!claim&&key==='Backspace')) {
        const before=log.find(e=>e.kind==='beforeinput')
        assert.equal(before?.type,'deleteContentBackward',JSON.stringify(log))
        assert.equal(before?.prevented,true,JSON.stringify(log))
      }
      console.log(key,JSON.stringify(log))
    }
    await state(0)
    let n=claimed?100:0
    await press('Backspace',n,claimed)
    assert.equal(await field.inputValue(),'')
    await page.keyboard.insertText('a');await state(++n)
    assert.equal(await field.inputValue(),'a')
    await press('Backspace',++n,false,true)
    assert.equal(await field.inputValue(),'')
    if (claimed) n+=100
    await press('Backspace',n,claimed)
    await press('Shift+Backspace',n)
    assert.equal(await field.inputValue(),'')
    if(controls){
      await take()
      // Repeated browser keydown must not send another command.
      await page.keyboard.down('Backspace')
      if(claimed)n+=100
      await state(n)
      await page.keyboard.down('Backspace');await state(n)
      await page.keyboard.up('Backspace')
      const repeated=(await take()).filter(e=>e.kind==='keydown')
      assert.deepEqual(repeated.map(e=>[e.repeat,e.prevented]),[[false,claimed],[true,false]])
      const rejected=async (loc,init={})=>{
        const prevented=await loc.evaluate((el,init)=>!el.dispatchEvent(new KeyboardEvent('keydown',{key:'Backspace',bubbles:true,cancelable:true,...init})),init)
        assert.equal(prevented,false)
        await state(n)
      }
      for(const init of [{ctrlKey:true},{metaKey:true},{altKey:true},{shiftKey:true},{repeat:true},{isComposing:true},{keyCode:229}])
        await rejected(field,init)
      const subscriptions=loc=>loc.evaluate(el=>{
        const entry=compositionListeners.get(el)
        return [entry?.compositionstart.size??0,entry?.compositionend.size??0]
      })
      assert.deepEqual(await subscriptions(field),[1,1])
      await page.bringToFront();await field.focus();await settle()
      const cdp=await page.context().newCDPSession(page)
      const preedit=async text=>{
        await cdp.send('Input.imeSetComposition',{text,selectionStart:text.length,selectionEnd:text.length})
        await settle()
        const live=await field.evaluate(el=>({active:el===document.activeElement,value:el.value,composing:el.isComposing()}))
        assert.deepEqual(live,{active:true,value:text,composing:true})
        await state(n)
      }
      await take()
      await preedit('あ')
      const imeTrace=await take()
      assert.ok(imeTrace.some(e=>e.kind==='compositionstart'))
      assert.deepEqual(await page.evaluate(()=>compositionGuardSamples),[{composing:true,prevented:false}])
      await preedit('あい')
      await rejected(field)
      await cdp.send('Input.insertText',{text:'あい'})
      await state(++n)
      assert.equal(await field.inputValue(),'あい')
      assert.equal(await field.evaluate(el=>el.isComposing()),false)
      await press('Backspace',++n,false,true)
      assert.equal(await field.inputValue(),'あ')
      await press('Backspace',++n,false,true)
      assert.equal(await field.inputValue(),'')
      // Cancel an actual preedit, then press Backspace during another one.
      await preedit('仮')
      await cdp.send('Input.imeSetComposition',{text:'',selectionStart:0,selectionEnd:0})
      await state(n)
      assert.equal(await field.inputValue(),'')
      assert.equal(await field.evaluate(el=>el.isComposing()),false)
      await preedit('仮')
      await take();await page.keyboard.press('Backspace');await state(n)
      console.log('IME Backspace',JSON.stringify(await take()))
      await cdp.send('Input.imeSetComposition',{text:'',selectionStart:0,selectionEnd:0})
      await state(n)
      assert.equal(await field.inputValue(),'')
      // The actual non-composing deletion returned DOM to its synced value
      // without compositionend. A following real character must not be lost.
      assert.equal(await field.evaluate(el=>el.isComposing()),false)
      await page.keyboard.press('x');await state(++n)
      assert.equal(await field.inputValue(),'x')
      console.log('IME update/commit/cancel',JSON.stringify({samples:await page.evaluate(()=>compositionGuardSamples),edits:n%100}))
      await cdp.detach()
      const ro=page.getByLabel('Read only')
      assert.equal(await ro.evaluate(el=>el.readOnly),true)
      await ro.focus();await settle()
      assert.equal(await ro.evaluate(el=>el===document.activeElement),true)
      assert.equal(await field.evaluate(el=>el.isComposing()),false)
      assert.equal(await field.inputValue(),'x')
      await state(n)
      await rejected(ro)
      const disabled=page.getByLabel('Disabled')
      assert.equal(await disabled.evaluate(el=>el.disabled),true)
      await rejected(disabled)
      await field.focus();await settle()
      assert.equal(await field.inputValue(),'x')
      await press('Backspace',++n,false,true)
      assert.equal(await field.inputValue(),'')
      // A subsequent genuine composition still commits only once.
      const again=await page.context().newCDPSession(page)
      await again.send('Input.imeSetComposition',{text:'仮',selectionStart:1,selectionEnd:1})
      await state(n)
      assert.equal(await field.evaluate(el=>el.isComposing()),true)
      await again.send('Input.insertText',{text:'仮'})
      await state(++n)
      assert.equal(await field.inputValue(),'仮')
      assert.equal(await field.evaluate(el=>el.isComposing()),false)
      await again.detach()
      await press('Backspace',++n,false,true)
      assert.equal(await field.inputValue(),'')
      const stale=await field.elementHandle()
      await page.getByLabel('Other').focus()
      await page.keyboard.press('Enter');await state(n)
      assert.equal(await stale.evaluate(el=>el.isConnected),false)
      assert.deepEqual(await subscriptions(stale),[0,0])
      assert.deepEqual(await subscriptions(field),[1,1])
      await stale.evaluate(el=>el.dispatchEvent(new CompositionEvent('compositionstart',{bubbles:true,data:'stale'})))
      assert.equal(await stale.evaluate(el=>el.isComposing()),false)
      await state(n)
      assert.equal(await field.evaluate(el=>el===document.activeElement),true)
      await rejected(stale)
      if(claimed)n+=100
      await press('Backspace',n,claimed)
      const last=await field.elementHandle()
      await page.evaluate(async()=>{(await ready)()})
      assert.deepEqual(await subscriptions(last),[0,0])
      await last.evaluate(el=>el.dispatchEvent(new CompositionEvent('compositionstart',{bubbles:true,data:'stale'})))
      assert.equal(await last.evaluate(el=>el.isComposing()),false)
      await state(n)
    }
    assert.deepEqual(errors,[])
    console.log('PASS',backend,owned?'owned':'masked','states',await page.evaluate(()=>JSON.stringify(states)),'events',await page.evaluate(()=>JSON.stringify(events)))
  }finally{await page.close()}
}
async function main(){
  const browser=await chromium.launch({executablePath:process.env.CHROME,headless:true,
    args:['--disable-background-networking','--no-first-run','--enable-gpu','--use-angle=metal']})
  try{
    console.log(browser.version())
    const failures=[]
    for(const b of ['Canvas 2D','WebGPU'])for(const owned of [false,true]) {
      try{await run(browser,b,owned)}catch(err){console.error('FAIL',b,owned,err);failures.push(err)}
    }
    assert.equal(failures.length,0,'Every browser lane must pass')
  }
  finally{await browser.close()}
}
main().catch(e=>{console.error(e);process.exitCode=1})
