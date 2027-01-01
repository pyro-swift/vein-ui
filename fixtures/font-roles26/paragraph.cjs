// Independent Chromium CSS reference. Inspect compositor pixels and DOM
// ranges, without depending on a component library or system font install.
const assert = require('node:assert/strict');
const fs = require('node:fs');
const { chromium } = require(process.env.PLAYWRIGHT_MODULE || 'playwright-core');
const font = fs.readFileSync(__dirname + '/fonts/Figtree.ttf').toString('base64');
const source = 'Blue sky\nDay';

async function main() {
  const browser = await chromium.launch({ executablePath: process.env.CHROME, headless: true });
  try {
    console.log(browser.version());
    for (const dpr of [1, 2]) {
      const page = await browser.newPage({ viewport: { width: 200, height: 120 }, deviceScaleFactor: dpr });
      await page.setContent(`<style>
        @font-face{font-family:Probe;src:url(data:font/ttf;base64,${font});font-weight:300 900}
        body{margin:4px;background:black;color:white}p{margin:0;white-space:pre-wrap;font-family:Probe}
        b{color:lime;font-weight:700}i{display:inline-block;width:0;height:0}
      </style><p><span>Blue<i></i></span> <b>sky<i></i></b>\n<span>Day<i></i></span></p>`);
      await page.evaluate(async () => {
        await document.fonts.ready;
        for (const weight of [400, 700]) {
          if (!(await document.fonts.load(weight+' 16px Probe')).length) throw Error('font unavailable');
        }
      });
      for (const scale of [1, 1.25]) {
        let first;
        for (const width of [160, 48, 160]) {
          const geometry = await page.evaluate(({scale,width}) => {
            const p = document.querySelector('p');
            Object.assign(p.style,{width:width+'px',fontSize:16*scale+'px',lineHeight:26*scale+'px'});
            const ranges = [...p.children].map(el => {
              const range = document.createRange();
              range.selectNodeContents(el.firstChild);
              const box = range.getBoundingClientRect();
              return {word:range.toString(),left:box.left,right:box.right,baseline:el.lastChild.getBoundingClientRect().top};
            });
            return {text:p.textContent,lines:p.offsetHeight/(26*scale),ranges};
          }, {scale,width});
          assert.equal(geometry.text, source);
          assert.deepEqual(geometry.ranges.map(r=>r.word), ['Blue','sky','Day']);
          const count = width === 48 ? 3 : 2;
          assert.equal(Math.round(geometry.lines), count);
          const baseline = [...new Set(geometry.ranges.map(r=>r.baseline))];
          assert.equal(baseline.length, count);
          for (const r of geometry.ranges) assert(r.left>=4 && r.right<=4+width);
          const png = (await page.screenshot()).toString('base64');
          const rows = await page.evaluate(async ({png,baseline,scale,dpr}) => {
            const image = await createImageBitmap(await (await fetch('data:image/png;base64,'+png)).blob());
            const ctx = new OffscreenCanvas(image.width,image.height).getContext('2d');
            ctx.drawImage(image,0,0);
            const data = ctx.getImageData(0,0,image.width,image.height).data;
            return baseline.map((base,j)=>{
              const top = 4+j*26*scale;
              let regular=0,bold=0,below=0;
              for(let i=0;i<data.length;i+=4){
                const y=Math.floor(i/4/image.width)/dpr;
                if(y<top || y>=top+26*scale || data[i+1]<128) continue;
                if(data[i]<64) bold++; else regular++;
                if(y>=base+1) below++;
              }
              return {base,regular,bold,below};
            });
          }, {png,baseline,scale,dpr});
          rows.forEach(({base,regular,bold,below},j)=>{
            assert(base>4+j*26*scale && base<4+(j+1)*26*scale);
            assert.equal(bold>0,j===count-2);
            assert.equal(regular>0,count===2 || j!==1);
            if(count===2 || j!==0) assert(below>0);
          });
          if (width===160) {
            if (first) assert.deepEqual({geometry,rows},first);
            first={geometry,rows};
          }
          console.log(JSON.stringify({dpr,scale,width,geometry,rows}));
        }
      }
      await page.close();
    }
  } finally { await browser.close(); }
}
main().catch(error=>{console.error(error);process.exitCode=1});
