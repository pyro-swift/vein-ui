// Browser witness for shape-band composition. No application-side renderer.
const assert = require('node:assert/strict');
const fs = require('node:fs');
const path = require('node:path');
const http = require('node:http');
const { chromium } = require(process.env.PLAYWRIGHT_MODULE || 'playwright-core');
const site = path.resolve(process.argv[2] || '');
const assets = new Set(['render.js', 'abi.js', 'ui.wgsl']);
const server = http.createServer((req, res) => {
  const name = new URL(req.url, 'http://localhost').pathname.slice(1);
  if (name === '') {
    res.setHeader('Content-Type', 'text/html');
    return res.end('<body style="margin:0;background:white"></body>');
  }
  if (!assets.has(name)) return res.writeHead(404).end();
  res.setHeader('Content-Type', name.endsWith('.js') ? 'text/javascript' : 'text/plain');
  res.end(fs.readFileSync(path.join(site, name)));
});

async function run(browser, canvas) {
  const page = await browser.newPage({ viewport: { width: 320, height: 200 }, deviceScaleFactor: 2 });
  try {
    if (canvas) await page.addInitScript(() => Object.defineProperty(navigator, 'gpu', { value: undefined }));
    await page.goto('http://127.0.0.1:' + server.address().port);
    const backend = await page.evaluate(async canvas => {
      const { renderer } = await import('/render.js');
      const { STRIDE, QUAD, QUAD_KIND } = await import('/abi.js');
      const base = document.createElement('canvas'), ink = document.createElement('canvas');
      for (const c of [base, ink]) {
        c.width = 640; c.height = 400;
        c.style.cssText = 'position:absolute;inset:0;width:320px;height:200px';
        document.body.append(c);
      }
      const [kind, draw, close] = await renderer(base, e => { throw e; }, null, canvas);
      const lin = x => x <= .04045 ? x / 12.92 : ((x + .055) / 1.055) ** 2.4;
      const run = { text: 'remote text', face: 0, size: 12, align: 0, ink: '#000',
        x: 200, y: 150, w: 100, h: 20, bounds: [0, 0, 320, 200],
        radii: [0, 0, 0, 0], banded: true };
      window.renderCase = ({ bg, css, colors }, band) => {
        document.body.style.backgroundColor = css || '#fff';
        const quads = new Uint8Array((colors.length + 1) * STRIDE.quad), v = new DataView(quads.buffer);
        const quad = (i, rect, flags, rgb, a) => {
          const o = i * STRIDE.quad;
          rect.forEach((n, j) => v.setFloat32(o + QUAD.rect + j * 4, n, true));
          [0, 0, 320, 200].forEach((n, j) => v.setFloat32(o + QUAD.clip + j * 4, n, true));
          v.setUint32(o + QUAD.kind, QUAD_KIND.rect, true);
          v.setUint32(o + QUAD.flags, flags, true);
          const half = new Uint16Array(new Float16Array([...rgb.map(x => lin(x / 255) * a), a]).buffer);
          half.forEach((n, j) => v.setUint16(o + QUAD.fill + j * 2, n, true));
        };
        quad(0, [0, 0, 320, 200], 0, bg || [0, 0, 0], bg ? 1 : 0);
        colors.forEach(([rgb, a], i) => quad(i + 1, [40, 40, 100, 100], (i + 1) * 256, rgb, a));
        return draw({ quads, count: colors.length + 1, clips: new Uint8Array(0), clipCount: 0,
          runs: [{ ...run, band }], controls: [], focus: 0n, bg: [0, 0, 0, 0] },
          320, 200, 2, { baseInk: ink.getContext('2d') });
      };
      window.closeFixture = close;
      return kind;
    }, canvas);
    assert.equal(backend, canvas ? 'Canvas 2D' : 'WebGPU');
    const cases = [
      { name: 'reported', bg: [253, 253, 253], colors: [[[245, 30, 70], .0896]] },
      { name: 'synthetic', bg: [250, 250, 250], colors: [[[255, 23, 68], .0896]] },
      { name: 'opaque', bg: [42, 90, 160], colors: [[[12, 157, 231], 1]] },
      { name: 'zero', bg: [42, 90, 160], colors: [[[255, 255, 255], 0]] },
      { name: 'half', bg: [20, 30, 40], colors: [[[225, 55, 180], .5]] },
      { name: 'transparent-white', colors: [[[255, 10, 0], .5]] },
      { name: 'transparent-black', css: '#000', colors: [[[255, 10, 0], .5]] },
      { name: 'stack', bg: [42, 90, 160], colors: [[[245, 30, 70], .3], [[16, 180, 200], .7], [[220, 220, 220], .15]] },
    ];
    const rows = [];
    for (const spec of cases) {
      const values = [];
      for (const band of [spec.colors.length, 0, spec.colors.length, 0]) {
        const inter = await page.evaluate(({ spec, band }) => window.renderCase(spec, band), { spec, band });
        assert.equal(inter, band === 0, spec.name + ' must exercise both renderer routes');
        const shot = await page.screenshot({ scale: 'css' });
        const pix = await page.evaluate(async png => {
          const img = await createImageBitmap(await (await fetch('data:image/png;base64,' + png)).blob());
          const c = new OffscreenCanvas(img.width, img.height), ctx = c.getContext('2d');
          ctx.drawImage(img, 0, 0);
          return [...ctx.getImageData(90, 90, 1, 1).data];
        }, shot.toString('base64'));
        values.push(pix);
      }
      assert.deepEqual(values[0], values[2], spec.name + ' direct frame repeat');
      assert.deepEqual(values[1], values[3], spec.name + ' interleaved repeat');
      rows.push({ name: spec.name, direct: values[0], interleaved: values[1] });
    }
    await page.evaluate(() => window.closeFixture());
    return rows;
  } finally { await page.close(); }
}

function near(a, b, tolerance, message) {
  assert(a.every((v, i) => Math.abs(v - b[i]) <= tolerance), message + ': ' + a + ' vs ' + b);
}

(async () => {
  await new Promise(r => server.listen(0, '127.0.0.1', r));
  const browser = await chromium.launch({
    executablePath: process.env.CHROME_PATH || '/Applications/Google Chrome.app/Contents/MacOS/Google Chrome',
    headless: true, args: ['--disable-background-networking', '--no-first-run'],
  });
  try {
    const gpu = await run(browser, false), canvas = await run(browser, true);
    console.log(JSON.stringify({ gpu, canvas }, null, 2));
    for (const [i, row] of gpu.entries()) {
      // Exact user pixels and opaque/zero-alpha cases; grouped 8-bit layers can differ
      // by a rounding code value (and accumulate across a finite stack).
      near(row.direct, row.interleaved, row.name === 'stack' ? 2 : 0, row.name + ' path invariance');
      near(row.direct, canvas[i].direct, row.name === 'stack' ? 3 : 2, row.name + ' Canvas 2D reference');
    }
    assert.deepEqual(gpu[0].direct, [252, 233, 236, 255]);
    assert.deepEqual(gpu[1].direct, [250, 229, 233, 255]);
    assert.deepEqual(gpu[2].direct, [12, 157, 231, 255]);
    assert.deepEqual(gpu[3].direct, [42, 90, 160, 255]);
  } finally { await browser.close(); server.close(); }
})().catch(e => { console.error(e); process.exitCode = 1; server.close(); });
