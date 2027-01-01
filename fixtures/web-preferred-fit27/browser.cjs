const assert=require('node:assert/strict')
const path=require('node:path')
const zlib=require('node:zlib')
const {chromium}=require(process.env.PLAYWRIGHT_MODULE||'playwright-core')
const site=path.resolve(process.argv[2]),registered=process.argv.includes('--font')
const labels=['Start','History','A longer labelled action','Apply','Retry']
const long=labels[2]
const loc=(page,name)=>page.locator('#surface [aria-label="'+name+'"]')
// Browser layout can quantize a declared fractional width to one 1/64px
// CSS layout unit. Check the actual assigned style separately at its
// finer decimal serialization precision; do not accept layout overflow.
const CSS_UNIT=1/64, WIRE_EPS=0.001
const near=(a,b)=>Math.abs(a-b)<=CSS_UNIT+0.0001
const wireNear=(a,b)=>Math.abs(a-b)<=WIRE_EPS
async function wireBox(page,name){
  return loc(page,name).evaluate(e=>{
    const t=new DOMMatrixReadOnly(e.style.transform)
    return {x:t.m41,y:t.m42,width:parseFloat(e.style.width),height:parseFloat(e.style.height)}
  })
}
async function box(page,name){
  const r=await loc(page,name).boundingBox()
  assert(r&&r.width>0&&r.height>0)
  return r
}
const active=page=>page.evaluate(()=>document.activeElement?.ariaLabel)
const state=page=>page.evaluate(()=>states.at(-1))
async function click(page,r,x=r.x+r.width/2,y=r.y+r.height/2){await page.mouse.click(x,y)}
async function pixel(page,x,y){
  const bytes=await page.screenshot({clip:{x:Math.floor(x),y:Math.floor(y),width:1,height:1},type:'png'})
  assert.deepEqual([bytes.readUInt32BE(16),bytes.readUInt32BE(20),bytes[24]],[1,1,8])
  assert([2,6].includes(bytes[25]))
  const blocks=[]
  for(let i=8;i+12<=bytes.length;){
    const n=bytes.readUInt32BE(i),name=bytes.toString('ascii',i+4,i+8)
    if(name==='IDAT')blocks.push(bytes.subarray(i+8,i+8+n))
    i+=12+n
  }
  // First pixel of the first row: all PNG filter predictors are zero.
  const [filter,r,g,b]=zlib.inflateSync(Buffer.concat(blocks))
  assert(filter<=4)
  return {r,g,b}
}
const green=({r,g,b})=>r<35&&g>220&&b<35
async function setup(browser,backend,mode){
  const page=await browser.newPage({viewport:{width:1440,height:400},deviceScaleFactor:1,reducedMotion:'reduce'})
  page.setDefaultTimeout(4000)
  const errors=[]
  page.on('pageerror',e=>errors.push(e.message))
  await page.route('**/*',route=>{
    const {origin,pathname}=new URL(route.request().url())
    if(origin!=='http://127.0.0.1')return route.abort()
    if(pathname==='/')return route.fulfill({path:path.join(site,'index.html')})
    if(!/^\/[\w-]+\.(js|wasm|wgsl|ttf)$/.test(pathname))return route.abort()
    return route.fulfill({path:path.join(site,pathname)})
  })
  await page.addInitScript(backend=>{
    if(backend==='Canvas 2D'&&navigator.gpu)navigator.gpu.requestAdapter=async()=>null
    const p=CanvasRenderingContext2D.prototype,measure=p.measureText
    window.measurements=[]
    p.measureText=function(text,...args){
      const m=measure.call(this,text,...args)
      if(text)measurements.push({text,font:this.font,width:m.width})
      return m
    }
  },backend)
  await page.goto('http://127.0.0.1/?mode='+mode+(registered?'&font=1':''),{waitUntil:'domcontentloaded'})
  await page.evaluate(async()=>{await ready})
  await page.waitForFunction(b=>document.querySelector('#status').textContent==='Blood / Wasm / '+b,backend)
  await loc(page,long).waitFor({state:'attached'})
  assert.equal(await state(page),0)
  return {page,errors}
}
async function geometry(page,offer,columns){
  const rs=await Promise.all(labels.map(n=>box(page,n)))
  const ws=await Promise.all(labels.map(n=>wireBox(page,n)))
  const track=(offer-(columns-1)*4)/columns
  const x=rs[0].x,y=rs[0].y,wx=ws[0].x,wy=ws[0].y
  for(let i=0;i<rs.length;i++){
    const r=rs[i],w=ws[i]
    assert(wireNear(w.width,track),JSON.stringify({offer,columns,i,r,w,track}))
    assert(wireNear(w.x,wx+(i%columns)*(track+4)))
    assert(wireNear(w.y,wy+Math.floor(i/columns)*34))
    assert(wireNear(w.height,30))
    assert(w.x+w.width<=wx+offer+2*WIRE_EPS)
    assert(near(r.width,track),JSON.stringify({offer,columns,i,r,w,track}))
    assert(near(r.x,x+(i%columns)*(track+4)))
    assert(near(r.y,y+Math.floor(i/columns)*34))
    assert(near(r.height,30))
    assert(r.x+r.width<=x+offer+2*CSS_UNIT)
  }
  assert(wireNear(ws[columns-1].x+ws[columns-1].width,wx+offer))
  assert(Math.abs(rs[columns-1].x+rs[columns-1].width-x-offer)<=2*CSS_UNIT)
  return {rs,ws}
}
async function explicit(browser,backend){
  const {page,errors}=await setup(browser,backend,0)
  try{
    let count=0
    for(const [offer,cols] of [[100,1],[616,3],[820,4],[100,1]]){
      const serial=await page.locator('#counter').textContent()
      const width=(offer+16)*1.5
      if(await page.locator('#surface').evaluate(e=>e.clientWidth)!==width){
        await page.locator('#surface').evaluate((e,w)=>{e.style.width=w+'px'},width)
        await page.waitForFunction(s=>document.querySelector('#counter').textContent!==s,serial)
        assert.equal(await state(page),3000+count)
        assert.equal(await active(page),long)
      }
      const {rs,ws}=await geometry(page,offer,cols),r=rs[2]
      if(offer===100){
        const inside=await pixel(page,r.x+3,r.y+3),outside=await pixel(page,rs[0].x+offer+4,r.y+3)
        assert(green(inside)&&!green(outside),JSON.stringify({inside,outside}))
        const previous=await state(page)
        await click(page,r,rs[0].x+offer+4,r.y+r.height/2)
        assert.equal(await state(page),previous)
      }
      await click(page,r)
      count++
      assert.equal(await state(page),3000+count)
      assert.equal(await active(page),long)
      console.log('PASS FIT EXPLICIT',backend,registered?'font':'ordinary',offer,cols,JSON.stringify({rects:rs,assigned:ws}))
    }
    assert.deepEqual(errors,[])
  }finally{await page.close()}
}
async function measured(browser,backend){
  const {page,errors}=await setup(browser,backend,1)
  try{
    const trace=await page.evaluate(n=>measurements.filter(m=>m.text===n),long)
    assert(trace.length>0)
    assert(new Set(trace.map(m=>m.font)).size>=2)
    const preferred=Math.ceil(Math.max(...trace.map(m=>m.width))+16)
    assert(preferred>100)
    await geometry(page,100,1)
    assert.deepEqual(errors,[])
    console.log('PASS FIT MEASURED',backend,registered?'font':'ordinary',preferred,JSON.stringify(trace))
  }finally{await page.close()}
}
async function hard(browser,backend){
  const {page,errors}=await setup(browser,backend,2)
  try{
    const r=await box(page,long),first=await box(page,labels[0])
    assert(wireNear((await wireBox(page,long)).width,200))
    assert(near(r.width,200)&&near(r.x,first.x))
    assert(green(await pixel(page,first.x+104,r.y+3)))
    await click(page,r,first.x+104,r.y+r.height/2)
    assert.equal(await state(page),3001)
    assert.equal(await active(page),long)
    assert.deepEqual(errors,[])
    console.log('PASS FIT HARD CONTROL',backend,registered?'font':'ordinary',JSON.stringify(r))
  }finally{await page.close()}
}
async function main(){
  const browser=await chromium.launch({executablePath:process.env.CHROME,headless:true,args:['--disable-background-networking','--no-first-run','--enable-gpu','--use-angle=metal']})
  try{for(const backend of ['Canvas 2D','WebGPU']){await explicit(browser,backend);await measured(browser,backend);await hard(browser,backend)}}finally{await browser.close()}
}
main().catch(e=>{console.error(e);process.exitCode=1})
