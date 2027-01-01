const assert = require('node:assert/strict')
const path = require('node:path')
const {chromium} = require(process.env.PLAYWRIGHT_MODULE || 'playwright-core')
const root = path.resolve(process.argv[2])

async function test(browser, backend, profile, fail = false) {
  const page = await browser.newPage({viewport:{width:216,height:480}, deviceScaleFactor:1})
  const candidate = profile === 'candidate'
  const site = path.join(root, profile)
  let releaseFont, fontPending
  const fontGate = new Promise(resolve => { releaseFont = resolve })
  const fontRequest = new Promise(resolve => { fontPending = resolve })
  try {
    await page.route('**/*', async route => {
      const {origin, pathname} = new URL(route.request().url())
      if (origin !== 'http://127.0.0.1') return route.abort()
      if (pathname === '/') return route.fulfill({path:path.join(site,'index.html')})
      if (!/^\/[\w-]+\.(js|ttf|wasm|wgsl)$/.test(pathname)) return route.abort()
      if (pathname === '/Figtree.ttf') { fontPending(); await fontGate }
      return route.fulfill({path:path.join(site,pathname)})
    })
    await page.addInitScript(backend => {
      if (backend === 'Canvas 2D' && navigator.gpu) navigator.gpu.requestAdapter = async () => null
      const proto = CanvasRenderingContext2D.prototype, measure = proto.measureText, paint = proto.fillText
      window.paints = []
      window.queries = []
      window.failQuery = false
      proto.measureText = function(text) {
        if (text.startsWith('query-only-')) {
          queries.push([text, this.font])
          if (failQuery) throw new Error('controlled measurement refusal')
        }
        return measure.call(this,text)
      }
      proto.fillText = function(text,...args) {
        paints.push([text,this.font])
        return paint.call(this,text,...args)
      }
    }, backend)
    await page.goto('http://127.0.0.1/',{waitUntil:'domcontentloaded'})
    await fontRequest
    assert.deepEqual(await page.evaluate(() => [states.length,paints.length,queries.length]),[0,0,0])
    releaseFont()
    await page.evaluate(async () => { await ready })
    const read = async () => page.evaluate(async () => {
      const {registeredTextExtent} = await import('./render.js')
      const ctx = document.createElement('canvas').getContext('2d')
      const fonts = [...new Set(paints.filter(p=>p[0]==='Overview').map(p=>p[1]))]
      const refs = fonts.map(font => {
        ctx.font=font
        const widths = ['Overview','Settings','MMMMMMMM'].map(t =>
          font.includes('BloodFace') ? registeredTextExtent(ctx,t).width : ctx.measureText(t).width)
        return {font,widths}
      })
      return {status:document.querySelector('#status').textContent, states:[...states], queries:[...queries],
        refs, controls:[...document.querySelectorAll('#access button')].map(b=>({
          label:b.ariaLabel,w:parseFloat(b.style.width),y:new DOMMatrix(b.style.transform).m42
        }))}
    })
    async function check(width, changed) {
      const data = await read()
      const {status, refs, controls} = data
      assert.equal(status,'Blood / Wasm / '+backend)
      assert.equal(controls.length,17)
      for (const [i,face] of [0,1,16,17].entries()) {
        const slot = changed && face >=16 ? 33-face : face
        const ref=refs.find(r => r.font.includes('BloodFace')===(slot>=16) &&
          r.font.startsWith('500 ')===(slot%2===1))
        assert.ok(ref && ref.font.includes('13px'))
        for (const [j,kind] of ['draw','hug'].entries()) {
          const [a,b]=controls.slice(i*4+j*2,i*4+j*2+2)
          assert.deepEqual([a.label,b.label],['Overview',changed?'MMMMMMMM':'Settings'])
          const expected= candidate || j ? [ref.widths[0],ref.widths[changed?2:1]] : [62.4,62.4]
          assert.ok(Math.abs(a.w-42-expected[0])<.02 && Math.abs(b.w-42-expected[1])<.02,
            JSON.stringify({backend,profile,width,changed,face,kind,a,b,expected}))
          assert.equal(a.y===b.y,a.w+b.w+20<=width)
          console.log(profile,backend,width,changed,face,kind,a.w,b.w,a.y,b.y)
        }
      }
      return data
    }
    assert.deepEqual((await check(216,false)).states,[0])
    for (const width of [206,230,216]) {
      const serial=await page.locator('#counter').textContent()
      await page.setViewportSize({width,height:480})
      await page.waitForFunction(old=>document.querySelector('#counter').textContent!==old,serial)
      await check(width,false)
    }
    const hit = () => page.locator('#access button[aria-label=Overview]').first().click({force:true})
    if (fail) {
      await page.evaluate(()=>{window.failQuery=true})
      await hit()
      await page.waitForFunction(()=>!document.querySelector('#access button'))
      assert.deepEqual(await page.evaluate(()=>states),[0])
      assert.ok(!(await page.evaluate(()=>paints)).some(p=>p[0]==='MMMMMMMM'))
      console.log(profile,backend,'refused query did not publish')
      return
    }
    await hit()
    await page.waitForFunction(()=>states.at(-1)===1)
    assert.deepEqual((await check(216,true)).states,[0,1])
    await hit()
    await page.waitForFunction(()=>states.at(-1)===0)
    const final=await check(216,false)
    assert.deepEqual(final.states,[0,1,0])
    assert.deepEqual(final.queries.map(q=>q[0]),candidate ? ['query-only-A','query-only-B'] : [])
    console.log(profile,backend,'draw-only requests',JSON.stringify(final.queries))
  } finally { releaseFont(); await page.close() }
}
async function main() {
  const browser=await chromium.launch({executablePath:process.env.CHROME,headless:true,
    args:['--disable-background-networking','--no-first-run','--enable-gpu','--use-angle=metal']})
  try {
    console.log(browser.version())
    for(const backend of ['Canvas 2D','WebGPU']) {
      for(const profile of ['control','candidate']) await test(browser,backend,profile)
      await test(browser,backend,'candidate',true)
    }
  } finally {await browser.close()}
}
main().catch(err=>{console.error(err);process.exitCode=1})
