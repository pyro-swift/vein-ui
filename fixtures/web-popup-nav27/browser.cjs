const assert = require('node:assert/strict')
const fs = require('node:fs')
const http = require('node:http')
const path = require('node:path')
const {chromium} = require(process.env.PLAYWRIGHT_MODULE || 'playwright-core')
const root = path.resolve(process.argv[2])
const profiles = (process.argv[3] || 'parent,candidate').split(',')
const types = {js:'text/javascript', wasm:'application/wasm', html:'text/html', wgsl:'text/plain'}
const server = http.createServer((req,res)=>{
  const [,profile,asset] = new URL(req.url,'http://localhost').pathname.split('/')
  if (!profiles.includes(profile) || !/^[a-zA-Z0-9_.-]+$/.test(asset||'')) return res.writeHead(404).end()
  fs.readFile(path.join(root,profile,asset),(err,data)=>{
    if(err)return res.writeHead(404).end()
    res.writeHead(200,{'Content-Type':types[asset.split('.').pop()]})
    res.end(data)
  })
})

async function replay(browser,backend,profile) {
  const page=await browser.newPage({viewport:{width:358,height:600},reducedMotion:'reduce'})
  page.setDefaultTimeout(5000)
  const errors=[]
  page.on('pageerror',e=>errors.push(e.message))
  const origin='http://127.0.0.1:'+server.address().port
  await page.route(u=>u.origin!==origin,r=>r.abort())
  await page.addInitScript((backend)=>{
    if(backend==='Canvas 2D')Object.defineProperty(navigator,'gpu',{value:undefined})
    const text=CanvasRenderingContext2D.prototype.fillText
    window.counters={};window.refuse=false;window.refused=0
    CanvasRenderingContext2D.prototype.fillText=function(value,...args){
      if((refuse===true&&value==='Alpha')||value===refuse){refused++;throw Error('controlled popup paint refusal')}
      const match=/^(Opens|Moves|Picks|Ordinary|Selected): (\d+)$/.exec(value)
      if(match)counters[match[1]]=Number(match[2])
      return text.call(this,value,...args)
    }
  },backend)
  const ctl=name=>page.getByLabel(name,{exact:true})
  const focus=async name=>{
    await ctl(name).waitFor()
    await ctl(name).focus()
    assert.equal(await ctl(name).evaluate(el=>el===document.activeElement),true)
  }
  const at=name=>page.waitForFunction(n=>document.activeElement?.ariaLabel===n,name)
  const count=(key,value)=>page.waitForFunction(([k,v])=>counters[k]===v,[key,value])
  const click=async name=>{
    await ctl(name).waitFor()
    const r=await ctl(name).boundingBox()
    await page.mouse.click(r.x+r.width/2,r.y+r.height/2)
  }
  const press=key=>page.keyboard.press(key)
  const absent=()=>ctl('Alpha').waitFor({state:'detached'})
  const synthetic=(locator,key,extra={})=>locator.evaluate((el,{key,extra})=>{
    const event=new KeyboardEvent('keydown',{key,bubbles:true,cancelable:true,...extra})
    if(extra.legacyIme)Object.defineProperty(event,'keyCode',{value:229})
    el.dispatchEvent(event)
    return event.defaultPrevented
  },{key,extra})
  const settle=()=>page.evaluate(()=>new Promise(done=>requestAnimationFrame(()=>requestAnimationFrame(done))))
  try {
    await page.goto(origin+'/'+profile+'/index.html')
    await page.waitForFunction(l=>document.getElementById('status').textContent==='Blood / Wasm / '+l,backend)
    await focus('Choose')
    // Preserve ordinary native focus traversal and unbound key defaults.
    await press('Tab');await at('After')
    for(const key of ['ArrowUp','ArrowDown','Home','End'])assert.equal(await synthetic(ctl('After'),key),false)
    await press('Enter');await count('Ordinary',1)
    await focus('Notes');await page.keyboard.insertText('abcd')
    // Home/End have platform-specific native caret behavior; the host must
    // not intercept them in a plain field. Verify actual horizontal caret keys.
    for(const key of ['Home','End'])assert.equal(await synthetic(ctl('Notes'),key),false)
    await ctl('Notes').evaluate(el=>el.setSelectionRange(0,0))
    await press('ArrowRight');assert.equal(await ctl('Notes').evaluate(el=>el.selectionStart),1)
    await press('ArrowLeft');assert.equal(await ctl('Notes').evaluate(el=>el.selectionStart),0)
    // Existing editable suggestion navigation remains a distinct accepted path.
    await focus('Query');await page.keyboard.insertText('a');await ctl('Amber').waitFor()
    await press('ArrowDown');await press('Enter');await ctl('Amber').waitFor({state:'detached'})
    assert.equal(await ctl('Query').inputValue(),'Amber');await at('Query')
    await focus('Choose')
    for(const mod of ['isComposing','shiftKey','metaKey','ctrlKey','altKey','legacyIme'])
      assert.equal(await synthetic(ctl('Choose'),'ArrowDown',{[mod]:true}),false)
    await press('ArrowDown')
    if(!['candidate','baseline','exit'].includes(profile)){
      await settle();assert.equal(await ctl('Alpha').count(),0);await count('Opens',0)
      await click('Choose');await at('Alpha');await count('Opens',1)
      await press('End');await settle();await at('Alpha');await count('Moves',0)
      await press('ArrowDown');await at('Gamma');await count('Moves',1)
      await press('Home');await settle();await at('Gamma');await count('Moves',1)
      await press('Escape');await absent();await at('Choose')
      await press('ArrowDown');await settle();assert.equal(await ctl('Alpha').count(),0);await count('Opens',1)
      await click('Choose');await at('Alpha');await press('Enter');await absent();await count('Picks',1)
      console.log('PASS',backend,profile,'closed Down and open Home/End defects reproduced; existing arrow and Enter control')
    }else{
      await at('Alpha');await count('Opens',1)
      assert.equal(await ctl('Beta').isDisabled(),true)
      // A different presented row cannot claim the focused control's binding.
      assert.equal(await synthetic(ctl('Gamma'),'Home'),false)
      assert.equal(await synthetic(ctl('Gamma'),'ArrowDown'),false)
      await press('End');await at('Gamma');await count('Moves',1)
      await press('Home');await at('Alpha');await count('Moves',2)
      await press('Home');await at('Alpha');await count('Moves',3)
      await press('ArrowDown');await at('Gamma');await count('Moves',4)
      await press('End');await at('Gamma');await count('Moves',5)
      await press('Escape');await absent();await at('Choose')
      await press('ArrowDown');await at('Alpha');await count('Opens',2)
      const old=await ctl('Alpha').elementHandle()
      await click('Replace popup');await at('Alpha')
      assert.equal(await old.evaluate(el=>el.isConnected),false)
      assert.equal(await old.evaluate(el=>{
        const e=new KeyboardEvent('keydown',{key:'End',bubbles:true,cancelable:true})
        el.dispatchEvent(e);return e.defaultPrevented
      }),false)
      await press('End');await at('Gamma');await count('Moves',6)
      await press('Enter');await absent();await count('Picks',1);await count('Selected',2);await at('Choose')
      // Rejected frame cannot publish a new focus/key owner, nor retain stale authorization.
      await page.evaluate(()=>{window.refuse=true})
      await press('ArrowDown')
      await page.waitForFunction(()=>refused>0)
      assert.equal(await ctl('Alpha').count(),0)
      assert.equal(await synthetic(ctl('Choose'),'ArrowDown'),false)
      await page.evaluate(()=>{window.refuse=false})
      await page.setViewportSize({width:360,height:600})
      await at('Alpha');await count('Opens',3)
      await press('End');await at('Gamma');await count('Moves',7)
      await press('Escape');await absent();await at('Choose')
      await count('Picks',1)
      console.log('PASS',backend,profile,'accepted owner navigation, boundary, replace, reject, recover')
    }
    if(profile==='baseline'||profile==='exit'){
      // With no explicit Tab bindings, an overlay still uses native traversal.
      await press('ArrowDown');await at('Alpha')
      await press('Tab');await at('Gamma')
      await press('Shift+Tab');await at('Alpha')
      await press('Escape');await absent();await at('Choose')
      await click('Use backdrop')
      await focus('Before');await press('Tab');await at('Choose')
      await press('ArrowDown');await at('Alpha')
      await press('ArrowDown');await at('Gamma')
      await press('Escape');await absent();await at('Choose')
      await page.evaluate(()=>{
        window.trail=[]
        document.addEventListener('focusin',e=>trail.push(e.target.ariaLabel||e.target.id||e.target.tagName))
      })
      for(const [key,from,to] of [['Tab','Alpha','After'],['Shift+Tab','Gamma','Before']]){
        await press('ArrowDown');await at('Alpha')
        if(from==='Gamma'){await press('End');await at('Gamma')}
        assert.equal(await synthetic(ctl('Beta'),'Tab'),false)
        for(const mod of ['isComposing','metaKey','ctrlKey','altKey','legacyIme'])
          assert.equal(await synthetic(ctl(from),'Tab',{[mod]:true}),false)
        if(profile==='exit')assert.equal(await synthetic(ctl(from),'Tab',{repeat:true}),true)
        await page.evaluate(()=>trail.length=0)
        await press(key);await settle()
        const path=await page.evaluate(()=>trail)
        console.log(backend,profile,key,path)
        if(profile==='baseline'){
          await at(from==='Gamma'?'Alpha':'Gamma')
          await press('Escape');await absent();await at('Choose')
        }else{
          await absent();await at(to)
          assert.deepEqual(path,['Choose',to])
          await press(key==='Tab'?'Shift+Tab':'Tab');await at('Choose')
        }
        await count('Picks',1);await count('Selected',2);await count('Ordinary',1)
      }
      if(profile==='exit'){
        // Refuse the dismissal frame, then recover. A failed dispatch must not
        // leak the original Tab into the still-present DOM or replay it later.
        await press('ArrowDown');await at('Alpha')
        await page.evaluate(()=>{trail.length=0;window.refused=0;window.refuse='Choose'})
        await press('Tab');await page.waitForFunction(()=>refused>0)
        await at('Alpha');assert.deepEqual(await page.evaluate(()=>trail),[])
        await page.evaluate(()=>{window.refuse=false})
        await page.setViewportSize({width:358,height:600})
        await absent();await at('Choose');await settle()
        assert.deepEqual(await page.evaluate(()=>trail),['Choose'])
        // Removing the anchor retires the old key owner. Resizing it back
        // cannot revive a detached option or commit a selection.
        await press('ArrowDown');await at('Alpha')
        const old=await ctl('Alpha').elementHandle()
        await page.setViewportSize({width:290,height:600});await absent()
        assert.equal(await synthetic(old,'Tab'),false)
        await page.setViewportSize({width:358,height:600});await ctl('Alpha').waitFor()
        await press('Enter');await settle();await count('Picks',1)
        await focus('Alpha');await press('Escape');await absent();await at('Choose')
        // A declared but disabled trigger is not a traversal origin.
        await press('ArrowDown');await at('Alpha')
        await page.setViewportSize({width:335,height:600});await settle()
        await page.evaluate(()=>trail.length=0)
        await press('Tab');await absent();await settle()
        assert.equal(await ctl('Choose').isDisabled(),true)
        assert.equal(await page.evaluate(()=>trail.some(n=>['Choose','Before','After'].includes(n))),false)
        await page.setViewportSize({width:358,height:600});await settle()
        await count('Picks',1);await count('Ordinary',1)
      }
      // The second dialog also declares both exit bindings on its options.
      for(const mode of (profile==='exit'?['modal','modal with exit']:['modal'])){
        await click('Use '+mode)
        await focus('Choose');await press('ArrowDown');await at('Alpha')
        assert.equal(await page.locator('#access-overlay').getAttribute('aria-modal'),'true')
        await page.evaluate(()=>trail.length=0)
        await press('Shift+Tab');await settle()
        if(profile==='exit'){
          await at('Gamma');await press('Tab');await at('Alpha')
          assert.deepEqual(await page.evaluate(()=>trail),['Gamma','Alpha'])
          await press('Escape');await absent();await at('Choose')
          await count('Picks',1)
        }else{
          assert.equal(await page.evaluate(()=>document.activeElement.tagName),'BODY')
        }
        console.log('PASS',backend,profile,mode)
      }
    }
    assert.deepEqual(errors,[])
  }finally{await page.close()}
}

async function main(){
  for(const profile of profiles){
    const sums=fs.readFileSync(path.join(root,profile+'.sha256'),'utf8')
    for(const file of ['host.js','window.js','abi.js','render.js','editor.js','trap.js','ui.wgsl','surface.wasm']){
      const digest=require('node:crypto').createHash('sha256').update(fs.readFileSync(path.join(root,profile,file))).digest('hex')
      assert.ok(sums.split('\n').includes(digest+'  '+file),profile+'/'+file)
    }
  }
  await new Promise(r=>server.listen(0,'127.0.0.1',r))
  const browser=await chromium.launch({executablePath:process.env.CHROME,headless:true,args:['--disable-background-networking','--no-first-run','--enable-gpu',...(process.platform==='darwin'?['--use-angle=metal']:[])]})
  try{
    console.log(browser.version())
    for(const backend of ['Canvas 2D','WebGPU'])for(const profile of profiles)await replay(browser,backend,profile)
  }finally{await browser.close()}
}
main().catch(e=>{console.error(e);process.exitCode=1}).finally(()=>server.close())
