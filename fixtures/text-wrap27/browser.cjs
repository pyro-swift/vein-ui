// Replay the same scene in unmodified measured hosts. Serve only staged files.
const assert = require('node:assert/strict')
const path = require('node:path')
const {chromium} = require(process.env.PLAYWRIGHT_MODULE || 'playwright-core')
const site = path.resolve(process.argv[2], 'fonts')

async function sample(browser, backend, width) {
  const page = await browser.newPage({viewport: {width, height: 480}, deviceScaleFactor: 1})
  try {
    await page.route('**/*', route => {
      const {origin, pathname} = new URL(route.request().url())
      if (origin !== 'http://127.0.0.1') return route.abort()
      if (pathname === '/') return route.fulfill({path: path.join(site, 'index.html')})
      if (!/^\/[\w-]+\.(js|ttf|wasm|wgsl)$/.test(pathname)) return route.abort()
      return route.fulfill({path: path.join(site, pathname)})
    })
    await page.addInitScript(backend => {
      if (backend === 'Canvas 2D' && navigator.gpu) navigator.gpu.requestAdapter = async () => null
      window.fonts = new Set()
      const proto = CanvasRenderingContext2D.prototype
      const draw = proto.fillText
      proto.fillText = function (text, ...args) {
        if (text === 'Overview') fonts.add(this.font)
        return draw.call(this, text, ...args)
      }
    }, backend)
    await page.goto('http://127.0.0.1/')
    const result = await page.evaluate(async () => {
      await window.ready
      const {registeredTextExtent} = await import('./render.js')
      const ctx = document.createElement('canvas').getContext('2d')
      const refs = [...fonts].map(font => {
        ctx.font = font
        return {font, widths: ['Overview', 'Settings'].map(label =>
          font.includes('BloodFace') ? registeredTextExtent(ctx, label).width : ctx.measureText(label).width)}
      })
      const controls = [...document.querySelectorAll('#access button')].map(b => ({
        label: b.ariaLabel, w: parseFloat(b.style.width), y: new DOMMatrix(b.style.transform).m42
      }))
      return {status: document.querySelector('#status').textContent, controls, refs}
    })
    const {status, controls, refs} = result
    assert.equal(status, 'Blood / Wasm / ' + backend)
    assert.equal(controls.length, 16)
    assert.equal(refs.length, 4)
    for (const [i, face] of [0, 1, 16, 17].entries()) {
      const ref = refs.find(r => r.font.includes('BloodFace') === (face >= 16) &&
        r.font.startsWith('500 ') === (face % 2 === 1))
      assert.ok(ref && ref.font.includes('13px'), JSON.stringify(refs))
      for (const [j, kind] of ['draw', 'hug'].entries()) {
        const [a, b] = controls.slice(4 * i + 2 * j)
        assert.deepEqual([a.label, b.label], ['Overview', 'Settings'])
        console.log(backend, width, face, kind, a.w, b.w, a.y, b.y, ref.font)
        // Characterize the historical fallback, not a target for later hosts.
        const expected = j ? ref.widths : [62.4, 62.4]
        assert.ok(Math.abs(a.w - 42 - expected[0]) < 0.02 && Math.abs(b.w - 42 - expected[1]) < 0.02)
        assert.equal(a.y === b.y, a.w + b.w + 20 <= width)
      }
    }
  } finally { await page.close() }
}

async function main() {
  const browser = await chromium.launch({executablePath: process.env.CHROME, headless: true,
    args: ['--disable-background-networking', '--no-first-run', '--enable-gpu', '--use-angle=metal']})
  try {
    console.log(browser.version())
    for (const backend of ['Canvas 2D', 'WebGPU'])
      for (const width of [206, 216, 230]) await sample(browser, backend, width)
  } finally { await browser.close() }
}
main().catch(error => { console.error(error); process.exitCode = 1 })
