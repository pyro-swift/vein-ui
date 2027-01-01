const fs=require('node:fs'),path=require('node:path'),http=require('node:http');
const assert=require('node:assert/strict');
const {chromium}=require(process.env.PLAYWRIGHT_MODULE||'playwright-core');
const [site,mode]=process.argv.slice(2);
assert(['original','composite-keys','pointer-modifiers'].includes(mode));
const mime={html:'text/html',js:'text/javascript',wasm:'application/wasm'};
const server=http.createServer((req,res)=>{
  const name=req.url.slice(1)||'index.html';
  if(!/^[\w-]+\.\w+$/.test(name)||!fs.existsSync(path.join(site,name))){
    res.writeHead(404);return res.end();
  }
  res.setHeader('Content-Type',mime[name.split('.').pop()]||'text/plain');
  res.end(fs.readFileSync(path.join(site,name)));
});

async function main(){
  await new Promise(r=>server.listen(0,'127.0.0.1',r));
  const b=await chromium.launch({executablePath:process.env.CHROME,headless:true});
  try{
    for(const lane of ['WebGPU','Canvas 2D']){
      const p=await b.newPage({viewport:{width:380,height:460}});
      p.on('pageerror',e=>console.error(e.message));
      await p.addInitScript(lane=>{
        if(lane==='Canvas 2D' && navigator.gpu)navigator.gpu.requestAdapter=async()=>null;
        window.events=[];
        const instantiate=WebAssembly.instantiate.bind(WebAssembly);
        WebAssembly.instantiate=async(...args)=>{
          const result=await instantiate(...args);
          const e=(result.instance??result).exports;
          if(!e?.step_surface)return result;
          const exports={...e,step_surface(...a){
            if([3,4,5,7].includes(a[2]))window.events.push(a.slice(2,6));
            return e.step_surface(...a);
          },read_surface_text(...a){
            const n=e.read_surface_text(...a);
            if(n>0&&n<=a[2])window.label=new TextDecoder().decode(new Uint8Array(e.memory.buffer,a[1],n)).match(/Record \d+/)?.[0];
            return n;
          }};
          return result.instance?{module:result.module,instance:{exports}}:{exports};
        };
      },lane);
      await p.goto('http://127.0.0.1:'+server.address().port);
      await p.evaluate(()=>window.ready.then(()=>true));
      assert((await p.locator('#status').innerText()).includes(lane));
      await p.keyboard.press('Tab');
      await p.waitForTimeout(150);
      const keys=['ArrowDown','ArrowUp','Home','End','ArrowLeft','ArrowRight','Shift+ArrowDown'];
      const labels=[];
      for(const key of keys){
        await p.keyboard.press(key);
        await p.waitForTimeout(100);
        labels.push(await p.evaluate(()=>window.label));
      }
      const focus=await p.evaluate(()=>document.activeElement.dataset.id);
      assert(focus);
      const events=await p.evaluate(()=>window.events.splice(0));
      await p.mouse.move(80,45);
      await p.keyboard.down('Shift');
      await p.mouse.down();
      await p.keyboard.up('Shift');
      await p.keyboard.down('Alt');
      await p.mouse.move(81,46);
      await p.keyboard.up('Alt');
      await p.keyboard.down('Control');
      await p.mouse.up();
      await p.keyboard.up('Control');
      await p.waitForTimeout(200);
      const pointer=await p.evaluate(()=>window.events.filter(e=>e[0]>=3&&e[0]<=5));
      console.log(JSON.stringify({mode,lane,focus,labels,events,pointer}));
      assert.deepEqual(labels,mode==='original'?Array(7).fill('Record 0'):[1,2,3,4,5,6,6].map(n=>'Record '+n));
      assert.deepEqual(events.filter(e=>e[0]===7&&e[2]>=63232).map(e=>e[2]),
        mode==='original'?[]:[63233,63232,63273,63275,63234,63235]);
      const modified=mode==='pointer-modifiers';
      assert.deepEqual(pointer,[[3,0,1280,720],[4,modified?2:0,1280,720],[3,modified?4:0,1296,736],[5,modified?8:0,1296,736]]);
      await p.close();
    }
  }finally{await b.close()}
}
main().catch(e=>{console.error(e);process.exitCode=1}).finally(()=>server.close());
