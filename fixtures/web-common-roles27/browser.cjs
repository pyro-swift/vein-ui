const assert = require('node:assert/strict')
const path = require('node:path')
const {chromium} = require(process.env.PLAYWRIGHT_MODULE || 'playwright-core')
const root = path.resolve(process.argv[2])
const near = (a,b) => assert.ok(Math.abs(a-b)<.03, JSON.stringify({a,b}))

async function setup(browser,backend,profile,width,scroll=false) {
  const page=await browser.newPage({viewport:{width,height:580},deviceScaleFactor:1,reducedMotion:'reduce'})
  page.setDefaultTimeout(5000)
  const site=path.join(root,profile), registered=profile==='font', requests=[], errors=[]
  page.on('pageerror',e=>errors.push(e.message))
  await page.route('**/*',route=>{
    const {origin,pathname}=new URL(route.request().url())
    if(origin!=='http://127.0.0.1')return route.abort()
    if(pathname==='/')return route.fulfill({path:path.join(site,'index.html')})
    if(!/^\/[\w-]+\.(js|wasm|wgsl|ttf)$/.test(pathname))return route.abort()
    if(pathname.endsWith('.ttf'))requests.push(pathname)
    return route.fulfill({path:path.join(site,pathname)})
  })
  await page.addInitScript(backend=>{
    if(backend==='Canvas 2D' && navigator.gpu)navigator.gpu.requestAdapter=async()=>null
    const proto=CanvasRenderingContext2D.prototype, paint=proto.fillText
    window.overviewFonts=[]
    proto.fillText=function(text,...args){
      if(text==='Overview')overviewFonts.push(this.font)
      return paint.call(this,text,...args)
    }
  },backend)
  const query=new URLSearchParams()
  if(registered)query.set('font','1')
  if(scroll)query.set('scroll','1')
  await page.goto('http://127.0.0.1/?'+query.toString(),{waitUntil:'domcontentloaded'})
  await page.evaluate(async()=>{await ready})
  await page.waitForFunction(b=>document.querySelector('#status').textContent==='Blood / Wasm / '+b,backend)
  assert.deepEqual(requests,registered?['/Figtree.ttf']:[])
  return {page,errors,registered}
}

const active = (page,name)=>page.waitForFunction(n=>document.activeElement?.ariaLabel===n,name)
async function click(page,locator) {
  await locator.waitFor()
  const r=await locator.boundingBox()
  await page.mouse.click(r.x+r.width/2,r.y+r.height/2)
}
async function descriptions(field) {
  return field.evaluate(el=>(el.getAttribute('aria-describedby')||'').split(/\s+/).filter(Boolean)
    .map(id=>document.getElementById(id)?.textContent))
}

async function roles(browser,backend,profile,width) {
  const {page,errors,registered}=await setup(browser,backend,profile,width)
  try {
    const current=await page.evaluate(async registered=>{
      const render=await import('./render.js')
      const fonts=[...new Set(overviewFonts)]
      if(fonts.length!==1)throw Error('expected one actual overview paint font')
      const ctx=document.createElement('canvas').getContext('2d')
      ctx.font=fonts[0]
      const reference=(registered?render.registeredTextExtent(ctx,'Overview'):ctx.measureText('Overview')).width+24
      return {font:fonts[0],reference,loaded:[...document.fonts].filter(f=>f.status==='loaded').map(f=>f.family),
        widths:[...document.querySelectorAll('#access button[aria-label=Overview]')].map(b=>parseFloat(b.style.width))}
    },registered)
    assert.equal(current.widths.length,2)
    near(current.widths[0],current.reference);near(current.widths[1],current.reference)
    assert.equal(current.font.includes('BloodFace'),registered)
    assert.equal(current.loaded.some(f=>f.includes('BloodFace')),registered)
    if(registered)assert.ok(current.font.startsWith('500 13px'),current.font)
    const field=page.getByRole('textbox',{name:'Address',exact:true})
    assert.equal(await field.getAttribute('aria-required'),'true')
    assert.equal(await field.getAttribute('aria-invalid'),'true')
    assert.deepEqual(await descriptions(field),['Street and number','Missing number'])
    await click(page,field)
    await page.keyboard.insertText('a')
    await page.waitForFunction(()=>document.activeElement?.value==='a'&&!document.activeElement?.hasAttribute('aria-invalid'))
    assert.deepEqual(await descriptions(field),['Street and number','Region found'])
    assert.equal(await field.getAttribute('aria-required'),'true')
    assert.equal(await field.inputValue(),'a')
    const choose=page.getByRole('combobox',{name:'Choose',exact:true})
    assert.equal(await choose.getAttribute('aria-expanded'),'false')
    await choose.focus();await page.keyboard.press('ArrowDown');await active(page,'Amber')
    const list=page.getByRole('listbox',{name:'Colors',exact:true})
    await list.waitFor()
    assert.equal(await list.getAttribute('aria-multiselectable'),'true')
    assert.equal(await choose.getAttribute('aria-controls'),await list.getAttribute('id'))
    assert.equal(await choose.getAttribute('aria-expanded'),'true')
    // Both independent owner planes are populated in the same accepted frame.
    assert.deepEqual(await descriptions(field),['Street and number','Region found'])
    const a=page.getByRole('option',{name:'Amber',exact:true}), b=page.getByRole('option',{name:'Blue',exact:true})
    assert.equal(await a.getAttribute('aria-checked'),'false')
    assert.equal(await b.getAttribute('aria-checked'),'false')
    await page.keyboard.press('Space')
    assert.equal(await a.getAttribute('aria-checked'),'true')
    await page.keyboard.press('ArrowDown');await active(page,'Blue')
    await page.keyboard.press('Enter')
    assert.equal(await a.getAttribute('aria-checked'),'true')
    assert.equal(await b.getAttribute('aria-checked'),'true')
    assert.equal(await a.getAttribute('aria-selected'),null)
    assert.equal(await b.getAttribute('aria-selected'),null)
    await page.keyboard.press('Tab');await list.waitFor({state:'detached'});await active(page,'After')
    assert.equal(await choose.getAttribute('aria-expanded'),'false')
    assert.equal(await field.inputValue(),'a')
    await choose.focus();await page.keyboard.press('ArrowDown');await active(page,'Amber')
    await page.keyboard.press('Shift+Tab');await list.waitFor({state:'detached'});await active(page,'Before')
    assert.equal(await field.getAttribute('aria-invalid'),null)
    assert.deepEqual(errors,[])
    console.log('PASS roles',backend,profile,width,JSON.stringify(current))
  } finally {await page.close()}
}

async function scroll(browser,backend,profile) {
  const {page,errors}=await setup(browser,backend,profile,358,true)
  try {
    const edge=page.getByRole('textbox',{name:'Edge',exact:true}), hidden=page.getByLabel('Hidden',{exact:true})
    const bounds=()=>edge.boundingBox()
    const height=h=>page.waitForFunction(h=>Math.abs((document.querySelector('input[aria-label=Edge]')?.getBoundingClientRect().height||0)-h)<.05,h)
    await edge.waitFor();near((await bounds()).height,20);assert.equal(await hidden.count(),0)
    await click(page,edge);await active(page,'Edge');await height(32)
    const revealed=await bounds();near(revealed.y,148)
    await page.keyboard.insertText('a');assert.equal(await edge.inputValue(),'a')
    await page.mouse.move(30,100);await page.mouse.wheel(0,-100);await height(20)
    await active(page,'Edge');assert.equal(await edge.inputValue(),'a')
    // Stationary focus cannot follow a manual scroll back to the edge.
    await page.evaluate(()=>new Promise(done=>requestAnimationFrame(()=>requestAnimationFrame(done))))
    near((await bounds()).height,20)
    await click(page,page.getByRole('button',{name:'Top',exact:true}))
    await click(page,edge);await active(page,'Edge');await height(32)
    assert.deepEqual(await bounds(),revealed)
    assert.equal(await hidden.count(),0);assert.deepEqual(errors,[])
    console.log('PASS partial reveal',backend,profile,JSON.stringify(revealed))
  } finally {await page.close()}
}

async function main() {
  const browser=await chromium.launch({executablePath:process.env.CHROME,headless:true,
    args:['--disable-background-networking','--no-first-run','--enable-gpu','--use-angle=metal']})
  try {
    console.log(browser.version())
    for(const backend of ['Canvas 2D','WebGPU'])for(const profile of ['ordinary','font']){
      for(const width of [358,700])await roles(browser,backend,profile,width)
      await scroll(browser,backend,profile)
    }
  } finally {await browser.close()}
}
main().catch(e=>{console.error(e);process.exitCode=1})
