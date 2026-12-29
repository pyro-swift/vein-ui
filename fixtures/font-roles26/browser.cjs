const fs=require('node:fs'),path=require('node:path'),http=require('node:http'),assert=require('node:assert/strict');
const {chromium}=require(process.env.PLAYWRIGHT_MODULE || 'playwright-core');
const site=path.resolve(process.argv[2]), out=path.resolve(process.argv[3]); fs.mkdirSync(out,{recursive:true}); let delays=0;
const mime={html:'text/html',js:'text/javascript',wasm:'application/wasm',ttf:'font/ttf'};
const server=http.createServer((req,res)=>{const n=new URL(req.url,'http://localhost').pathname.slice(1)||'index.html';if(!/^[a-zA-Z0-9_.-]+$/.test(n)||!fs.existsSync(path.join(site,n))){res.writeHead(n==='favicon.ico'?204:404);return res.end()}
 const send=()=>{res.setHeader('Content-Type',mime[n.split('.').at(-1)]||'text/plain');res.end(fs.readFileSync(path.join(site,n)))};
 if(n==='InterVariable.ttf'&&delays++===0)setTimeout(send,600);else send();
});
(async()=>{await new Promise(r=>server.listen(0,'127.0.0.1',r));const origin='http://127.0.0.1:'+server.address().port;
const b=await chromium.launch({executablePath:process.env.CHROME,headless:true,args:['--disable-background-networking','--no-first-run']});
try{
 for(const lane of ['gpu','canvas'])for(const dpr of [1,1.25,2]){
  delays=0;const p=await b.newPage({viewport:{width:380,height:460},deviceScaleFactor:dpr});await p.addInitScript(lane=>{
   if(lane==='canvas'&&navigator.gpu)navigator.gpu.requestAdapter=async()=>null;
   window.fontPaints=[];window.frames=0;const fill=CanvasRenderingContext2D.prototype.fillText;
   CanvasRenderingContext2D.prototype.fillText=function(text,...a){window.fontPaints.push([text,this.font]);return fill.call(this,text,...a)};
   const inst=WebAssembly.instantiate.bind(WebAssembly);
   WebAssembly.instantiate=async(...a)=>{const r=await inst(...a),e=(r.instance??r)?.exports;if(!e?.step_surface)return r;
    window.mem=e.memory;window.planes={};const ex={...e,step_surface:(...x)=>{window.frames++;return e.step_surface(...x)}};
    for(const name of ['runs','text','clips'])ex['read_surface_'+name]=(...x)=>{const count=e['read_surface_'+name](...x);if(count<=x[2])window.planes[name]={ptr:x[1],count};return count};
    return r.instance?{module:r.module,instance:{exports:ex}}:{exports:ex}
   };
  },lane);
  await p.goto(origin,{waitUntil:'domcontentloaded'});await p.waitForTimeout(100);
  assert.equal(await p.evaluate(()=>frames),0,'render before complete font set');
  await p.waitForFunction(lane=>document.querySelector('#status').textContent.includes(lane==='gpu'?'WebGPU':'Canvas 2D'),lane);
  const measure=()=>p.evaluate(async()=>{
   const {readRuns,registeredTextExtent}=await import('/render.js');const {STRIDE}=await import('/abi.js');const a=planes, m=mem.buffer;
   const clips=a.clips?new Uint8Array(m,a.clips.ptr,a.clips.count*STRIDE.clip):null;
   const r=readRuns(m,a.runs.ptr,a.runs.count,a.text.ptr,a.text.count,clips,a.clips?.count??0);
   const ctx=document.createElement('canvas').getContext('2d');
   return r.map(x=>{const paint=fontPaints.filter(y=>y[0]===x.text);const expected=x.face===17?paint.find(y=>y[1].startsWith('500')):paint.find(y=>y[1].startsWith('400'));ctx.font=expected?.[1]||paint[0]?.[1];const ms=ctx.measureText(x.text);return {face:x.face,text:x.text,x:x.x,box:x.w,advance:ms.width,extent:x.face>=16?registeredTextExtent(ctx,x.text).width:ms.width,font:ctx.font,inkLeft:ms.actualBoundingBoxLeft,inkRight:ms.actualBoundingBoxRight}});
  });
  const first=await measure();console.log(lane,dpr,JSON.stringify(first));
  const regular=first.find(r=>r.face===16&&r.text==='MmmmW'), medium=first.find(r=>r.face===17), numeric=first.find(r=>r.face===19),code=first.find(r=>r.face===18);
  assert(regular.font.includes('BloodFace')&&medium.font.startsWith('500')&&medium.advance!==regular.advance);
  assert(code.font.includes('BloodFace')); assert(numeric.font.includes('BloodFace'));
  for(const a of [regular,medium,numeric,code,first.find(r=>r.text==='jÅ'),first.find(r=>r.text==='Latin 中文 👩‍💻')])assert(Math.abs(a.box-a.extent)<0.02,JSON.stringify(a));
  const tight=first.find(r=>r.text==='jÅ'), neighbor=first.find(r=>r.text==='Next');
  assert(tight.x+tight.box<=neighbor.x, 'allocated ink overlaps adjacent label');
  const overhang=await p.evaluate(async dpr=>{
    const {labels,registeredTextExtent}=await import('/render.js');
    const source=fontPaints.find(p=>p[0]==='jÅ')[1];
    const make=()=>{const canvas=document.createElement('canvas');canvas.width=Math.round(320*dpr);canvas.height=Math.round(48*dpr);return canvas.getContext('2d')};
    const result=[];
    for(const text of ['jÅ','Latin 中文 👩‍💻']){
      const probe=make();probe.font=source;const t=probe.measureText(text),width=Math.fround(registeredTextExtent(probe,text).width);
      const run={text,face:16,font:source,size:18,x:20,y:4,w:width,h:32,align:0,ink:'#000',bounds:[0,0,0,0]};
      function pixels(w){const ctx=make();labels(ctx,[{...run,w}],320,48,dpr);return ctx.getImageData(0,0,ctx.canvas.width,ctx.canvas.height).data}
      const tight=pixels(width),wide=pixels(width+24),clipped=pixels(width/2);
      let lost=0,changed=0,forced=0,covered=0,neighbor=0;
      for(let i=3;i<tight.length;i+=4){if(wide[i]>0)covered++;if(wide[i]>tight[i])lost++;if(wide[i]!==tight[i])changed++;if(wide[i]>clipped[i])forced++;}
      for(let y=0;y<Math.round(48*dpr);y++)for(let x=Math.ceil((20+width)*dpr);x<Math.round(320*dpr);x++)if(tight[(y*Math.round(320*dpr)+x)*4+3]>0)neighbor++;
      result.push({text,width,neighbor,inkLeft:t.actualBoundingBoxLeft,inkRight:t.actualBoundingBoxRight,covered,lost,changed,forced});
    }
    return result;
  },dpr);
  assert(overhang.every(r=>r.covered>0&&r.lost===0&&r.changed===0&&r.forced>0&&r.neighbor===0),JSON.stringify(overhang));
  console.log('INK',lane,dpr,JSON.stringify(overhang));
  // Independently position the alphabetic baseline from the same metrics used
  // by layout. Compare the actual painter against unclipped browser ink; a
  // smaller fixed box remains authoritative rather than expanding the clip.
  const vertical=await p.evaluate(async dpr=>{
    const {labels}=await import('/render.js');
    const font=fontPaints.find(p=>p[0]==='MmmmW'&&p[1].startsWith('500'))[1].replace('18px','13px');
    const make=()=>{const c=document.createElement('canvas');c.width=Math.round(320*dpr);c.height=Math.round(100*dpr);return c.getContext('2d')};
    const results=[];
    for(const [text,y,height,scaleY,undersized,ancestor=false] of [
      ['jÅ / 1I0l',25,16,1,false], ['MmmmW',25,16,1,false],
      ['Latin 中文 👩‍💻',25,32,1,false], ['jÅ / 1I0l',25,24,1.25,false],
      ['jÅ / 1I0l',25,6,1,true], ['jÅ / 1I0l',25,16,1,true,true],
    ]) {
      const ref=make();ref.setTransform(dpr,0,0,dpr,0,0);ref.font=font;ref.textAlign='left';ref.textBaseline='alphabetic';
      const m=ref.measureText(text);
      const cy=y+(height+(m.fontBoundingBoxAscent-m.fontBoundingBoxDescent)*scaleY)/2;
      const x=20,w=240;ref.fillStyle='#000';
      const left=Math.max(0,Math.ceil(m.actualBoundingBoxLeft));
      if(scaleY===1)ref.fillText(text,x+left,cy);
      else {ref.translate(0,cy);ref.scale(1,scaleY);ref.fillText(text,x+left,0)}
      const bounds=ancestor?[x,y+5,w,6]:[0,0,0,0];
      const got=make();labels(got,[{text,font,face:17,size:13,x,y,w,h:height,align:0,ink:'#000',bounds,scaleY}],320,100,dpr);
      const a=ref.getImageData(0,0,ref.canvas.width,ref.canvas.height).data,b=got.getImageData(0,0,got.canvas.width,got.canvas.height).data;
      let lit=0,strong=0,missingStrong=0,missing=0,outs=0,fringe=0,interiorLoss=0,gained=0;
      for(let i=3;i<a.length;i+=4){
        const px=((i-3)/4)%ref.canvas.width,py=Math.floor((i-3)/4/ref.canvas.width);
        const clipY=ancestor?y+5:y,clipH=ancestor?6:height;
        if(a[i])lit++;
        if(a[i]>=160){strong++;if(!b[i])missingStrong++}
        if(a[i]>b[i]){missing++;fringe+=a[i]-b[i];if(py>Math.floor(clipY*dpr)&&py<Math.ceil((clipY+clipH)*dpr)-1)interiorLoss++}
        if(b[i]>a[i])gained++;
        if(b[i]&&(px<Math.floor(x*dpr)||px>=Math.ceil((x+w)*dpr)||py<Math.floor(clipY*dpr)||py>=Math.ceil((clipY+clipH)*dpr)))outs++;
      }
      results.push({text,height,scaleY,undersized,ancestor,lit,strong,missingStrong,missing,fringe,outs,interiorLoss,gained,ascent:m.fontBoundingBoxAscent,descent:m.fontBoundingBoxDescent,inkA:m.actualBoundingBoxAscent,inkD:m.actualBoundingBoxDescent,cy});
    }
    return results;
  },dpr);
  console.log('BASELINE',lane,dpr,JSON.stringify(vertical));
  for(const r of vertical){
    assert(r.lit>0&&r.strong>0&&r.outs===0,JSON.stringify(r));
    if(r.undersized)assert(r.missingStrong>0,JSON.stringify(r));
    else {
      assert.equal(r.missingStrong,0,JSON.stringify(r));
      // At the exact 16-point line box, hinted antialias fringe can exceed the
      // measured ink by one backing pixel. Larger allocations must be exact.
      if(r.height!==16||!r.text.startsWith('jÅ'))assert.equal(r.missing,0,JSON.stringify(r));
      else assert(r.interiorLoss===0&&r.missing<=7&&r.fringe<=103,JSON.stringify(r));
      assert.equal(r.gained,0,JSON.stringify(r));
    }
  }
  await p.screenshot({path:path.join(out,'font233-'+lane+'-'+dpr+'.png')});
  const button=p.locator('#surface').getByLabel('jÅ',{exact:true});await button.waitFor();
  await p.keyboard.press('Tab');await button.focus();
  // Engine-owned focus suppresses the CSS fallback; verify the actual host
  // fallback in isolation as well, even if this scene emits a focus shape.
  const focus=await button.evaluate(el=>{
    const parent=el.parentElement, previous=parent.classList.contains('no-shapes');parent.classList.add('no-shapes');
    try {const s=getComputedStyle(el);return {visible:el.matches(':focus-visible'),style:s.outlineStyle,offset:s.outlineOffset,width:s.outlineWidth}}
    finally {if(!previous)parent.classList.remove('no-shapes')}
  });
  assert(focus.visible&&focus.style==='solid'&&focus.offset==='-1px'&&parseFloat(focus.width)>0,JSON.stringify(focus));
  const br=await button.boundingBox();await p.mouse.click(br.x+br.width/2,br.y+br.height/2);
  await p.waitForFunction(()=>fontPaints.some(x=>x[0]==='88.88%'));
  const second=(await measure()).find(r=>r.face===19);
  assert.equal(second.box,numeric.box);assert.equal(second.advance,numeric.advance);
  assert.equal(await p.evaluate(()=>[...document.fonts].filter(f=>f.family.includes('BloodFace')).length),2);
  await p.evaluate(async()=>{ const close=await window.ready; close(); });
  assert.equal(await p.evaluate(()=>[...document.fonts].filter(f=>f.family.includes('BloodFace')).length),0);
  await p.close();
 }
 const failed=await b.newPage();await failed.goto(origin+'?fail');await failed.waitForFunction(()=>document.querySelector('#status').textContent==='Font failure');
 const result=await failed.evaluate(()=>({failure:window.failure,owned:[...document.fonts].filter(f=>f.family.includes('BloodFace')).length}));
 assert.equal(result.owned,0);assert(result.failure.includes('Web font load failed'));console.log('PASS delayed all-or-nothing and failed font profile',result);
}finally{await b.close();server.close()}})().catch(e=>{console.error(e);process.exitCode=1;server.close()});
