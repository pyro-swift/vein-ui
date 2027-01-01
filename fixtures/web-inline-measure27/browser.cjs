const assert = require('node:assert/strict')
const path = require('node:path')
const {chromium} = require(process.env.PLAYWRIGHT_MODULE || 'playwright-core')
const root = path.resolve(process.argv[2])
const profiles = (process.argv[3] || 'parent,candidate,import-free').split(',')

async function replay(browser, backend, profile, reducedMotion, refuse = false) {
  const page = await browser.newPage({viewport:{width:420,height:560},deviceScaleFactor:1,reducedMotion})
  page.setDefaultTimeout(5000)
  const site = path.join(root,profile)
  try {
    await page.route('**/*',route => {
      const {origin,pathname} = new URL(route.request().url())
      if(origin!=='http://127.0.0.1')return route.abort()
      if(pathname==='/')return route.fulfill({path:path.join(site,'index.html')})
      if(!/^\/[\w-]+\.(js|wasm|wgsl)$/.test(pathname))return route.abort()
      return route.fulfill({path:path.join(site,pathname)})
    })
    await page.addInitScript(backend=>{
      if(backend==='Canvas 2D' && navigator.gpu)navigator.gpu.requestAdapter=async()=>null
      const proto=CanvasRenderingContext2D.prototype, measure=proto.measureText
      window.queries=[];window.refuse=false
      proto.measureText=function(text){
        if(text.startsWith('query-only-')){
          queries.push(text)
          if(window.refuse)throw Error('controlled draw measurement refusal')
        }
        return measure.call(this,text)
      }
    },backend)
    await page.goto('http://127.0.0.1/',{waitUntil:'domcontentloaded'})
    await page.evaluate(async()=>{await ready})
    await page.waitForFunction(b=>document.querySelector('#status').textContent==='Blood / Wasm / '+b,backend)
    const ctl=name=>page.getByLabel(name,{exact:true})
    const box=async name=>{await ctl(name).waitFor();return ctl(name).boundingBox()}
    const near=(x,y)=>assert.ok(Math.abs(x-y)<.03,JSON.stringify({x,y}))
    const at=name=>page.waitForFunction(n=>document.activeElement?.ariaLabel===n,name)
    const state=n=>page.waitForFunction(n=>states.at(-1)===n,n)
    const click=async name=>{const b=await box(name);await page.mouse.click(b.x+b.width/2,b.y+b.height/2)}
    const pair=async()=>{
      const widths=await ctl('Overview').evaluateAll(bs=>bs.map(b=>parseFloat(b.style.width)))
      assert.equal(widths.length,2)
      const expected=await page.evaluate(async()=>{
        const {textFont}=await import('./render.js')
        const ctx=document.createElement('canvas').getContext('2d')
        ctx.font=textFont(1,13)
        return ctx.measureText('Overview').width+24
      })
      const measured=profile!=='import-free'
      near(widths[0],['candidate','capped-parent'].includes(profile)?expected:86.4)
      near(widths[1],measured?expected:80)
      console.log(backend,profile,reducedMotion,'draw / Hug / browser',...widths,expected)
    }
    await state(0);await pair()
    const initial=await box('After')
    await page.evaluate(value=>{window.refuse=value},refuse)
    await click('Open')
    if(refuse){
      await page.waitForFunction(()=>!document.querySelector('#access button'))
      assert.deepEqual(await page.evaluate(()=>states),[0])
      console.log(backend,profile,reducedMotion,'measurement refusal did not publish')
      return
    }
    await state(1)
    // A covered base control can be filtered from the accepted DOM while open.
    // Compare its position once dismissal restores the base surface.
    if(profile==='parent'){
      assert.ok(!await ctl('Done').count() || (await box('Done')).height<23.9)
      console.log(backend,profile,reducedMotion,'inline action clipped by fixed owner')
      return
    }
    await at('Done')
    const wide=await box('Done')
    console.log(backend,profile,reducedMotion,'wide',wide,'owner',await ctl('Done').evaluate(b=>b.closest('#access,#access-overlay')?.id))
    if(process.env.RECEIPT_DIR)await page.screenshot({path:path.join(process.env.RECEIPT_DIR,`${backend}-${profile}-${reducedMotion}-wide.png`)})
    assert.ok(wide.height>=23.9 && wide.y>initial.y+20)
    assert.ok(wide.width>=223)
    const resize=async (width,height=560)=>{
      const serial=await page.locator('#counter').textContent()
      await page.setViewportSize({width,height})
      await page.waitForFunction(old=>document.querySelector('#counter').textContent!==old,serial)
      const receipt=await page.evaluate(()=>({
        viewport:innerWidth, surface:document.getElementById('surface').clientWidth,
        surfaceHeight:document.getElementById('surface').clientHeight,
        serial:document.getElementById('counter').textContent,
        focus:document.activeElement?.ariaLabel, state:states.at(-1),
        controls:[...document.querySelectorAll('#access button,#access-overlay button')].map(b=>({
          label:b.ariaLabel,owner:b.closest('#access,#access-overlay')?.id,
          x:b.getBoundingClientRect().x,y:b.getBoundingClientRect().y,
          w:b.getBoundingClientRect().width,h:b.getBoundingClientRect().height
        }))
      }))
      console.log(backend,profile,reducedMotion,'resize',JSON.stringify(receipt))
      assert.equal(receipt.viewport,width);assert.equal(receipt.surface,width)
      if(profile!=='capped-parent')assert.equal(receipt.surfaceHeight,Math.min(480,height-48))
    }
    await resize(160)
    const narrow=await box('Done')
    if(process.env.RECEIPT_DIR)await page.screenshot({path:path.join(process.env.RECEIPT_DIR,`${backend}-${profile}-${reducedMotion}-narrow.png`)})
    if(profile==='capped-parent'){
      near(narrow.y,wide.y);near(narrow.width,152);near(narrow.height,24)
      await at('Done')
      console.log(backend,profile,reducedMotion,'historical cap clips without remeasure')
      return
    }
    assert.ok(narrow.y>wide.y && narrow.width<=144.1 && narrow.height>=23.9)
    await at('Done')
    await click('Done');await state(3)
    await resize(420)
    assert.deepEqual(await box('Done'),wide)
    // Cap the vertical side through the accepted action. Visible pixels and hit
    // admission agree; the portion outside the surface cannot activate it.
    const capHeight=Math.floor(wide.y+12)
    await resize(420,capHeight+48)
    const clipped=await box('Done')
    near(clipped.y,wide.y)
    assert.ok(clipped.height>0 && clipped.height<wide.height)
    if(process.env.RECEIPT_DIR)await page.screenshot({path:path.join(process.env.RECEIPT_DIR,`${backend}-${profile}-${reducedMotion}-cap.png`)})
    await page.mouse.click(wide.x+5,wide.y+wide.height-1)
    await page.evaluate(()=>new Promise(done=>requestAnimationFrame(()=>requestAnimationFrame(done))))
    assert.equal(await page.evaluate(()=>states.at(-1)),3)
    await click('Done');await state(5)
    await resize(420);assert.deepEqual(await box('Done'),wide)
    const dismiss=async(key,target)=>{
      await page.keyboard.press(key);await ctl('Done').waitFor({state:'detached'});await at(target);await state(4)
    }
    await dismiss('Tab','After')
    await click('Open');await at('Done');await dismiss('Shift+Tab','Before')
    await click('Open');await at('Done');await dismiss('Escape','Open')
    assert.deepEqual(await box('After'),initial)
    await pair()
    const queries=await page.evaluate(()=>queries)
    assert.deepEqual(queries,profile==='candidate'?['query-only-closed','query-only-open']:[])
    console.log(backend,profile,reducedMotion,'action wide/narrow',JSON.stringify([wide,narrow]),'Tab/Shift+Tab/Escape, pointer, cache',queries)
  } finally {await page.close()}
}
async function main(){
  const browser=await chromium.launch({executablePath:process.env.CHROME,headless:true,
    args:['--disable-background-networking','--no-first-run','--enable-gpu','--use-angle=metal']})
  try {
    console.log(browser.version())
    for(const backend of ['Canvas 2D','WebGPU']){
      for(const motion of ['no-preference','reduce'])
        for(const profile of profiles)await replay(browser,backend,profile,motion)
      if(profiles.includes('candidate'))await replay(browser,backend,'candidate','reduce',true)
    }
  }finally{await browser.close()}
}
main().catch(e=>{console.error(e);process.exitCode=1})
