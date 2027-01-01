const assert = require('node:assert/strict')
const fs = require('node:fs')
const path = require('node:path')
const http = require('node:http')
const { chromium } = require(process.env.PLAYWRIGHT_MODULE || 'playwright-core')
const root = path.resolve(process.argv[2])
const laterOnly = process.argv.includes('--later-only')
const ordinaryUnsupported = process.argv.includes('--ordinary-unsupported')
const profiles = ordinaryUnsupported ? ['ordinary'] : laterOnly ? ['ordinary', 'fonts'] : ['ordinary', 'fonts', 'ordinary-control', 'fonts-control']
const types = {js:'text/javascript', wasm:'application/wasm', ttf:'font/ttf', wgsl:'text/plain'}
let held = null
const server = http.createServer((req,res) => {
  const [,profile,file] = new URL(req.url,'http://localhost').pathname.split('/')
  if (!profiles.includes(profile)) return res.writeHead(404).end()
  if (!file) return res.writeHead(200,{'Content-Type':'text/html'}).end('<!doctype html><body>')
  if (!/^[a-zA-Z0-9_.-]+\.(js|wasm|ttf|wgsl)$/.test(file)) return res.writeHead(404).end()
  if (held && held.profile === profile && held.file === file) {
    held.response = res
    held.reached()
    return
  }
  fs.readFile(path.join(root,profile,file),(err,data)=>{
    if (err) return res.writeHead(404).end()
    res.writeHead(200,{'Content-Type':types[file.split('.').pop()]})
    res.end(data)
  })
})

async function check(browser, profile, port, mode, gpu = false) {
  const page = await browser.newPage()
  page.setDefaultTimeout(5000)
  const errors = []
  page.on('pageerror', err => errors.push(err.message))
  try {
    const abortNetwork = mode === 'abort-fetch' || mode === 'abort-font-fetch'
    let hit
    if (abortNetwork) {
      hit = new Promise(reached => {
        held = {profile,file:mode === 'abort-font-fetch' ? 'InterVariable.ttf' : 'surface.wasm',reached}
      })
    }
    await page.coverage.startJSCoverage({useBlockCoverage:true})
    await page.goto(`http://127.0.0.1:${port}/${profile}/`)
    const running = page.evaluate(async ({mode, profile, gpu, systemFace}) => {
      if (!gpu && navigator.gpu) navigator.gpu.requestAdapter = async () => null
      const proto = CanvasRenderingContext2D.prototype
      const fill = proto.fillText
      window.events = []
      window.backend = ''
      window.published = []
      new MutationObserver(() => {
        const label = document.querySelector('#access button')?.getAttribute('aria-label')
        if (label) published.push(label)
      }).observe(document.body, {subtree:true,attributes:true,childList:true})
      window.draws = []
      window.allow = false
      window.refused = 0
      proto.fillText = function(text, ...args) {
        window.backend = document.querySelector('#status').textContent
        if (mode === 'first' || (mode === 'later' && text === 'Count 8' && !allow)) {
          refused++
          throw Error('controlled rejection')
        }
        draws.push([text, this.font])
        return fill.call(this, text, ...args)
      }
      const mount = () => {
        document.body.innerHTML = '<div id="surface" style="position:relative;width:360px;height:420px"><canvas id="back"></canvas><canvas id="labels"></canvas><div id="access"></div></div><div id="counter"></div><div id="status"></div><div id="error" hidden></div>'
        if (mode === 'zero' || mode === 'cancel') document.querySelector('#surface').style.width = '0px'
      }
      if (mode === 'auto' || mode === 'auto-font-missing') mount()
      const {start} = await import('./host.js')
      if (mode === 'auto' || mode === 'auto-font-missing') return 'auto'
      mount()
      const opts = {
        initialState: mode === 'invalid' ? 1001 : 7,
        onState(value) {
          events.push([value, document.querySelector('#access button')?.getAttribute('aria-label')])
          if (mode === 'observer') throw Error('controlled observer failure')
        }
      }
      if (profile.startsWith('fonts')) opts.fonts = [
        {face:16, url:mode === 'missing' ? 'missing.ttf' : 'InterVariable.ttf', weight:400, range:[100,900]},
        {face:17, url:'IBMPlexMono-Regular.ttf', weight:400}
      ]
      const controller = new AbortController()
      opts.signal = controller.signal
      window.abortStartup = () => controller.abort()
      window.restart = async value => { window.stopHost = await start({...opts,initialState:systemFace?value+1024:value}) }
      try {
        if (mode.includes('early')) {
          const fetch0 = window.fetch
          let reached, release
          const hit = new Promise(r => { reached = r })
          const gate = new Promise(r => { release = r })
          const suffix = mode === 'early-font' ? 'InterVariable.ttf' : 'surface.wasm'
          window.fetch = async (...args) => {
            const response = fetch0(...args)
            if (String(args[0]).endsWith(suffix)) { reached(); await gate }
            return response
          }
          const startPromise = restart(opts.initialState)
          await Promise.race([hit,new Promise((_,reject)=>setTimeout(()=>reject(Error('Startup request never reached')),5000))])
          if (mode === 'early-signal') controller.abort()
          else window.dispatchEvent(new PageTransitionEvent('pagehide',{persisted:mode === 'early-persisted'}))
          release()
          await startPromise
          window.fetch = fetch0
        } else await restart(opts.initialState)
        if (profile.endsWith('-control')) return 'legacy'
        window.phase = 'pending'
        stopHost.ready.then(value => { window.phase = value })
        return 'resolved'
      } catch (err) { return String(err) }
    }, {mode, profile, gpu,systemFace:laterOnly&&profile==='ordinary'})
    const bound = (promise,description) => {
      let timeout
      return Promise.race([promise,new Promise((_,reject) => {
        timeout=setTimeout(()=>reject(Error(description)),5000)
      })]).finally(()=>clearTimeout(timeout))
    }
    if (abortNetwork) {
      await bound(hit,'Network request did not reach hold server')
      if (mode === 'abort-font-fetch') await page.evaluate(()=>abortStartup())
      else await page.evaluate(()=>window.dispatchEvent(new PageTransitionEvent('pagehide',{persisted:false})))
    }
    // Read cancellation before releasing the held HTTP response.
    const result = await bound(running,'Startup did not settle')
    if (abortNetwork && !held.response.destroyed) {
      await bound(new Promise(resolve=>held.response.once('close',resolve)),'Cancelled request is still live')
    }
    const snapshot = () => page.evaluate(() => ({
      draws, events, refused, phase:window.phase, faces:document.fonts.size,
      overlays:document.querySelectorAll('#overlay,#overlay-labels,#access-overlay').length,
      controls:document.querySelectorAll('#access button').length
    }))
    const clean = async () => {
      const s = await snapshot()
      assert.deepEqual([s.faces,s.overlays,s.controls],[0,0,0])
    }
    const click = async count => {
      const button = page.getByRole('button',{name:'Count '+count,exact:true})
      await button.waitFor()
      const b = await button.boundingBox()
      await page.mouse.click(b.x+b.width/2,b.y+b.height/2)
    }
    if (profile.endsWith('-control')) {
      assert.equal(result,'legacy')
      await page.getByRole('button',{name:'Count 0',exact:true}).waitFor()
      assert.deepEqual((await snapshot()).events,[])
      assert.equal(await page.evaluate(()=>stopHost.ready),undefined)
      await page.evaluate(()=>stopHost())
      await clean()
    } else if (['early','early-signal','early-font','abort-fetch','abort-font-fetch'].includes(mode)) {
      assert.match(result,/AbortError: Surface startup cancelled/)
      await clean()
      assert.deepEqual((await snapshot()).draws,[])
      assert.deepEqual((await snapshot()).events,[])
      assert.deepEqual(await page.evaluate(()=>published),[])
    } else if (mode === 'auto-font-missing') {
      await page.waitForFunction(()=>document.querySelector('#status').textContent==='Preview unavailable')
      assert.equal(await page.locator('#error').textContent(),'Unsupported web font')
      await clean()
    } else if (mode === 'auto') {
      await click(0)
      await page.getByRole('button',{name:'Count 1',exact:true}).waitFor()
    } else if (mode === 'invalid' || mode === 'missing') {
      assert.match(result,mode === 'invalid' ? /initialization rejected/ : /font load failed: 404/i)
      await clean()
      assert.deepEqual((await snapshot()).draws,[])
      assert.deepEqual((await snapshot()).events,[])
    } else {
      assert.equal(result,'resolved')
      if (mode === 'unsupported-face') {
        await page.waitForFunction(()=>phase==='rejected')
        assert.match(await page.locator('#error').textContent(),/Unsupported web font/)
        assert.deepEqual((await snapshot()).events,[])
        console.log('UNSUPPORTED FACE',await page.locator('#status').textContent(),await page.locator('#error').textContent())
        await clean()
      } else if (mode === 'first') {
        assert.equal((await snapshot()).phase,'rejected')
        assert.ok((await snapshot()).refused > 0)
        assert.deepEqual((await snapshot()).events,[])
        await clean()
      } else if (mode === 'cancel') {
        assert.equal(await page.evaluate(() => { stopHost(); return stopHost.ready }),'closed')
        await clean()
      } else {
        if (mode === 'zero') {
          await page.locator('#surface').evaluate(el => el.dispatchEvent(new PointerEvent('pointerleave')))
          const s = await snapshot()
          assert.equal(s.phase,'pending')
          assert.deepEqual([s.draws,s.events],[[],[]])
          await page.locator('#surface').evaluate(el => { el.style.width = '360px' })
        }
        try { await page.waitForFunction(() => phase === 'accepted') }
        catch (err) {
          console.error('Startup trace',JSON.stringify(await snapshot()),await page.locator('#status').textContent(),await page.locator('#error').textContent())
          throw err
        }
        const s = await snapshot()
        assert.equal(s.draws[0][0],'Count 7')
        if (profile === 'fonts') {
          assert.equal(s.faces,2)
          assert.match(s.draws[0][1],/BloodFace\d+Source0/)
        }
        assert.deepEqual(s.events,[[7,'Count 7']])
        await click(7)
        if (mode === 'later') {
          await page.waitForFunction(() => refused > 0)
          const rejected = await snapshot()
          assert.equal(await page.evaluate(() => published.includes('Count 8')), false)
          assert.equal(await page.locator('#access button').getAttribute('aria-label'), 'Count 7')
          assert.ok(rejected.refused > 0)
          assert.deepEqual(rejected.events,s.events)
          await page.evaluate(() => { window.allow = true; document.querySelector('#surface').style.width = '380px' })
        }
        await page.waitForFunction(() => events.length >= 2)
        assert.deepEqual((await snapshot()).events,[[7,'Count 7'],[8,'Count 8']])
        await page.evaluate(() => { stopHost(); stopHost() })
        await clean()
        await page.evaluate(async () => { await restart(11) })
        await page.waitForFunction(() => events.length >= 3)
        assert.deepEqual((await snapshot()).events,[[7,'Count 7'],[8,'Count 8'],[11,'Count 11']])
        if (profile === 'fonts') {
          const draw = (await snapshot()).draws.find(([text])=>text === 'Count 11')
          assert.match(draw[1],/BloodFace\d+Source1/)
        }
      }
      await page.evaluate(() => { stopHost(); stopHost() })
      await clean()
      const coverage = await page.coverage.stopJSCoverage()
      const loader = coverage.find(item => item.url.endsWith('/window.js'))
      const checkReleases = marker => {
        const close = loader.functions.filter(f => f.functionName === 'close' &&
          loader.source.slice(f.ranges[0].startOffset,f.ranges[0].endOffset).includes(marker))
        assert.equal(close.length,1)
        assert.equal(close[0].ranges[0].count,['first','cancel','unsupported-face'].includes(mode) ? 1 : 2)
      }
      checkReleases('e.close_surface(handle)')
      if (profile === 'fonts') checkReleases('document.fonts.delete(font)')
    }
    if (!['invalid','cancel','missing','early','early-signal','early-font','abort-fetch','abort-font-fetch','auto-font-missing','unsupported-face'].includes(mode)) {
      assert.equal(await page.evaluate(() => backend), 'Blood / Wasm / '+(gpu?'WebGPU':'Canvas 2D'))
    }
    assert.deepEqual(errors,[])
    console.log(profile,gpu ? 'WebGPU' : 'Canvas',mode,'PASS')
  } finally {
    held?.response?.destroy()
    held = null
    await page.close()
  }
}

async function main() {
  for (const profile of profiles) {
    const manifest=fs.readFileSync(path.join(root,profile+'.sha256'),'utf8')
    for (const file of ['host.js','window.js','render.js','abi.js','editor.js','trap.js','surface.wasm','ui.wgsl']) {
      const digest=require('node:crypto').createHash('sha256').update(fs.readFileSync(path.join(root,profile,file))).digest('hex')
      assert.ok(manifest.split('\n').includes(digest+'  '+file),profile+'/'+file)
    }
    if (profile.endsWith('-control')) assert.deepEqual(fs.readFileSync(path.join(root,profile,'surface.wasm')),
      fs.readFileSync(path.join(root,profile.replace('-control',''),'surface.wasm')))
  }
  await new Promise(resolve=>server.listen(0,'127.0.0.1',resolve))
  const browser=await chromium.launch({executablePath:process.env.CHROME,headless:true,args:['--disable-background-networking','--no-first-run','--enable-gpu', ...(process.platform==='darwin'?['--use-angle=metal']:[])]})
  try {
    console.log(browser.version())
    for (const gpu of [false,true]) for (const profile of profiles) {
      const modes=ordinaryUnsupported?['unsupported-face']:laterOnly?['later']:profile.endsWith('-control')?['legacy','legacy-early']:['invalid','first','cancel','explicit','observer','zero','later','early','early-persisted','early-signal','abort-fetch',...(profile==='fonts'?['missing','early-font','abort-font-fetch','auto-font-missing']:['auto'])]
      for (const mode of modes) await check(browser,profile,server.address().port,mode,gpu)
    }
  } finally { await browser.close() }
}
main().catch(e=>{ console.error(e);process.exitCode=1 }).finally(()=>server.close())
