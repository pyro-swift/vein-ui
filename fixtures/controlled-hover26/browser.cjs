const fs=require('node:fs'),path=require('node:path'),http=require('node:http');
const assert=require('node:assert/strict');
const {chromium}=require(process.env.PLAYWRIGHT_MODULE||'playwright-core');
const [site,mode]=process.argv.slice(2);
assert(['control','hover'].includes(mode));
const mime={html:'text/html',js:'text/javascript',wasm:'application/wasm'};
const server=http.createServer((req,res)=>{
  const name=req.url.slice(1)||'index.html';
  if(!/^[\w-]+\.\w+$/.test(name)||!fs.existsSync(path.join(site,name))){
    res.writeHead(404);return res.end();
  }
  res.setHeader('Content-Type',mime[name.split('.').pop()]||'text/plain');
  res.end(fs.readFileSync(path.join(site,name)));
});

async function sample(p){
  const png=(await p.screenshot()).toString('base64');
  return p.evaluate(async png=>{
    const image=await createImageBitmap(await (await fetch('data:image/png;base64,'+png)).blob());
    const ctx=new OffscreenCanvas(image.width,image.height).getContext('2d');
    ctx.drawImage(image,0,0);
    const rgb=y=>[...ctx.getImageData(Math.floor(165*devicePixelRatio),Math.floor((y+12)*devicePixelRatio),1,1).data].slice(0,3);
    return {first:rgb(0),second:rgb(40),labels:window.labelsSeen,moves:window.moves};
  },png);
}

async function main(){
  await new Promise(r=>server.listen(0,'127.0.0.1',r));
  const b=await chromium.launch({executablePath:process.env.CHROME,headless:true});
  try{
    for(const lane of ['WebGPU','Canvas 2D'])for(const dpr of [1,1.25,2]){
      const p=await b.newPage({viewport:{width:380,height:460},deviceScaleFactor:dpr});
      p.on('pageerror',e=>console.error(e.message));
      await p.addInitScript(lane=>{
        if(lane==='Canvas 2D' && navigator.gpu)navigator.gpu.requestAdapter=async()=>null;
        window.moves=0;
        addEventListener('pointermove',()=>window.moves++,true);
        const instantiate=WebAssembly.instantiate.bind(WebAssembly);
        WebAssembly.instantiate=async(...args)=>{
          const result=await instantiate(...args);
          const e=(result.instance??result).exports;
          if(!e?.step_surface)return result;
          const exports={...e,read_surface_text(...a){
            const n=e.read_surface_text(...a);
            if(n>0&&n<=a[2])window.labelsSeen=new TextDecoder().decode(new Uint8Array(e.memory.buffer,a[1],n)).match(/Row \d+ clicks \d+/g);
            return n;
          }};
          return result.instance?{module:result.module,instance:{exports}}:{exports};
        };
      },lane);
      await p.goto('http://127.0.0.1:'+server.address().port);
      await p.evaluate(()=>window.ready.then(()=>true));
      assert((await p.locator('#status').innerText()).includes(lane));
      await p.mouse.move(165,60);
      await p.waitForTimeout(300);
      const box=await p.locator('#surface').boundingBox();
      assert.equal(box.y,0);
      assert.equal(box.x,0);
      const before=await sample(p);
      const steps=[];
      for(const delta of [40,40,-40]){
        await p.mouse.wheel(0,delta);
        await p.waitForTimeout(350);
        steps.push(await sample(p));
      }
      console.log(JSON.stringify({mode,lane,dpr,before,steps}));
      assert(before.moves>0 && before.first.every(v=>v>245) && before.second.every(v=>v<130));
      assert.deepEqual(before.labels,['Row 0 clicks 0','Row 1 clicks 0']);
      for(const [i,state] of steps.entries()){
        assert.deepEqual(state.labels,i===2?before.labels:['Row 1 clicks 0','Row 2 clicks 0']);
        const stale=mode==='control' && i===0;
        assert.deepEqual(state.first,stale?before.second:before.first);
        assert.deepEqual(state.second,(stale || (mode==='control' && i===2))?before.first:before.second);
        assert.equal(state.moves,before.moves);
      }
      await p.close();
    }
  }finally{await b.close()}
}
main().catch(e=>{console.error(e);process.exitCode=1}).finally(()=>server.close());
