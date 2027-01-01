// Run against the untouched host directories from web-blood27.sh.
const assert = require('node:assert/strict')
const fs = require('node:fs')
const http = require('node:http')
const path = require('node:path')
const { chromium } = require(process.env.PLAYWRIGHT_MODULE || 'playwright-core')
const root = path.resolve(process.argv[2])
const mime = {js:'text/javascript', wasm:'application/wasm', ttf:'font/ttf'}
const server = http.createServer((req, res) => {
  const [ , profile, file ] = new URL(req.url, 'http://localhost').pathname.split('/')
  if (!['triangles','patched','fonts'].includes(profile)) return res.writeHead(404).end()
  if (!file) return res.writeHead(200, {'Content-Type':'text/html'}).end('<!doctype html><body>')
  if (!/^[a-zA-Z0-9_.-]+\.(js|wasm|ttf|wgsl)$/.test(file)) return res.writeHead(404).end()
  fs.readFile(path.join(root,profile,file), (err, data) => {
    if (err) return res.writeHead(404).end()
    res.writeHead(200, {'Content-Type':mime[file.split('.').pop()] || 'text/plain'}).end(data)
  })
})

async function run(browser, profile, mode) {
  const page = await browser.newPage()
  page.setDefaultTimeout(6000)
  try {
    await page.goto('http://127.0.0.1:' + server.address().port + '/' + profile + '/')
    const result = await page.evaluate(async ({mode, profile}) => {
      if (navigator.gpu) navigator.gpu.requestAdapter = async () => null
      const proto = CanvasRenderingContext2D.prototype
      const fill = proto.fillText
      window.seen = []
      window.refused = []
      window.allowPaint = false
      window.published = []
      new MutationObserver(() => {
        const button = document.querySelector('#access button')
        if (button) published.push(button.getAttribute('aria-label') || button.textContent)
      }).observe(document.body, {subtree:true,attributes:true,childList:true,characterData:true})
      proto.fillText = function(text, ...rest) {
        if (mode === 'first' || (mode === 'later' && !window.allowPaint && text === (profile === 'fonts' ? '88.88%' : 'Count 1'))) {
          refused.push(text)
          throw Error('controlled paint refusal')
        }
        seen.push([text, this.font])
        return fill.call(this, text, ...rest)
      }
      const mount = () => {
        document.body.innerHTML = '<div id="surface" style="position:relative;width:360px;height:420px"><canvas id="back"></canvas><canvas id="labels"></canvas><div id="access"></div></div><div id="counter"></div><div id="status"></div><div id="error" hidden></div>'
        if (mode === 'zero') document.querySelector('#surface').style.width = '0px'
      }
      if (mode === 'auto') mount()
      const {start} = await import('./host.js')
      if (mode === 'auto') return 'auto'
      mount()
      const inter = mode === 'missing' ? 'missing.ttf' : 'InterVariable.ttf'
      const opts = profile === 'fonts' ? {fonts:[
        {face:16,url:inter,weight:400,range:[100,900]},
        {face:17,url:inter,weight:500,range:[100,900]},
        {face:18,url:'IBMPlexMono-Regular.ttf',weight:400},
        {face:19,url:'IBMPlexMono-Regular.ttf',weight:400}
      ]} : {}
      // Deliberately unsupported options. A future API must invalidate this baseline.
      window.initialReads = 0
      window.notifications = 0
      if (mode === 'explicit') {
        Object.defineProperty(opts, 'initialState', {
          enumerable: true, get() { initialReads++; return {count:7, wide:true} }
        })
        opts.onState = () => notifications++
      }
      window.restart = () => start(opts)
      try {
        window.stopHost = await restart()
        return 'resolved'
      } catch (e) { return String(e) }
    }, {mode, profile})
    const snapshot = () => page.evaluate(() => ({
      labels: [...document.querySelectorAll('#access button')].map(b => b.getAttribute('aria-label') || b.textContent),
      overlays: document.querySelectorAll('#overlay, #overlay-labels, #access-overlay').length,
      faces: document.fonts.size,
      error: document.querySelector('#error').textContent,
      counter: document.querySelector('#counter').textContent,
      draws: seen.length, refused: refused.length
    }))
    const clean = async () => {
      const s = await snapshot()
      assert.equal(s.overlays,0)
      assert.equal(s.faces,0)
      assert.deepEqual(s.labels,[])
    }
    if (mode === 'missing') {
      assert.match(result,/font load failed: 404/i)
      await clean()
      assert.equal((await snapshot()).draws,0)
      console.log(profile,mode,result)
      return
    }
    assert.equal(result,mode === 'auto' ? 'auto' : 'resolved')
    if (mode === 'first') {
      const s = await snapshot()
      assert.match(s.error,/controlled paint refusal/)
      assert.equal(s.counter,'')
      assert.ok(s.refused > 0)
      await clean()
      console.log(profile,mode,'resolved with no paint, teardown observed')
      return
    }
    if (mode === 'zero') {
      const s = await snapshot()
      assert.equal(s.counter,'')
      assert.equal(s.draws,0)
      await page.locator('#surface').evaluate(el => { el.style.width = '360px' })
    }
    await page.waitForFunction(() => document.querySelector('#counter').textContent.length > 0)
    if (mode === 'explicit') {
      assert.equal(await page.evaluate(() => initialReads),0)
      const initial = profile === 'fonts' ? '11.11%' : 'Count 0'
      assert.ok(await page.evaluate(initial => seen.some(([text]) => text === initial), initial))
    }
    if (profile === 'fonts') {
      assert.ok(await page.evaluate(() => seen.some(([text,font]) => text === 'MmmmW' && font.includes('BloodFace'))))
      const button = page.getByRole('button',{name:'jÅ',exact:true})
      const box = await button.boundingBox()
      await page.mouse.click(box.x + box.width/2, box.y + box.height/2)
      if (mode === 'later') {
        assert.match((await snapshot()).error,/controlled paint refusal/)
        assert.ok(await page.evaluate(() => !seen.some(([text]) => text === '88.88%')))
      } else {
        await page.waitForFunction(() => seen.some(([text]) => text === '88.88%'))
      }
    } else {
      const button = page.getByRole('button',{name:'Count 0',exact:true})
      await button.waitFor()
      const box = await button.boundingBox()
      await page.mouse.click(box.x + box.width/2, box.y + box.height/2)
      if (mode === 'later') {
        const s = await snapshot()
        assert.match(s.error,/controlled paint refusal/)
        assert.ok(s.refused > 0)
        assert.deepEqual(s.labels,['Count 0'])
        assert.ok(await page.evaluate(() => !published.includes('Count 1')))
      } else {
        await page.getByRole('button',{name:'Count 1',exact:true}).waitFor()
        assert.deepEqual((await snapshot()).labels,['Count 1'])
      }
    }
    if (mode === 'later') {
      const before = (await snapshot()).counter
      await page.evaluate(() => {
        window.allowPaint = true
        document.querySelector('#surface').style.width = '380px'
      })
      await page.waitForFunction(before => document.querySelector('#counter').textContent !== before, before)
      const recovered = profile === 'fonts'
        ? await page.evaluate(() => seen.some(([text]) => text === '88.88%'))
        : (await snapshot()).labels.includes('Count 1')
      assert.equal(recovered, true, 'changed model no longer reappears, review baseline')
      console.log(profile, 'changed model first observed on successful recovery frame')
    }
    if (mode === 'explicit') assert.equal(await page.evaluate(() => notifications),0)
    if (mode !== 'auto') {
      await page.evaluate(() => { stopHost(); stopHost() })
      await clean()
      await page.evaluate(async () => {
        seen.length = 0
        window.stopHost = await restart()
      })
      const s = await snapshot()
      assert.equal(s.overlays,3)
      if (profile !== 'fonts') assert.deepEqual(s.labels,['Count 0'])
      else assert.ok(await page.evaluate(() => seen.some(([text]) => text === '11.11%')))
      await page.evaluate(() => stopHost())
      await clean()
    }
    console.log(profile,mode,'observations matched')
  } finally { await page.close() }
}

async function main() {
  await new Promise(resolve => server.listen(0,'127.0.0.1',resolve))
  for (const profile of ['triangles','patched','fonts']) {
    const manifest = fs.readFileSync(path.join(root,profile+'.sha256'),'utf8')
    for (const file of ['host.js','render.js','abi.js','editor.js','window.js','trap.js','surface.wasm','ui.wgsl']) {
      const digest = require('node:crypto').createHash('sha256').update(fs.readFileSync(path.join(root,profile,file))).digest('hex')
      assert.ok(manifest.split('\n').includes(digest+'  '+file), profile+'/'+file)
    }
  }
  const browser = await chromium.launch({executablePath:process.env.CHROME, headless:true})
  try {
    console.log(browser.version())
    for (const profile of ['triangles','patched','fonts']) {
      const modes = profile === 'fonts' ? ['missing','explicit','zero','first','later'] : ['auto','explicit','zero','first','later']
      for (const mode of modes) await run(browser, profile, mode)
    }
  } finally { await browser.close() }
}
main().catch(e => { console.error(e); process.exitCode = 1 }).finally(() => server.close())
