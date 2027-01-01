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
      if(refuse&&value==='Alpha'){refused++;throw Error('controlled popup paint refusal')}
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
    await press('Tab');await at('Ordinary')
    for(const key of ['ArrowUp','ArrowDown','Home','End'])assert.equal(await synthetic(ctl('Ordinary'),key),false)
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
    if(profile!=='candidate'){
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
