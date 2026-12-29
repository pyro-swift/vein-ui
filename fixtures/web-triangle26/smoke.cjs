// Real Chrome browser fixture for the pinned triangle host (no app-side renderer).
const assert = require('node:assert/strict');
const fs = require('node:fs');
const path = require('node:path');
const http = require('node:http');
const { chromium } = require(process.env.PLAYWRIGHT_MODULE || 'playwright-core');
const site = path.resolve(process.argv[2] || '');
const capture = process.argv[3];
const rawOnly = process.env.RAW_ONLY === '1';
const encodedComposition = process.env.WEB_COMPOSITION === '1';
const server = http.createServer((req, res) => {
  const name = new URL(req.url, 'http://localhost').pathname.slice(1) || 'index.html';
  if (!/^[A-Za-z0-9_.-]+$/.test(name)) { res.writeHead(404); return res.end(); }
  const file = path.join(site, name);
  if (!fs.existsSync(file)) { res.writeHead(404); return res.end(); }
  const type = { js:'text/javascript', wasm:'application/wasm', html:'text/html', wgsl:'text/plain' }[name.split('.').pop()];
  res.setHeader('Content-Type', type || 'text/plain'); res.end(fs.readFileSync(file));
});

async function shotPixels(page, selector, points, file) {
  const r = await page.locator(selector).boundingBox();
  assert(r, selector);
  const img = await page.screenshot({ scale:'css', ...(file ? {path:file}: {}) });
  return page.evaluate(async ({png,r,points}) => {
    const b = await createImageBitmap(await (await fetch('data:image/png;base64,'+png)).blob());
    const c = new OffscreenCanvas(b.width,b.height), ctx=c.getContext('2d');
    ctx.drawImage(b,0,0);
    return points.map(([x,y])=>[...ctx.getImageData(Math.floor(r.x+x),Math.floor(r.y+y),1,1).data]);
  }, {png:img.toString('base64'),r,points});
}
function almost(p, rgb, msg, tolerance=4) {
  assert(p.slice(0,3).every((x,i)=>Math.abs(x-rgb[i])<=tolerance), msg+': '+p);
}

async function witness(page, lane) {
  await page.addInitScript(lane=>{
    const w=window.triangleWitness={frames:0,closes:0,destroys:0,submits:0,writes:0,writeBytes:0,triangles:[],memoryBytes:0,canvasFills:0,liveBufferBytes:0,peakBufferBytes:0,adapter:null,adapterAttempts:0};
    const fill=CanvasRenderingContext2D.prototype.fill;
    CanvasRenderingContext2D.prototype.fill=function(...a){w.canvasFills++;return fill.apply(this,a)};
    const instantiate=WebAssembly.instantiate.bind(WebAssembly);
    WebAssembly.instantiate=async (...args)=>{
      const r=await instantiate(...args), e=(r.instance??r)?.exports;
      if(!e?.read_surface_tris)return r;
      const env={...e};
      env.step_surface=(...a)=>{w.frames++;return e.step_surface(...a)};
      env.close_surface=(...a)=>{w.closes++;return e.close_surface(...a)};
      env.read_surface_tris=(...a)=>{
        const got=e.read_surface_tris(...a);
        if(got>0&&got<=a[2]) {
          const d=new DataView(e.memory.buffer,a[1],got*64);
          w.memoryBytes=e.memory.buffer.byteLength;
          w.triangles=Array.from({length:got},(_,i)=>{
            const o=i*64;
            return {rect:Array.from({length:6},(_,j)=>d.getFloat32(o+j*4,true)),
              ink:Array.from({length:4},(_,j)=>d.getUint16(o+24+j*2,true)),
              clip:d.getUint32(o+48,true),flags:d.getUint32(o+52,true)};
          });
        }
        return got;
      };
      return r.instance ? {module:r.module,instance:{exports:env}} : {exports:env};
    };
    if(navigator.gpu){
      const request=navigator.gpu.requestAdapter.bind(navigator.gpu);
      navigator.gpu.requestAdapter=async (...args)=>{
        w.adapterAttempts++;
        if(lane==='rejection')throw Error('Intentional adapter startup rejection');
        const a=await request(...args);
        if(a){
          const i=a.info;
          w.adapter={vendor:i.vendor,architecture:i.architecture,device:i.device,description:i.description,isFallbackAdapter:i.isFallbackAdapter??a.isFallbackAdapter??null};
          const rd=a.requestDevice.bind(a);
          a.requestDevice=async (...p)=>{
            const d=await rd(...p);
            window.destroyFixtureDevice=()=>d.destroy();
            const destroy=d.destroy.bind(d), q=d.queue, submit=q.submit.bind(q), writeBuffer=q.writeBuffer.bind(q);
            const createBuffer=d.createBuffer.bind(d);
            d.createBuffer=desc=>{
              const b=createBuffer(desc), size=b.size, free=b.destroy.bind(b);
              let freed=false;
              w.liveBufferBytes+=size;w.peakBufferBytes=Math.max(w.peakBufferBytes,w.liveBufferBytes);
              b.destroy=()=>{if(!freed){freed=true;w.liveBufferBytes-=size}free()};
              return b;
            };
            d.destroy=()=>{w.destroys++;destroy()};
            q.submit=(...x)=>{w.submits++;return submit(...x)};
            q.writeBuffer=(...x)=>{w.writes++;w.writeBytes+=x[4]??x[2]?.byteLength??0;return writeBuffer(...x)};
            return d;
          };
        }
        return a;
      };
      if(lane==='canvas')Object.defineProperty(navigator,'gpu',{value:undefined});
    }
  },lane);
}

async function rawCanary(page, gpu) {
  const outcome=await page.evaluate(async gpu=>{
    const {renderer}=await import('/render.js');
    const {STRIDE,QUAD,QUAD_KIND,QUAD_OVERLAY,STROKE,STROKE_KIND,NO_CLIP}=await import('/abi.js');
    const container=document.createElement('div'); container.id='raw-canary';
    container.style.cssText='position:fixed;z-index:9999;top:0;left:0;width:96px;height:64px;background:black;pointer-events:none';
    const base=document.createElement('canvas'), overlay=document.createElement('canvas');
    for(const c of [base,overlay]){c.width=96;c.height=64;c.style.cssText='position:absolute;inset:0;width:96px;height:64px';container.append(c)}
    document.body.append(container);
    const [kind,draw,close]=await renderer(base,()=>{},overlay,!gpu);
    const quads=new Uint8Array(2*STRIDE.quad), q=new DataView(quads.buffer);
    const H=0x3c00, A=0x3800;
    const paint=(d,o,c)=>c.forEach((v,i)=>d.setUint16(o+i*2,v,true));
    const coords=(d,o,values)=>values.forEach((v,i)=>d.setFloat32(o+i*4,v,true));
    const quad=(i,rect,flags,color)=>{
      const o=i*STRIDE.quad; coords(q,o+QUAD.rect,rect);coords(q,o+QUAD.clip,[0,0,96,64]);
      q.setUint32(o+QUAD.kind,QUAD_KIND.rect,true);q.setUint32(o+QUAD.flags,flags,true);paint(q,o+QUAD.fill,color);
    };
    quad(0,[0,0,96,64],0,[0,0,0,H]);
    quad(1,[32,0,32,32],256,[0,H,0,H]);
    const tris=new Uint8Array(22*STRIDE.tri), t=new DataView(tris.buffer);
    const tri=(i,rect,flags,clip,color)=>{
      const o=i*STRIDE.tri;coords(t,o,rect);[24,32,40].forEach(n=>paint(t,o+n,color));
      t.setUint32(o+48,clip,true);t.setUint32(o+52,flags,true);
    };
    tri(0,[0,32,32,32,0,64],QUAD_OVERLAY,NO_CLIP,[H,H,H,H]); // unsorted overlay first
    tri(1,[0,0,60,0,0,60],0,NO_CLIP,[0,0,H,H]);
    tri(2,[0,0,32,0,0,32],0,19,[H,H,0,H]); // clip table growth + rounded clip
    tri(3,[64,0,96,0,64,32],0,NO_CLIP,[0,0,A,A]);
    for(let i=4;i<22;i++)tri(i,[95,63,96,63,95,64],0,NO_CLIP,[H,0,0,H]); // triangle capacity growth
    const clips=new Uint8Array(20*STRIDE.clip),c=new DataView(clips.buffer);
    for(let i=0;i<20;i++)coords(c,i*STRIDE.clip,[0,0,12,12]);
    coords(c,19*STRIDE.clip+16,[6,6,6,6]); // 6pt radius
    const strokes=new Uint8Array(STRIDE.stroke), sv=new DataView(strokes.buffer);
    coords(sv,STROKE.ctrl,[15,8,31.5,8]);
    coords(sv,STROKE.endW,[48,8,2,33]);
    paint(sv,STROKE.arc,[0,H,0,0]);paint(sv,STROKE.ink,[0,H,H,H]);
    sv.setUint32(STROKE.meta,NO_CLIP,true);sv.setUint32(STROKE.meta+12,STROKE_KIND.line,true);
    const frame={quads,count:2,tris,triCount:22,clips,clipCount:20,strokes,strokeCount:1,
      controls:[],runs:[],focus:0n,bg:[0,0,0,1]};
    // Start small, then grow both planes while reusing same renderer.
    draw({...frame,triCount:1,clipCount:1},96,64,1);
    draw(frame,96,64,1);
    window.rawCanary={frame,draw,close:()=>{close();container.remove()},t};
    await new Promise(r=>requestAnimationFrame(()=>requestAnimationFrame(r)));
    return kind;
  },gpu);
  assert.equal(outcome,gpu?'WebGPU':'Canvas 2D');
  const pixels=await shotPixels(page,'#raw-canary',[[0,0],[6,6],[20,3],[36,4],[4,40],[70,5],[20,8],[36,8]]);
  console.log('raw',outcome,JSON.stringify(pixels));
  almost(pixels[0],[0,0,255],'rounded corner stays blue',15);
  almost(pixels[1],[255,255,0],'rounded clip filled');
  almost(pixels[2],[0,0,255],'base tri paints');
  almost(pixels[3],[0,255,0],'higher band quad paints over tri');
  almost(pixels[4],[255,255,255],'overlay tri paints');
  // The stock Canvas 2D host and linear/sRGB GPU may composite translucent ink differently.
  // Record exact bytes rather than conflate color encoding with missing alpha.
  almost(pixels[6],[0,255,255],'same-band stroke sits above tri');
  almost(pixels[7],[0,255,0],'higher-band quad sits above stroke');
  assert(pixels[5][2]>90&&pixels[5][2]<230&&pixels[5][0]<5&&pixels[5][1]<5,'partial alpha not composited');
  // Exercise the last native clip slot, not just a small ordinary clip.
  // The same larger wire table must reject an out-of-cap index and a 16-bit alias.
  await page.evaluate(()=>{
    const {frame,draw,t}=window.rawCanary;
    const clipStride=32, large=new Uint8Array(65537*clipStride);
    large.set(frame.clips);
    large.set(frame.clips.subarray(19*clipStride,20*clipStride),16383*clipStride);
    frame.clips=large;frame.clipCount=16384;t.setUint32(2*64+48,16383,true);
    draw(frame,96,64,1);
    frame.clipCount=65537;
  });
  almost((await shotPixels(page,'#raw-canary',[[6,6]]))[0],[255,255,0],'last admitted native clip');
  const rejected=await page.evaluate(gpu=>{
    const {frame,draw,t,close}=window.rawCanary;
    const cases=[
      ['gradient',()=>{t.setUint16(32,0,true)},()=>{t.setUint16(32,0x3c00,true)}],
      ['flag',()=>{t.setUint32(52,0x40,true)},()=>{t.setUint32(52,4,true)}],
      ...(!gpu?[['flag',()=>{t.setUint32(3*64+52,8,true)},()=>{t.setUint32(3*64+52,0,true)}]]:[]),
      ['clip',()=>{t.setUint32(48,65537,true)},()=>{t.setUint32(48,0xffffffff,true)}],
      ['clip',()=>{t.setUint32(48,16384,true)},()=>{t.setUint32(48,0xffffffff,true)}],
      ['clip',()=>{t.setUint32(48,65536,true)},()=>{t.setUint32(48,0xffffffff,true)}],
      ['vertex',()=>{t.setFloat32(0,NaN,true)},()=>{t.setFloat32(0,0,true)}],
      ['count',()=>{frame.triCount=23},()=>{frame.triCount=22}],
    ];
    const errors=cases.map(([name,alter,reset])=>{
      const before=[triangleWitness.submits,triangleWitness.canvasFills];
      alter();let err='';try{draw(frame,96,64,1)}catch(e){err=e.message}finally{reset()}
      return [name,err,before[0]===triangleWitness.submits&&before[1]===triangleWitness.canvasFills];
    });close();return errors;
  },gpu);
  for(const [name,error,unpainted] of rejected){assert(error.toLowerCase().includes(name),name+' did not refuse: '+error);assert(unpainted,name+' painted before refusal');}
}

// #228: two translucent all-sharp faces sharing an exact diagonal. GPU native
// rasterization must cover the interior once. Verify the bounded Canvas path
// approximation against its own expected alpha, including fractional geometry.
async function sharpEdgeCanary(page, gpu, dpr) {
  const result=await page.evaluate(async({gpu,dpr})=>{
    const {renderer}=await import('/render.js');
    const {STRIDE,QUAD,QUAD_KIND,NO_CLIP}=await import('/abi.js');
    const host=document.createElement('div');
    host.id='sharp-canary';
    host.style.cssText='position:fixed;z-index:9999;top:0;left:0;width:80px;height:64px;background:black';
    const c=document.createElement('canvas');c.width=Math.round(80*dpr);c.height=Math.round(64*dpr);c.style.cssText='width:80px;height:64px';
    host.append(c);document.body.append(host);
    const [kind,draw,close]=await renderer(c,()=>{},null,!gpu);
    const H=0x3c00,A=0x3800;
    const put=(d,o,arr)=>arr.forEach((v,i)=>d.setFloat32(o+i*4,v,true));
    const ink=(d,o,arr)=>arr.forEach((v,i)=>d.setUint16(o+i*2,v,true));
    const quads=new Uint8Array(STRIDE.quad),q=new DataView(quads.buffer);
    put(q,QUAD.rect,[0,0,80,64]);put(q,QUAD.clip,[0,0,80,64]);
    q.setUint32(QUAD.kind,QUAD_KIND.rect,true);ink(q,QUAD.fill,[0,0,0,H]);
    const tris=new Uint8Array(3*STRIDE.tri),t=new DataView(tris.buffer);
    const add=(i,xy,flags,color,clip=NO_CLIP)=>{
      const o=i*STRIDE.tri;put(t,o,xy);for(const k of [24,32,40])ink(t,o+k,color);
      t.setUint32(o+48,clip,true);t.setUint32(o+52,flags,true);
    };
    add(0,[8,8,56,8,8,56],0x38,[0,0,A,A],0);
    add(1,[56,8,56,56,8,56],0x38,[0,0,A,A],0);
    add(2,[62,8,78,8,62,24],0,[H,H,H,H]);
    const clips=new Uint8Array(STRIDE.clip),v=new DataView(clips.buffer);
    put(v,0,[12,12,40,40]); // admitted interior and independently clipped border
    const frame={quads,count:1,tris,triCount:3,clips,clipCount:1,strokes:new Uint8Array(),strokeCount:0,controls:[],runs:[],focus:0n};
    let err='';
    try {
      draw(frame,80,64,dpr);
      await new Promise(r=>requestAnimationFrame(()=>requestAnimationFrame(r)));
    } catch(e) {err=e.message}
    window.drawShiftedSharp=async()=>{
      // Exercise each legal partial combination on the native WGSL backend.
      // Translucent partial edges remain refused in Canvas 2D.
      if(gpu) {
        for(const flags of [8,16,32,24,40,48]) {
          t.setUint32(52,flags,true);draw(frame,80,64,dpr);
        }
        t.setUint32(52,0x38,true);
      }
      put(t,0,[8.23,8.31,56.77,8.31,8.23,50.62]);
      put(t,STRIDE.tri,[56.77,8.31,56.77,50.62,8.23,50.62]);
      draw(frame,80,64,dpr);
      await new Promise(r=>requestAnimationFrame(()=>requestAnimationFrame(r)));
    };
    window.drawOpaqueMixed=async()=>{
      // Exact shared diagonal, soft fractional outer edges. Same two
      // faces and clip/band order; opaque Canvas uses path rasterization.
      add(0,[8.23,8.31,56.77,8.31,8.23,50.62],16,[H,H,H,H]);
      add(1,[56.77,8.31,56.77,50.62,8.23,50.62],32,[H,H,H,H]);
      draw(frame,80,64,dpr);
      await new Promise(r=>requestAnimationFrame(()=>requestAnimationFrame(r)));
    };
    window.closeSharpCanary=()=>{close();host.remove()};
    return {kind,err};
  },{gpu,dpr});
  try {
    assert.equal(result.kind,gpu?'WebGPU':'Canvas 2D');
    assert.equal(result.err,'','all-sharp solid faces must be admitted');
    const blue=gpu&&!encodedComposition?188:128;
    const pixels=await shotPixels(page,'#sharp-canary',[[20,42],[20,43],[20,44],[28,35],[35,28],[43,20],[9,20],[64,10]]);
    for(const [i,p] of pixels.slice(0,6).entries())almost(p,[0,0,blue],'single coverage along shared diagonal '+i,4);
    almost(pixels[6],[0,0,0],'all-sharp clip excludes outside');
    almost(pixels[7],[255,255,255],'ordinary glyph retained alongside all-sharp faces');
    console.log('sharp',result.kind,dpr,JSON.stringify(pixels));
    await page.evaluate(()=>window.drawShiftedSharp());
    const grid=[];
    for(let y=14;y<48;y++)for(let x=14;x<50;x++)grid.push([x,y]);
    const shifted=await shotPixels(page,'#sharp-canary',grid);
    let maxDelta=0;
    for(const p of shifted)maxDelta=Math.max(maxDelta,Math.abs(p[2]-blue),p[0],p[1]);
    assert(maxDelta<=4,'shifted shared edge creates a gap or double-alpha stripe: '+maxDelta);
    console.log('sharp shifted',result.kind,dpr,'interior samples',grid.length,'max channel delta',maxDelta);
    await page.evaluate(()=>window.drawOpaqueMixed());
    const mixed=await shotPixels(page,'#sharp-canary',grid);
    // Opaque interiors agree. Native GPU owns sharp edges exactly; Canvas
    // fill approximation may differ at the shared seam but must remain visible.
    const interiorMin=Math.min(...mixed.map(p=>Math.min(...p.slice(0,3))));
    assert(interiorMin>=(gpu?251:180),'mixed-edge interior seam: '+interiorMin);
    const png=await page.locator('#sharp-canary').screenshot({scale:'device'});
    const edgePixels=await page.evaluate(async({png,dpr})=>{
      const b=await createImageBitmap(await (await fetch('data:image/png;base64,'+png)).blob());
      const c=new OffscreenCanvas(b.width,b.height), ctx=c.getContext('2d');
      ctx.drawImage(b,0,0);const data=ctx.getImageData(0,0,c.width,c.height).data;
      let aa=0;
      for(let y=Math.ceil(16*dpr);y<Math.floor(44*dpr);y++) {
        for(let x=Math.floor(7*dpr);x<Math.ceil(10*dpr);x++) {
          const v=data[(y*c.width+x)*4];if(v>0&&v<255)aa++;
        }
      }
      return aa;
    },{png:png.toString('base64'),dpr});
    assert(edgePixels>0,'mixed outer edges have no physical-pixel antialias coverage');
    console.log('opaque mixed',result.kind,dpr,'interior minimum',interiorMin,'edge AA pixels',edgePixels);
  } finally { await page.evaluate(()=>window.closeSharpCanary()) }
}

async function verifyDeviceLoss(browser, origin) {
  const context=await browser.newContext({viewport:{width:760,height:760},reducedMotion:'reduce'});
  const page=await context.newPage(), errors=[];
  page.on('pageerror',e=>errors.push(e.message));
  await witness(page,'gpu');
  try {
    await page.goto(origin);
    await page.getByRole('button',{name:'Count 0',exact:true}).waitFor();
    await page.waitForFunction(()=>triangleWitness.submits>0);
    await page.evaluate(()=>window.destroyFixtureDevice());
    await page.waitForFunction(()=>document.querySelector('#status')?.textContent==='Preview unavailable');
    assert.match(await page.locator('#error').textContent(),/Graphics device lost/);
    assert.equal(await page.evaluate(()=>triangleWitness.closes),1);
    await page.reload();
    const count=page.getByRole('button',{name:'Count 0',exact:true});
    await count.waitFor();
    assert.equal(await page.locator('#status').textContent(),'Blood / Wasm / WebGPU');
    const red=await page.evaluate(()=>triangleWitness.triangles.find(t=>t.ink[0]===0x3c00&&t.ink[1]===0&&t.ink[2]===0));
    const pt=[(red.rect[0]+red.rect[2]+red.rect[4])/3,(red.rect[1]+red.rect[3]+red.rect[5])/3];
    almost((await shotPixels(page,'#surface',[pt]))[0],[255,0,0],'reload repaints after device loss');
    const r=await count.boundingBox();await page.mouse.click(r.x+r.width/2,r.y+r.height/2);
    await page.getByRole('button',{name:'Count 1',exact:true}).waitFor();
    almost((await shotPixels(page,'#surface',[pt]))[0],[0,255,0],'fresh action after reload');
    assert.deepEqual(errors,[]);
    console.log('PASS GPU loss: explicit retirement, reload, fresh paint and input');
  }finally{await context.close()}
}

async function exercise(browser, origin, lane, dpr) {
  const context=await browser.newContext({viewport:{width:760,height:760},deviceScaleFactor:dpr,reducedMotion:'reduce'});
  const page=await context.newPage(), errors=[];
  page.on('pageerror',e=>errors.push(e.message));
  await witness(page,lane);
  try {
    const start=Date.now();
    await page.goto(origin);
    const count=page.getByRole('button',{name:'Count 0',exact:true});
    await count.waitFor({timeout:12000});
    await page.waitForFunction(()=>document.querySelector('#counter')?.textContent.includes('at rest'));
    const init=await page.evaluate(()=>triangleWitness);
    const status=await page.locator('#status').textContent();
    const gpu=lane==='gpu';
    assert.equal(status,'Blood / Wasm / '+(gpu?'WebGPU':'Canvas 2D'));
    if(gpu)assert.equal(init.adapter?.isFallbackAdapter,false);
    if(lane==='rejection')assert.equal(init.adapterAttempts,1);
    assert(init.triangles.length>=5,'native TriInst plane was empty');
    assert(init.triangles.some(t=>(t.flags&4)!==0&&t.clip!==0xffffffff),'native overlay/round clip absent');
    // Sample based on actual copied wire geometry, not an inferred DOM widget.
    const red=init.triangles.find(t=>t.ink[0]===0x3c00&&t.ink[1]===0&&t.ink[2]===0);
    const blue=init.triangles.find(t=>t.ink[2]===0x3800&&t.ink[3]===0x3800);
    const white=init.triangles.find(t=>t.ink[0]===0x3c00&&t.ink[1]===0x3c00&&t.ink[2]===0x3c00);
    const green=init.triangles.find(t=>(t.flags&4)!==0&&t.ink[1]===0x3c00&&t.ink[0]===0);
    assert(red&&blue&&white&&green,JSON.stringify(init.triangles));
    const centroid=t=>[(t.rect[0]+t.rect[2]+t.rect[4])/3,(t.rect[1]+t.rect[3]+t.rect[5])/3];
    const points=[centroid(red),centroid(blue),centroid(white),centroid(green),[green.rect[0]+1,green.rect[1]+1]];
    const pixels=await shotPixels(page,'#surface',points,capture&&path.join(capture,`${lane}-${dpr}.png`));
    console.log('first',lane,dpr,JSON.stringify({adapter:init.adapter,pixels,navToPixelReadMs:Date.now()-start,frames:init.frames,submits:init.submits,writeBytes:init.writeBytes,canvasFills:init.canvasFills,memoryBytes:init.memoryBytes,liveBufferBytes:init.liveBufferBytes}));
    almost(pixels[0],[255,0,0],'opaque red triangle');
    assert(pixels[1][2]>90&&pixels[1][2]<230&&pixels[1][0]<5&&pixels[1][1]<5,'native partial alpha not painted');
    almost(pixels[2],[255,255,255],'white glyph');
    almost(pixels[3],[0,255,0],'overlay green triangle');
    assert(pixels[4][1]<30,'rounded corner was not clipped');
    const before=await page.evaluate(()=>({frames:triangleWitness.frames,submits:triangleWitness.submits,canvasFills:triangleWitness.canvasFills}));
    await page.waitForTimeout(250);
    assert.deepEqual(await page.evaluate(()=>({frames:triangleWitness.frames,submits:triangleWitness.submits,canvasFills:triangleWitness.canvasFills})),before,'idle redraw or submit');
    const clickAt=Date.now(), r=await count.boundingBox();
    await page.mouse.click(r.x+r.width/2,r.y+r.height/2);
    const count1=page.getByRole('button',{name:'Count 1',exact:true}); await count1.waitFor();
    almost((await shotPixels(page,'#surface',[points[0]]))[0],[0,255,0],'fresh pointer action repaints');
    const pointerToPixelReadMs=Date.now()-clickAt;
    await count1.focus(); await page.keyboard.press('Space');
    const count2=page.getByRole('button',{name:'Count 2',exact:true});await count2.waitFor();
    assert.equal(await count2.evaluate(e=>e===document.activeElement),true,'stable focus identity');
    await page.setViewportSize({width:380,height:740});
    await page.waitForFunction(d=>{const c=document.querySelector('#back'),s=document.querySelector('#surface');return c.width===Math.round(s.clientWidth*d)},dpr);
    almost((await shotPixels(page,'#surface',[points[0]]))[0],[255,0,0],'resize retains paint');
    const r2=await count2.boundingBox();await page.mouse.click(r2.x+r2.width/2,r2.y+r2.height/2);
    await page.getByRole('button',{name:'Count 3',exact:true}).waitFor();
    if(dpr===1&&lane!=='rejection'&&!rawOnly)await rawCanary(page,gpu);
    if(lane!=='rejection'&&!rawOnly)await sharpEdgeCanary(page,gpu,dpr);
    const final=await page.evaluate(()=>({frames:triangleWitness.frames,submits:triangleWitness.submits,writes:triangleWitness.writes,writeBytes:triangleWitness.writeBytes,canvasFills:triangleWitness.canvasFills,memoryBytes:triangleWitness.memoryBytes,liveBufferBytes:triangleWitness.liveBufferBytes,peakBufferBytes:triangleWitness.peakBufferBytes}));
    await page.evaluate(()=>window.dispatchEvent(new PageTransitionEvent('pagehide',{persisted:false})));
    await page.waitForFunction(()=>triangleWitness.closes===1);
    if(gpu)assert((await page.evaluate(()=>triangleWitness.destroys))>=1,'graphics device not destroyed');
    assert.deepEqual(errors,[]);
    console.log('PASS',lane,dpr,JSON.stringify({...final,pointerToPixelReadMs,exerciseMs:Date.now()-clickAt}));
  }finally{await context.close()}
}
(async()=>{
  assert(fs.existsSync(path.join(site,'surface.wasm')),'compiled fixture missing');
  if(capture)fs.mkdirSync(capture,{recursive:true});
  await new Promise((r,j)=>{server.on('error',j);server.listen(0,'127.0.0.1',r)});
  let browser;
  try{
    browser=await chromium.launch({executablePath:process.env.CHROME,headless:true,args:['--disable-background-networking','--no-first-run']});
    const origin='http://127.0.0.1:'+server.address().port;
    const lanes=process.env.LANES?.split(',')||['gpu','canvas','rejection'];
    const dprs=process.env.DPRS?.split(',').map(Number)||[1,1.25,2];
    console.log('Chrome',await browser.version());
    for(const l of lanes)for(const dpr of (l==='rejection'?[1]:dprs))await exercise(browser,origin,l,dpr);
    if(lanes.includes('gpu'))await verifyDeviceLoss(browser,origin);
  }finally{await browser?.close();server.close()}
})().catch(e=>{console.error(e);process.exitCode=1});
