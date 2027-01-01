const assert=require('node:assert/strict');
const path=require('node:path');
const {chromium}=require(process.env.PLAYWRIGHT_MODULE||'playwright-core');
const site=path.resolve(process.argv[2]),registered=process.argv.includes('--font');
const base=(page)=>page.getByRole('button',{name:/^Base \d+ D\d+ C\d+ X\d+ P\d+ U\d+$/});
const field=(page)=>page.getByLabel('Ordinary editor',{exact:true});
const panel=(page)=>page.getByRole('button',{name:/^Panel action \d+$/});
const child=(page)=>page.getByRole('button',{name:'Child action',exact:true});
const label=(b,d,c=0,x=0,p=0,u=0)=>`Base ${b} D${d} C${c} X${x} P${p} U${u}`;
async function click(page,loc){
  const r=await loc.boundingBox(),canvas=await page.locator('#back').boundingBox();
  assert(r&&canvas&&r.width>0&&r.height>0&&r.x>=canvas.x&&r.y>=canvas.y&&r.x+r.width<=canvas.x+canvas.width&&r.y+r.height<=canvas.y+canvas.height);
  await page.mouse.click(r.x+r.width/2,r.y+r.height/2);
}
async function setup(browser,backend,mode){
  const page=await browser.newPage({viewport:{width:480,height:375},deviceScaleFactor:1,reducedMotion:'reduce'});
  page.setDefaultTimeout(4000);const errors=[],fonts=[];page.on('pageerror',e=>errors.push(e.message));
  await page.route('**/*',route=>{const {origin,pathname}=new URL(route.request().url());if(origin!=='http://127.0.0.1')return route.abort();if(pathname==='/')return route.fulfill({path:path.join(site,'index.html')});if(!/^\/[\w-]+\.(js|wasm|wgsl|ttf)$/.test(pathname))return route.abort();if(pathname.endsWith('.ttf'))fonts.push(pathname);return route.fulfill({path:path.join(site,pathname)});});
  await page.addInitScript(backend=>{if(backend==='Canvas 2D'&&navigator.gpu)navigator.gpu.requestAdapter=async()=>null;},backend);
  await page.goto('http://127.0.0.1/?mode='+mode+(registered?'&font=1':''));
  await page.evaluate(async()=>{await ready});await page.waitForFunction(b=>document.querySelector('#status').textContent==='Blood / Wasm / '+b,backend);
  assert.deepEqual(fonts,registered?['/Figtree.ttf']:[]);
  await base(page).waitFor();await panel(page).waitFor();assert.equal(await base(page).getAttribute('aria-label'),label(0,0));
  return {page,errors};
}
async function expectLabel(page,b,d,c=0,x=0,p=0,u=0){await page.getByRole('button',{name:label(b,d,c,x,p,u),exact:true}).waitFor();}
async function focusField(page){await click(page,field(page));await page.waitForFunction(()=>document.activeElement?.getAttribute('aria-label')==='Ordinary editor');assert.equal(await panel(page).count(),1);}
async function normal(browser,backend){
  const {page,errors}=await setup(browser,backend,0);
  try{
    await focusField(page);await page.keyboard.insertText('x');assert((await field(page).inputValue()).includes('x'));
    await click(page,base(page));await expectLabel(page,0,1);await panel(page).waitFor({state:'detached'});
    assert.equal(await field(page).evaluate(e=>e===document.activeElement),true);assert((await field(page).inputValue()).includes('x'));
    await click(page,base(page));await expectLabel(page,1,1);assert.deepEqual(errors,[]);
    console.log('PASS',backend,'ordinary field, first outside gesture consumed, fresh next gesture delivered');
  }finally{await page.close();}
}
async function controls(browser,backend){
  for(const [mode,name] of [[1,'outside disabled'],[2,'no scoped binding']]){
    const {page,errors}=await setup(browser,backend,mode);
    try {await click(page,base(page));await expectLabel(page,1,0);assert.equal(await panel(page).count(),1);assert.deepEqual(errors,[]);console.log('PASS',backend,name);} finally{await page.close();}
  }
}
async function nested(browser,backend){
 const {page,errors}=await setup(browser,backend,3);
 try {
  await child(page).waitFor();await click(page,panel(page));await expectLabel(page,0,0,0,0,1);assert.equal(await child(page).count(),1);
  await click(page,base(page));await expectLabel(page,0,0,1,0,1);await child(page).waitFor({state:'detached'});assert.equal(await panel(page).count(),1);
  await click(page,base(page));await expectLabel(page,0,1,1,0,1);await panel(page).waitFor({state:'detached'});
  await click(page,base(page));await expectLabel(page,1,1,1,0,1);assert.deepEqual(errors,[]);console.log('PASS',backend,'nested actual anchor and topmost dismiss');
 } finally{await page.close();}
}
async function ime(browser,backend){
  const {page,errors}=await setup(browser,backend,0);
  try{
    await focusField(page);const q=await field(page).inputValue(),cdp=await page.context().newCDPSession(page);
    await cdp.send('Input.imeSetComposition',{text:'仮',selectionStart:1,selectionEnd:1});await page.waitForFunction(()=>document.activeElement?.value?.includes('仮'));
    await page.keyboard.press('Escape');await expectLabel(page,0,0);assert.equal(await panel(page).count(),1);
    await cdp.send('Input.imeSetComposition',{text:'',selectionStart:0,selectionEnd:0});await page.waitForFunction(q=>document.activeElement?.value===q,q);
    await page.keyboard.press('Escape');await expectLabel(page,0,1);await panel(page).waitFor({state:'detached'});assert.equal(await field(page).inputValue(),q);assert.equal(await field(page).evaluate(e=>e===document.activeElement),true);
    await cdp.detach();assert.deepEqual(errors,[]);console.log('PASS',backend,'actual marked input, composition boundary and scoped Escape');
  }finally{await page.close();}
}
(async()=>{const browser=await chromium.launch({executablePath:process.env.CHROME,headless:true,args:['--enable-gpu',...(process.platform==='darwin'?['--use-angle=metal']:[])]});try{for(const backend of ['Canvas 2D','WebGPU']){await normal(browser,backend);await controls(browser,backend);await nested(browser,backend);await ime(browser,backend);}}finally{await browser.close();}})().catch(e=>{console.error(e);process.exitCode=1});
