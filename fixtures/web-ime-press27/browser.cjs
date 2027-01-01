const assert=require('node:assert/strict');
const path=require('node:path');
const fs=require('node:fs');
const crypto=require('node:crypto');
const {chromium}=require(process.env.PLAYWRIGHT_MODULE||'playwright-core');
const sites=path.resolve(process.argv[2]);
const negative=process.argv.includes('--negative');
const diagnose=process.argv.includes('--diagnose');
const revalidate=process.argv.includes('--revalidate');
const result=[];
function verify(site,lane) {
  const rows=fs.readFileSync(path.join(sites,lane+'.sha256'),'utf8').trim().split('\n');
  for(const line of rows){
    const [digest,file]=line.split(/\s+/);
    assert.equal(crypto.createHash('sha256').update(fs.readFileSync(path.join(site,file))).digest('hex'),digest,file);
  }
}
async function replay(browser,backend,lane,mode) {
  const site=path.join(sites,lane);
  verify(site,lane);
  const page=await browser.newPage({viewport:{width:700,height:420},reducedMotion:'reduce'});
  page.setDefaultTimeout(4000);
  const issues=[];page.on('pageerror',e=>issues.push(e.message));
  try{
    await page.route('**/*',r=>{
      const {origin,pathname}=new URL(r.request().url());
      if(origin!=='http://127.0.0.1')return r.abort();
      const file=pathname==='/'?'index.html':pathname.slice(1);
      if(!/^[-\w]+\.(html|js|wasm|wgsl|ttf)$/.test(file))return r.abort();
      return r.fulfill({path:path.join(site,file)});
    });
    await page.addInitScript(({backend,diagnose})=>{
      if(backend==='Canvas 2D'&&navigator.gpu)navigator.gpu.requestAdapter=async()=>null;
      window.receipt=[];window.edits=[];
      if(!diagnose)return;
      const sample=(phase,e)=>({phase,type:e.type,id:e.target.dataset?.id,label:e.target.ariaLabel,value:e.target.value,data:e.data,active:document.activeElement?.ariaLabel,composing:e.target.isComposing?.()});
      for(const type of ['compositionstart','compositionend','focusout','focusin','beforeinput','input']){
        document.addEventListener(type,e=>receipt.push(sample('capture',e)),true);
        document.addEventListener(type,e=>receipt.push(sample('bubble',e)));
      }
    },{backend,diagnose});
    const cdp=await page.context().newCDPSession(page);
    // Observation only: record the actual returned edit result and its target
    // before the unchanged host sends its next accepted frame.
    const host=fs.readFileSync(path.join(site,'host.js'),'utf8').split('\n');
    const edit=host.findIndex((line,i)=>line.includes('send()')&&host[i-1]?.includes('const ok = ui.edit('));
    assert(edit>0);
    if(diagnose){
      await cdp.send('Debugger.enable');
      await cdp.send('Debugger.setBreakpointByUrl',{url:'http://127.0.0.1/host.js',lineNumber:edit,condition:'(globalThis.edits.push({id:String(id),op,anchor,caret,text,basis:String(basis),ok}),false)'});
    }
    const scenario=['shifted','renamed'].includes(mode)?mode:'composed';
    await page.goto('http://127.0.0.1/?'+scenario+'=1'+(lane==='font'?'&font=1':''));
    await page.locator('#status').filter({hasText:backend}).waitFor({state:'attached'});
    const field=i=>page.getByRole('textbox',{name:'Entry '+i,exact:true});
    const button=name=>page.getByRole('button',{name,exact:true});
    const canvas=page.locator('#back');
    const settle=()=>page.evaluate(()=>new Promise(r=>requestAnimationFrame(()=>requestAnimationFrame(r))));
    async function click(loc,surface=true){
      const r=await loc.boundingBox(),c=await canvas.boundingBox();
      assert(r&&c&&r.width>0&&r.height>0);
      if(surface)assert(r.y>=c.y&&r.y+r.height<=c.y+c.height&&r.x>=c.x&&r.x+r.width<=c.x+c.width);
      await page.mouse.click(r.x+r.width/2,r.y+r.height/2);await settle();
    }
    const target=mode==='other-action'?0:3;
    const editor=field(target);
    await click(editor);
    const id=await editor.getAttribute('data-id');
    const focused=()=>editor.evaluate(e=>e===document.activeElement);
    assert(await focused());
    await cdp.send('Input.imeSetComposition',{text:'三',selectionStart:1,selectionEnd:1});
    assert.equal(await editor.inputValue(),'三');
    assert(await editor.evaluate(e=>e.isComposing()));
    if(mode==='shifted'||mode==='renamed'){
      const prior=await button('Append').boundingBox();
      await click(button('Append'));
      assert.equal(await field(4).count(),0,'stale press appended a record');
      assert.equal(await editor.inputValue(),'三');
      const next=button(mode==='renamed'?'Confirm':'Append'),changed=await next.boundingBox();
      if(mode==='shifted')assert(changed.y!==prior.y,'fixture did not move action');
      else assert.equal(await button('Append').count(),0,'fixture did not rename target');
      await click(next);
      assert.equal(await field(4).inputValue(),'');
      assert(await field(4).evaluate(e=>e===document.activeElement));
    }
    if(mode==='append')await click(button('Append'));
    if(mode==='editor')await click(field(2));
    if(mode==='blur')await click(page.locator('#after'),false);
    if(mode==='commit'){
      await cdp.send('Input.insertText',{text:'三'});await settle();
      assert.equal(await editor.inputValue(),'三');await click(button('Append'));
    }
    if(mode==='cancel'){
      await cdp.send('Input.imeSetComposition',{text:'',selectionStart:0,selectionEnd:0});await settle();
      assert.equal(await editor.inputValue(),'');await click(button('Append'));
    }
    if(mode==='same'){
      await click(editor);
      assert(await focused());
      if(await editor.evaluate(e=>e.isComposing()))await cdp.send('Input.insertText',{text:'三'});
      await settle();
      assert(await focused());
    }
    if(mode==='other-action')await click(button('Remove 3'));
    if(mode==='retire'){
      await click(button('Remove 3'));
      assert.equal(await field(3).count(),0);
      assert.equal(await page.locator('#access input').count(),3);
      await click(button('Append'));
      assert.equal(await field(3).inputValue(),'');
    }
    const snap=await page.evaluate(()=>({edits,receipt,fields:[...document.querySelectorAll('#access input')].map(e=>({id:e.dataset.id,label:e.ariaLabel,value:e.value,focused:e===document.activeElement,marked:e.isComposing?.()}))}));
    const original=snap.fields.find(e=>e.id===id);
    const commits=snap.edits.filter(e=>e.id===BigInt('0x'+id).toString()&&e.text==='三');
    result.push({backend,lane,mode,original,commits,...snap});
    const expectText=negative&&['append','editor','other-action'].includes(mode)?'':mode==='cancel'||mode==='retire'?'':'三';
    assert.equal(original?.value,expectText,JSON.stringify({mode,original,commits}));
    if(mode!=='retire')assert.equal(snap.fields.filter(e=>e.value==='三').length,expectText==='三'?1:0);
    assert.equal(original?.marked,false);
    if(mode==='append'||mode==='commit'||mode==='cancel'){
      assert.equal(await field(4).inputValue(),'');
      assert(await field(4).evaluate(e=>e===document.activeElement));
    }
    if(mode==='editor')assert(await field(2).evaluate(e=>e===document.activeElement));
    if(mode==='other-action')assert.equal(await field(3).count(),0);
    if(mode==='blur')assert(await page.locator('#after').evaluate(e=>e===document.activeElement));
    if(diagnose&&!negative&&mode!=='cancel'&&mode!=='retire')assert.deepEqual(commits.map(c=>c.ok),[true],JSON.stringify(commits));
    if(diagnose&&mode==='cancel')assert.equal(commits.length,0);
    assert.deepEqual(issues,[]);
    console.log('PASS',backend,lane,mode,JSON.stringify({original,commits}));
    await cdp.detach();
  } finally{await page.close()}
}
(async()=>{
  const browser=await chromium.launch({executablePath:process.env.CHROME,headless:true,args:['--enable-gpu','--use-angle=metal']});
  try{
    let failed=0;
    for(const backend of ['Canvas 2D','WebGPU'])for(const lane of negative||diagnose?['ordinary']:['ordinary','font'])
      for(const mode of diagnose?['append','cancel','retire']:revalidate?['append','editor','blur','commit','cancel','same','other-action','retire','shifted','renamed']:['append','editor','blur','commit','cancel','same','other-action','retire']){
        try{await replay(browser,backend,lane,mode)}
        catch(e){console.error('FAIL',backend,lane,mode,e.message);failed++}
      }
    if(failed)process.exitCode=1;
  }finally{await browser.close();if(process.env.PROOF_JSON)fs.writeFileSync(process.env.PROOF_JSON,JSON.stringify(result,null,2))}
})().catch(e=>{console.error(e);process.exitCode=1})
