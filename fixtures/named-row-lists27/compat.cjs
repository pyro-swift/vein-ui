const assert=require('node:assert/strict'),path=require('node:path'),fs=require('node:fs'),crypto=require('node:crypto')
const {chromium}=require(process.env.PLAYWRIGHT_MODULE||'playwright-core')
const proof=path.resolve(process.argv[2]),legacy=process.argv[3]&&path.resolve(process.argv[3])
function verify(root,lane){
  const manifest=fs.readFileSync(path.join(root,lane+'.sha256'),'utf8')
  const site=path.join(root,lane)
  for(const name of fs.readdirSync(site)){
    const hash=crypto.createHash('sha256').update(fs.readFileSync(path.join(site,name))).digest('hex')
    assert.ok(manifest.split('\n').includes(hash+'  '+name),lane+'/'+name)
  }
}
async function replay(browser,lane,oldHost){
  const root=oldHost?proof:legacy,site=path.join(root,lane)
  const host=oldHost?path.join(proof,'previous-host',lane+'.js'):path.join(proof,lane,'host.js')
  verify(root,lane)
  const page=await browser.newPage({viewport:{width:358,height:380},reducedMotion:'reduce'})
  await page.addInitScript(()=>Object.defineProperty(navigator,'gpu',{value:undefined}))
  await page.route('**/*',route=>{
    const {origin,pathname}=new URL(route.request().url())
    if(origin!=='http://127.0.0.1')return route.abort()
    if(pathname==='/')return route.fulfill({path:path.join(site,'index.html')})
    if(pathname==='/host.js')return route.fulfill({path:host})
    if(!/^\/[\w-]+\.(js|wasm|wgsl|ttf)$/.test(pathname))return route.abort()
    return route.fulfill({path:path.join(site,pathname)})
  })
  try{
    await page.goto('http://127.0.0.1/'+(lane==='font'?'?font=1':''))
    if(oldHost){
      await page.locator('#error').filter({hasText:'Invalid passive group relation'}).waitFor({state:'visible',timeout:5000})
      assert.equal(await page.locator('#surface [aria-label]').count(),0)
      await page.mouse.click(100,50);await page.keyboard.press('Enter')
      assert.equal(await page.locator('#surface [aria-label]').count(),0)
      assert.equal(await page.evaluate(()=>window.accepted),undefined)
      assert(!/^[1-9]/.test(await page.locator('#counter').textContent()))
      console.log('PASS previous host refuses ordinary list owner records before publication',lane)
    }else{
      const stop=await page.evaluate(async()=>{window.stopHost=await ready;return stopHost.ready})
      assert.equal(stop,'accepted')
      await page.waitForFunction(()=>window.accepted===0)
      assert.equal(await page.getByRole('list').count(),0)
      assert.equal(await page.getByRole('listitem').count(),0)
      assert.equal(await page.getByRole('button',{name:'Inspect 2',exact:true}).isDisabled(),true)
      await page.getByRole('button',{name:'Inspect 1',exact:true}).focus()
      await page.keyboard.press('Tab')
      const target=page.getByRole('button',{name:'Inspect 14',exact:true})
      assert.equal(await target.evaluate(e=>e===document.activeElement),true)
      await page.keyboard.press('Enter')
      await page.waitForFunction(()=>window.accepted===900)
      await page.evaluate(()=>stopHost())
      console.log('PASS current host accepts previous Wasm without fabricating lists',lane)
    }
  }finally{await page.close()}
}
;(async()=>{
  const browser=await chromium.launch({executablePath:process.env.CHROME,headless:true,args:['--enable-gpu',...(process.platform==='darwin'?['--use-angle=metal']:[])]})
  try{for(const lane of ['ordinary','font']){
    await replay(browser,lane,true)
    if(legacy)await replay(browser,lane,false)
  }}finally{await browser.close()}
  if(!legacy)console.log('SKIP previous Wasm compatibility: provide LEGACY_NAMED_ROW_LISTS_PROOF')
})().catch(e=>{console.error(e);process.exitCode=1})
