// The two sites share one Wasm view. Route the local build in memory only.
const assert = require('node:assert/strict');
const fs = require('node:fs');
const path = require('node:path');
const { chromium } = require(process.env.PLAYWRIGHT_MODULE || 'playwright-core');
const out = process.argv[2];
const mime = { js:'text/javascript', wasm:'application/wasm', html:'text/html', wgsl:'text/plain' };

async function readback(browser, profile, gpu, scale) {
  const context = await browser.newContext({viewport:{width:480,height:360}, deviceScaleFactor:scale});
  try {
    await context.route('**/*', route => {
      const url = new URL(route.request().url());
      const name = url.pathname.slice(1) || 'index.html';
      if (url.origin !== 'http://localhost' || !/^[\w.-]+\.(html|js|wasm|wgsl)$/.test(name)) return route.abort();
      return route.fulfill({path:path.join(out,profile,name), contentType:mime[name.split('.').pop()]});
    });
    if (!gpu) await context.addInitScript(() => Object.defineProperty(navigator,'gpu',{value:undefined}));
    const page = await context.newPage();
    const errors = [];
    page.on('pageerror', e => errors.push(e.message));
    await page.goto('http://localhost/');
    await page.waitForFunction(() => document.querySelector('#counter').textContent.includes('at rest') ||
      document.querySelector('#error').textContent, null, {timeout:12000});
    assert.deepEqual(errors, []);
    assert.equal(await page.locator('#error').textContent(), '');
    const backend = gpu ? 'WebGPU' : 'Canvas 2D';
    assert.equal(await page.locator('#status').textContent(), 'Blood / Wasm / '+backend);
    const extent = await page.locator('#back').evaluate(c => [c.width,c.height]);
    assert.deepEqual(extent,[128*scale,64*scale]);
    const file = path.join(out,`${profile}-${backend}-${scale}.png`);
    const png = await page.screenshot({path:file,clip:{x:0,y:0,width:128,height:64},scale:'device'});
    const samples = await page.evaluate(async ({png,scale}) => {
      const b = await createImageBitmap(await (await fetch('data:image/png;base64,'+png)).blob());
      const ctx = new OffscreenCanvas(b.width,b.height).getContext('2d');
      ctx.drawImage(b,0,0);
      const data = ctx.getImageData(0,0,b.width,b.height).data;
      const area = [0,28*scale].map(offset => {
        let lo=255, hi=0, seams=0, leaks=0;
        for (let y=Math.floor(14*scale); y<24*scale; ++y) {
          for (let x=0; x<40*scale; ++x) {
            const red = data[4*((offset+y)*b.width+x)];
            if (x<4*scale || x>=36*scale) { if (red) leaks++; continue; }
            lo=Math.min(lo,red);
            hi=Math.max(hi,red);
            if (Math.abs(red-41)>1) seams++;
          }
        }
        return {lo,hi,seams,leaks};
      });
      const blue = [41,48,55,64].map(x=>data[4*(Math.floor(10*scale)*b.width+Math.floor(x*scale))+2]);
      return {width:b.width,height:b.height,area,blue};
    }, {png:png.toString('base64'),scale});
    console.log(profile,backend,scale,JSON.stringify(samples));
    assert.equal(samples.width,128*scale);
    assert.equal(samples.height,64*scale);
    assert.deepEqual(samples.blue,[255,0,255,255]);
    for (const [index,row] of samples.area.entries()) {
      assert.equal(row.leaks,0);
      if (profile==='stock') assert.equal(row.hi,0);
      else if (index===1 || !gpu) assert.equal(row.seams,0);
      else assert(row.hi===41 && row.lo>=38 && row.seams<=31);
    }
  } finally { await context.close(); }
}

(async () => {
  assert.deepEqual(fs.readFileSync(path.join(out,'stock','surface.wasm')),fs.readFileSync(path.join(out,'patched','surface.wasm')));
  const browser = await chromium.launch({executablePath:process.env.CHROME,headless:true,args:['--disable-background-networking','--no-first-run']});
  try {
    console.log('Chrome',await browser.version());
    for (const profile of ['stock','patched']) for (const gpu of [true,false]) for (const scale of [1,1.25,2,2.5]) {
      await readback(browser,profile,gpu,scale);
    }
  } finally { await browser.close(); }
})().catch(e=>{console.error(e);process.exitCode=1});
