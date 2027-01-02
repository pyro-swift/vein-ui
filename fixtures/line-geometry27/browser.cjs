const assert = require('node:assert/strict')
const fs = require('node:fs')
const path = require('node:path')
const {chromium} = require(process.env.PLAYWRIGHT_MODULE || 'playwright-core')
const [fonts, file] = process.argv.slice(2)
const close = (x, y) => assert(Math.abs(x - y) < 0.02, x + ' vs ' + y)

// Reject missing, duplicated or non-finite observations before pairing hosts.
const rows = new Map()
for (const row of fs.readFileSync(file, 'utf8').trim().split('\n')) {
  const fields = row.split(' ')
  assert.equal(fields.length, 12)
  const values = fields.slice(4).map(Number)
  assert(values.every(Number.isFinite))
  const key = [...fields.slice(0, 3).map(Number), fields[3]].join(' ')
  assert(!rows.has(key))
  rows.set(key, values)
}
assert.equal(rows.size, 16)

async function observe(page, session, nodeId, sample) {
  const dom = await page.evaluate(async ({pt, weight, pitch, label}) => {
    const line = document.querySelector('div')
    line.style.font = weight + ' ' + pt + 'px/' + (pitch ? pitch + 'px' : 'normal') + ' Witness'
    const marker = document.createElement('span')
    marker.style.cssText = 'display:inline-block;width:0;height:0;vertical-align:baseline'
    line.replaceChildren(label, marker)
    await document.fonts.ready
    const box = line.getBoundingClientRect()
    const probe = marker.getBoundingClientRect()
    const range = document.createRange()
    range.selectNodeContents(line.firstChild)
    return {width:range.getBoundingClientRect().width, height:box.height,
      baseline:probe.top - box.top, top:box.top, marker:probe.height}
  }, sample)
  assert.equal(dom.marker, 0)
  assert.equal(dom.top, 8)
  assert(dom.baseline > 0 && dom.baseline < dom.height)
  if (sample.pitch) assert.equal(dom.height, sample.pitch)
  const result = await session.send('CSS.getPlatformFontsForNode', {nodeId})
  assert.equal(result.fonts.length, 1)
  const face = result.fonts[0]
  assert(face.isCustomFont)
  assert.equal(face.glyphCount, sample.label.length)
  assert.equal(face.postScriptName, sample.weight === 600 ? 'FigtreeLight-SemiBold' : 'FigtreeLight-Regular')

  // Decode a screenshot of the DOM. Do not re-draw the label with Canvas.
  const png = await page.screenshot({scale:'device'})
  const ink = await page.evaluate(async ({url, scale}) => {
    const img = new Image()
    img.src = url
    await img.decode()
    const canvas = document.createElement('canvas')
    canvas.width = img.width
    canvas.height = img.height
    const ctx = canvas.getContext('2d')
    ctx.drawImage(img, 0, 0)
    const pixels = ctx.getImageData(0, 0, img.width, img.height).data
    let lo = img.height, hi = 0
    for (let i = 1; i < pixels.length; i += 4) {
      if (pixels[i] < 16) continue
      const y = Math.floor(i / (4 * img.width)) - 8 * scale
      lo = Math.min(lo, y)
      hi = y + 1
    }
    return {lo, hi, height:img.height, dpr:devicePixelRatio}
  }, {url:'data:image/png;base64,' + png.toString('base64'), scale:sample.scale})
  assert.equal(ink.dpr, sample.scale)
  assert.equal(ink.height, 40 * sample.scale)
  assert(ink.lo >= 0 && ink.lo < ink.hi && ink.hi < 32 * sample.scale)
  return [dom.width, dom.height, dom.baseline, ink.lo, ink.hi]
}

async function pair(browser, scale) {
  const page = await browser.newPage({viewport:{width:64, height:40}, deviceScaleFactor:scale})
  await page.setContent('<!doctype html><style>body{margin:8px;background:black;color:white}div{white-space:nowrap;font-synthesis:none}</style><div></div>')
  const session = await page.context().newCDPSession(page)
  await session.send('DOM.enable')
  await session.send('CSS.enable')
  const {root} = await session.send('DOM.getDocument')
  const {nodeId} = await session.send('DOM.querySelector', {nodeId:root.nodeId, selector:'div'})
  for (const [pt, weight] of [[12, 600], [14, 400]]) {
    const bytes = fs.readFileSync(path.join(fonts, 'figtree-latin-' + weight + '-normal.woff2'))
    await page.evaluate(async ({weight, data}) => {
      const face = new FontFace('Witness', Uint8Array.from(atob(data), c => c.charCodeAt(0)), {weight:String(weight)})
      document.fonts.add(await face.load())
    }, {weight, data:bytes.toString('base64')})
    const offsets = new Map()
    for (const pitch of [0, 20]) for (const label of ['x', 'Hpg']) {
      const key = [scale, pt, pitch, label]
      const native = rows.get(key.join(' '))
      const [asc, desc, leading, width, height, base, lo, hi] = native
      close(asc, pt * 0.95)
      close(desc, pt * 0.25)
      close(leading, 0)
      close(height, pitch || asc + desc)
      close(base, height * asc / (asc + desc))
      assert(lo >= 0 && hi > lo)
      const dom = await observe(page, session, nodeId, {pt, weight, pitch, label, scale})
      close(width, dom[0])
      // For a fixed face, size and backing, changing pitch must translate
      // each edge by the baseline delta. Do not require identical host ink.
      const snap = Math.round(base * scale)
      const [, , cssBase, cssLo, cssHi] = dom
      const edges = [lo - snap, hi - snap, cssLo - cssBase * scale, cssHi - cssBase * scale]
      if (pitch === 0) offsets.set(label, edges)
      else assert.deepEqual(edges, offsets.get(label), key.join(' '))
      console.log([...key, ...native, snap, ...dom].join('\t'))
    }
  }
  await page.close()
}

async function run() {
  const browser = await chromium.launch({executablePath:process.env.CHROME})
  try {
    console.error('Chromium ' + browser.version())
    console.log('dpr pt pitch text asc desc lead advance height base top end snapPx cssAdvance cssHeight cssBase cssTop cssEnd'.split(' ').join('\t'))
    for (const scale of [1, 2]) await pair(browser, scale)
  } finally { await browser.close() }
}
run().catch(error => { console.error(error); process.exitCode = 1 })
