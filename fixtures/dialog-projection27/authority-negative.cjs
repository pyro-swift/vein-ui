// Independent negative: a modal AX/keyboard surface must not admit a base click.
const assert=require('node:assert/strict')
const path=require('node:path')
const {chromium}=require(process.env.PLAYWRIGHT_MODULE||'playwright-core')
const site=path.resolve(process.argv[2])
const mode=Number(process.argv[3]||'1')
async function main(){
  const browser=await chromium.launch({executablePath:process.env.CHROME,headless:true,
    args:['--disable-background-networking','--no-first-run','--enable-gpu','--use-angle=metal']})
  try {
    const page=await browser.newPage({viewport:{width:600,height:540},deviceScaleFactor:1,reducedMotion:'reduce'})
    page.setDefaultTimeout(4000)
    await page.addInitScript(()=>{if(navigator.gpu)navigator.gpu.requestAdapter=async()=>null})
    await page.route('**/*',route=>{
      const {origin,pathname}=new URL(route.request().url())
      if(origin!=='http://127.0.0.1')return route.abort()
      if(pathname==='/')return route.fulfill({path:path.join(site,'index.html')})
      if(!/^\/[\w-]+\.(js|wasm|wgsl)$/.test(pathname))return route.abort()
      return route.fulfill({path:path.join(site,pathname)})
    })
    await page.goto('http://127.0.0.1/?mode='+mode,{waitUntil:'domcontentloaded'})
    await page.evaluate(async()=>{await ready})
    await page.waitForFunction(()=>document.querySelector('#status').textContent==='Blood / Wasm / Canvas 2D')
    const b=await page.locator('#surface [aria-label="Configure"]').boundingBox()
    assert.ok(b&&b.width>0&&b.height>0)
    const point={x:b.x+b.width/2,y:b.y+b.height/2}
    await page.mouse.click(point.x,point.y)
    await page.waitForFunction(()=>document.activeElement?.ariaLabel==='Done')
    const open=await page.evaluate(()=>({inert:document.querySelector('#access').inert,
      modal:!!document.querySelector('#surface [aria-modal="true"]'),active:document.activeElement?.ariaLabel}))
    console.log('OPEN',JSON.stringify({mode,point,...open}))
    // This is a physical canvas-coordinate click, not a DOM click on the
    // inert button or an artificial access action.
    await page.mouse.click(point.x,point.y)
    await page.evaluate(()=>new Promise(done=>requestAnimationFrame(()=>requestAnimationFrame(done))))
    const after=await page.evaluate(()=>({inert:document.querySelector('#access').inert,
      modal:!!document.querySelector('#surface [aria-modal="true"]'),
      done:!!document.querySelector('#surface [aria-label="Done"]'),active:document.activeElement?.ariaLabel}))
    console.log('AFTER BASE POINTER',JSON.stringify(after))
    assert.ok(after.done,'explicit modal admitted the base trigger pointer action')
  }finally{await browser.close()}
}
main().catch(e=>{console.error(e);process.exitCode=1})
