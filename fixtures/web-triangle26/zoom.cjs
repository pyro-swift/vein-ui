// Real browser backing-scale regression. Uses the existing Count fixture, not a second renderer.
const assert = require('node:assert/strict');
const fs = require('node:fs');
const path = require('node:path');
const http = require('node:http');
const {chromium} = require(process.env.PLAYWRIGHT_MODULE || 'playwright-core');
const site = path.resolve(process.argv[2] || '');
const output = process.argv[3];
const server = http.createServer((req,res) => {
  const name = new URL(req.url,'http://localhost').pathname.slice(1) || 'index.html';
  if (!/^[A-Za-z0-9_.-]+$/.test(name) || !fs.existsSync(path.join(site,name))) {res.writeHead(404);return res.end();}
  res.setHeader('Content-Type',({js:'text/javascript',wasm:'application/wasm',html:'text/html',wgsl:'text/plain'})[name.split('.').pop()] || 'text/plain');
  res.end(fs.readFileSync(path.join(site,name)));
});

async function instrument(page,lane) {
  await page.addInitScript(lane => {
    const w=window.zoomWitness={steps:0,closes:0,submits:0,labels:0,mediaListeners:0,adapter:null};
    const instantiate=WebAssembly.instantiate.bind(WebAssembly);
    WebAssembly.instantiate=async(...args)=>{
      const r=await instantiate(...args),e=(r.instance??r)?.exports;
      if(!e?.step_surface)return r;
      const exports={...e,step_surface:(...a)=>{w.steps++;return e.step_surface(...a)},close_surface:(...a)=>{w.closes++;return e.close_surface(...a)}};
      return r.instance?{module:r.module,instance:{exports}}:{exports};
    };
    const fill=CanvasRenderingContext2D.prototype.fillText;
    CanvasRenderingContext2D.prototype.fillText=function(...args){w.labels++;return fill.apply(this,args)};
    const match=window.matchMedia.bind(window);
    window.matchMedia=q=>{
      const m=match(q);
      if(q.startsWith('(resolution:')) {
        const add=m.addEventListener.bind(m),remove=m.removeEventListener.bind(m),active=new Set();
        m.addEventListener=(type,fn,...a)=>{if(type==='change'&&!active.has(fn)){active.add(fn);w.mediaListeners++;}return add(type,fn,...a)};
        m.removeEventListener=(type,fn,...a)=>{if(type==='change'&&active.delete(fn))w.mediaListeners--;return remove(type,fn,...a)};
      }
      return m;
    };
    if(navigator.gpu){
      if(lane==='canvas')Object.defineProperty(navigator,'gpu',{value:undefined});
      else {
        const rq=navigator.gpu.requestAdapter.bind(navigator.gpu);
        navigator.gpu.requestAdapter=async(...a)=>{
          if(lane==='rejection')throw Error('Intentional startup rejection');
          const ad=await rq(...a),info=ad.info;
          w.adapter={vendor:info.vendor,architecture:info.architecture,fallback:info.isFallbackAdapter};
          const rd=ad.requestDevice.bind(ad);
          ad.requestDevice=async(...p)=>{const d=await rd(...p),q=d.queue,s=q.submit.bind(q);q.submit=(...x)=>{w.submits++;return s(...x)};return d};
          return ad;
        };
      }
    }
  },lane);
}
const state=page=>page.evaluate(()=>{
  const r=document.querySelector('#surface').getBoundingClientRect();
  return {css:[r.width,r.height],xy:[r.x,r.y],dpr:devicePixelRatio,pinch:visualViewport.scale,
    backing:[...document.querySelectorAll('#surface canvas')].map(c=>[c.width,c.height]),
    focused:document.activeElement?.getAttribute('data-id'),...zoomWitness};
});
const shot=async cd=>Buffer.from((await cd.send('Page.captureScreenshot',{format:'png',fromSurface:true,captureBeyondViewport:false})).data,'base64');
async function metrics(cd,w,h,dpr) {await cd.send('Emulation.setDeviceMetricsOverride',{width:w,height:h,deviceScaleFactor:dpr,mobile:false});}
async function expectBacking(page,cd,scale) {
  // Headless CDP defers actual resolution media notifications until a compositor frame is requested.
  // Never dispatch a synthetic media event: flush one screenshot then await the real redraw.
  await shot(cd);
  await page.waitForFunction(scale=>{
    const el=document.querySelector('#surface'),w=Math.round(el.clientWidth*scale),h=Math.round(el.clientHeight*scale);
    return el.dataset.backingScaleLimited==='false' && [...el.querySelectorAll('canvas')].every(c=>c.width===w&&c.height===h);
  },scale,{timeout:3000});
  return state(page);
}
async function open(browser,origin,lane,dpr=2) {
  const c=await browser.newContext({viewport:{width:760,height:520},deviceScaleFactor:dpr,reducedMotion:'reduce'});
  const p=await c.newPage();const errors=[];p.on('pageerror',e=>errors.push(e.message));await instrument(p,lane);
  const cd=await c.newCDPSession(p);await metrics(cd,760,520,dpr);
  await p.goto(origin);const button=p.getByRole('button',{name:'Count 0',exact:true});await button.waitFor();
  assert.equal(await p.locator('#status').textContent(),'Blood / Wasm / '+(lane==='gpu'?'WebGPU':'Canvas 2D'));
  if(lane==='gpu')assert.equal((await state(p)).adapter?.fallback,false,'hardware WebGPU required');
  await button.focus();await p.keyboard.press('Space');await p.getByRole('button',{name:'Count 1',exact:true}).waitFor();
  return {c,p,cd,errors};
}
async function compareRasters(page,a,b,s,scale) {
  const sample=await page.evaluate(async({a,b,s,scale})=>{
    const read=async png=>{
      const im=await createImageBitmap(await(await fetch('data:image/png;base64,'+png)).blob());
      const cv=new OffscreenCanvas(im.width,im.height),ctx=cv.getContext('2d');ctx.drawImage(im,0,0);
      // Compare only the painted surface, not changing surrounding counters or browser chrome.
      return ctx.getImageData(Math.ceil((s.xy[0]+4)*scale),Math.ceil((s.xy[1]+4)*scale),Math.floor((s.css[0]-8)*scale),Math.floor((s.css[1]-8)*scale)).data;
    };
    const x=await read(a),y=await read(b);let diff=0,total=0;
    for(let i=0;i<x.length;i+=4){if(Math.max(...[0,1,2].map(j=>Math.abs(x[i+j]-y[i+j])))>4)diff++;total++;}
    return {diff,total};
  },{a:a.toString('base64'),b:b.toString('base64'),s,scale});
  assert(sample.diff/sample.total<0.005,'dynamic backing differs from fresh physical raster '+JSON.stringify(sample));
  return sample;
}
async function exercise(browser,origin,lane) {
  const {c,p,cd,errors}=await open(browser,origin,lane);
  try {
    let before=await state(p);const steps=before.steps,focus=before.focused;
    for(const z of [1.25,1.5,2]) {
      await metrics(cd,760,520,2*z);const next=await expectBacking(p,cd,2*z);
      assert.deepEqual(next.css,before.css);assert.equal(next.steps,steps);assert.equal(next.focused,focus);
      assert(next.labels>before.labels);if(lane==='gpu')assert(next.submits>before.submits);
      assert.equal(next.mediaListeners,1);await p.getByRole('button',{name:'Count 1',exact:true}).waitFor();
      const raster=await shot(cd),fresh=await open(browser,origin,lane,2*z);
      try {
        const f=await expectBacking(fresh.p,fresh.cd,2*z);assert.deepEqual(f.css,next.css);assert.deepEqual(f.xy,next.xy);
        const result=await compareRasters(p,raster,await shot(fresh.cd),next,2*z);
        console.log('PASS DPR-only physical raster',lane,z,JSON.stringify({backing:next.backing[0],steps:next.steps,...result}));
        if(output)fs.writeFileSync(path.join(output,`${lane}-${z}.png`),raster);
      } finally {await fresh.c.close();}
      before=next;
    }
    await metrics(cd,760,520,2);await expectBacking(p,cd,2);before=await state(p);
    for(const z of [1.25,1.5,2]) {
      await cd.send('Emulation.setPageScaleFactor',{pageScaleFactor:z});const next=await expectBacking(p,cd,2*z);
      assert.equal(next.dpr,2);assert.equal(next.pinch,z);assert.deepEqual(next.css,before.css);
      assert.equal(next.steps,steps);assert.equal(next.focused,focus);assert(next.labels>before.labels);
      if(lane==='gpu')assert(next.submits>before.submits);
      await p.getByRole('button',{name:'Count 1',exact:true}).waitFor();before=next;
      console.log('PASS compositor pinch',lane,z,JSON.stringify({backing:next.backing[0],steps:next.steps}));
    }
    // A same-scale visual viewport event (pan/keyboard geometry) must not schedule more paint.
    await p.evaluate(()=>visualViewport.dispatchEvent(new Event('resize')));await p.waitForTimeout(100);
    let unchanged=await state(p);assert.equal(unchanged.steps,before.steps);assert.equal(unchanged.labels,before.labels);assert.equal(unchanged.submits,before.submits);
    await cd.send('Emulation.setPageScaleFactor',{pageScaleFactor:1});await expectBacking(p,cd,2);
    for(const z of [1.25,1.5,2]) {
      await metrics(cd,Math.round(760/z),Math.round(520/z),2*z);const next=await expectBacking(p,cd,2*z);
      assert.equal(next.pinch,1);await p.getByRole('button',{name:'Count 1',exact:true}).waitFor();
      console.log('PASS page-zoom metrics',lane,z,JSON.stringify({backing:next.backing[0],css:next.css}));
    }
    await p.keyboard.press('Space');await p.getByRole('button',{name:'Count 2',exact:true}).waitFor();
    const last=await state(p);
    await p.evaluate(()=>{visualViewport.dispatchEvent(new Event('resize'));window.dispatchEvent(new PageTransitionEvent('pagehide',{persisted:false}))});
    await p.waitForTimeout(100);const retired=await p.evaluate(()=>zoomWitness);
    assert.equal(retired.closes,1);assert.equal(retired.mediaListeners,0);assert.equal(retired.labels,last.labels);assert.equal(retired.submits,last.submits);
    assert.deepEqual(errors,[]);console.log('PASS retired scale listeners and pending redraw',lane);
  } finally {await c.close();}
}
(async()=>{
  assert(fs.existsSync(path.join(site,'surface.wasm')));if(output)fs.mkdirSync(output,{recursive:true});
  await new Promise((resolve,reject)=>{server.on('error',reject);server.listen(0,'127.0.0.1',resolve)});
  let browser;try{
    browser=await chromium.launch({executablePath:process.env.CHROME,headless:true,args:['--disable-background-networking','--no-first-run']});
    const origin=`http://127.0.0.1:${server.address().port}`;
    for(const lane of (process.env.LANES?.split(',')||['gpu','canvas','rejection']))await exercise(browser,origin,lane);
  } finally {if(browser)await browser.close();server.close();}
})().catch(e=>{console.error(e);process.exitCode=1});
