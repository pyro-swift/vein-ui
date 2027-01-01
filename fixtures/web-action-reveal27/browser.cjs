const assert=require('node:assert/strict')
const path=require('node:path')
const {chromium}=require(process.env.PLAYWRIGHT_MODULE||'playwright-core')
const root=path.resolve(process.argv[2])
const action=(page,n=0)=>page.getByRole('button',{name:'Apply '+n,exact:true})
const field=page=>page.getByRole('textbox',{name:'Name',exact:true})
async function focus(page,loc) {
  await loc.waitFor()
  await page.waitForFunction(e=>document.activeElement===e,await loc.elementHandle())
}
async function geometry(page,loc,height,top) {
  // Wait for the accepted DOM proxy, not a fixed animation delay.
  await loc.waitFor()
  await page.waitForFunction(({e,h,y})=>{
    const b=e.getBoundingClientRect(),s=document.querySelector('#surface').getBoundingClientRect()
    return Math.abs(b.height-h)<.05&&Math.abs(b.y-s.y-y)<.05
  },{e:await loc.elementHandle(),h:height,y:top})
  const b=await loc.boundingBox(),surface=await page.locator('#surface').boundingBox()
  assert.ok(b.y>=surface.y-.05&&b.y+b.height<=surface.y+surface.height+.05)
  return {b,surface}
}
async function paint(page,box,green) {
  // Sample the actual final browser screenshot, not a synthetic canvas layer.
  const b64=(await page.screenshot()).toString('base64')
  const pixel=await page.evaluate(async({b64,x,y})=>{
    const bitmap=await createImageBitmap(await (await fetch('data:image/png;base64,'+b64)).blob())
    const c=document.createElement('canvas');c.width=1;c.height=1
    const ctx=c.getContext('2d')
    ctx.drawImage(bitmap,x,y,1,1,0,0,1,1)
    const pix=Array.from(ctx.getImageData(0,0,1,1).data)
    bitmap.close()
    return pix
  },{b64,x:Math.floor(box.x+box.width*.8),y:Math.floor(box.y+box.height/2)})
  assert.equal(pixel[0]<35&&pixel[1]>220&&pixel[2]<35,green,JSON.stringify(pixel))
}
async function setup(browser,backend,profile,mode) {
  const page=await browser.newPage({viewport:{width:358,height:420},deviceScaleFactor:1,reducedMotion:'reduce'})
  page.setDefaultTimeout(4000)
  const site=path.join(root,profile),errors=[],requests=[]
  page.on('pageerror',e=>errors.push(e.message))
  await page.route('**/*',route=>{
    const {origin,pathname}=new URL(route.request().url())
    if(origin!=='http://127.0.0.1')return route.abort()
    if(pathname==='/')return route.fulfill({path:path.join(site,'index.html')})
    if(!/^\/[\w-]+\.(js|wasm|wgsl|ttf)$/.test(pathname))return route.abort()
    if(pathname.endsWith('.ttf'))requests.push(pathname)
    return route.fulfill({path:path.join(site,pathname)})
  })
  await page.addInitScript(backend=>{
    if(backend==='Canvas 2D'&&navigator.gpu)navigator.gpu.requestAdapter=async()=>null
  },backend)
  await page.goto('http://127.0.0.1/?'+(profile==='font'?'font=1&':'')+mode+'=1',{waitUntil:'domcontentloaded'})
  await page.evaluate(async()=>{await ready})
  await page.waitForFunction(b=>document.querySelector('#status').textContent==='Blood / Wasm / '+b,backend)
  assert.deepEqual(requests,profile==='font'?['/Figtree.ttf']:[])
  return {page,errors}
}
async function click(page,loc) {
  const b=await loc.boundingBox()
  assert.ok(b)
  await page.mouse.click(b.x+b.width/2,b.y+b.height/2)
}
async function partial(browser,backend,profile) {
  const {page,errors}=await setup(browser,backend,profile,'partial')
  try {
    const before=await geometry(page,action(page),12,288)
    await click(page,field(page));await focus(page,field(page))
    await page.keyboard.press('Tab');await focus(page,action(page))
    const after=await geometry(page,action(page),32,268)
    await paint(page,after.b,true)
    await page.keyboard.press('Enter');await focus(page,action(page,1))
    await geometry(page,action(page,1),32,268)
    await page.mouse.move(after.surface.x+75,after.surface.y+150)
    await page.mouse.wheel(0,-100)
    await geometry(page,action(page,1),12,288)
    await focus(page,action(page,1))
    await paint(page,after.b,false)
    // A real pointer on the intentionally clipped proxy must not scroll,
    // and a later Enter on that same owner must not retrigger reveal.
    await click(page,action(page,1));await focus(page,action(page,2))
    await geometry(page,action(page,2),12,288)
    await page.keyboard.press('Enter')
    await focus(page,action(page,3))
    await geometry(page,action(page,3),12,288)
    await page.keyboard.press('Shift+Tab');await focus(page,field(page))
    await page.keyboard.press('Tab');await focus(page,action(page,3))
    await geometry(page,action(page,3),32,268)
    assert.deepEqual(errors,[])
    console.log('PASS PARTIAL',backend,profile,JSON.stringify({before:before.b,after:after.b}))
  } finally {await page.close()}
}
async function unchanged(browser,backend,profile,mode) {
  const {page,errors}=await setup(browser,backend,profile,mode)
  try {
    if(mode==='visible')await geometry(page,action(page),32,232)
    else assert.equal(await action(page).count(),0)
    await click(page,field(page));await focus(page,field(page))
    await page.keyboard.press('Tab')
    if(mode==='visible') {
      await focus(page,action(page))
      await geometry(page,action(page),32,232)
    } else {
      await focus(page,page.locator('#after'))
      assert.equal(await action(page).count(),0)
    }
    assert.deepEqual(errors,[])
    console.log('PASS '+mode.toUpperCase(),backend,profile)
  } finally {await page.close()}
}
async function main(){
 const browser=await chromium.launch({executablePath:process.env.CHROME,headless:true,
   args:['--disable-background-networking','--no-first-run','--enable-gpu','--use-angle=metal']})
 try {
   console.log(browser.version())
   for(const backend of ['Canvas 2D','WebGPU'])for(const profile of ['ordinary','font']){
     await partial(browser,backend,profile)
     await unchanged(browser,backend,profile,'visible')
     await unchanged(browser,backend,profile,'hidden')
   }
 } finally {await browser.close()}
}
main().catch(e=>{console.error(e);process.exitCode=1})
