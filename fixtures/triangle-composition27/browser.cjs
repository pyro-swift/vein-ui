const assert=require('node:assert/strict'),fs=require('node:fs'),path=require('node:path')
const {chromium}=require(process.env.PLAYWRIGHT_MODULE||'playwright-core')
const root=path.resolve(process.argv[2]),nativeFile=path.resolve(process.argv[3])
const names=['outside','before','edge','edge2','inside']
const point=(dpr,i,k)=>[
  [60,24,24,32,16][k]*dpr,
  i*64*dpr+[6*dpr,Math.floor(10.25*dpr)-1,Math.floor(10.25*dpr),Math.floor(10.25*dpr),20*dpr][k]
]
function record(){
  return {tris:[null,null,null,null],pixels:Array.from({length:4},()=>({}))}
}
const native=new Map([[1,record()],[2,record()]])
for(const line of fs.readFileSync(nativeFile,'utf8').trim().split('\n')){
  const [kind,dprStr,iStr,...rest]=line.trim().split(/\s+/)
  const dpr=Number(dprStr),i=Number(iStr),r=native.get(dpr)
  assert(r&&i>=0&&i<4)
  if(kind==='T'){
    assert.equal(rest.length,14);assert.equal(r.tris[i],null)
    const values=rest.map(Number)
    assert(values.every(Number.isFinite))
    r.tris[i]={coords:values.slice(0,6),ink:values.slice(6,10),meta:values.slice(10)}
  }else{
    assert.equal(kind,'P');assert.equal(rest.length,7)
    const [name,...raw]=rest,v=raw.map(Number)
    assert(names.includes(name)&&!Object.hasOwn(r.pixels[i],name))
    assert.deepEqual(v.slice(0,2),point(dpr,i,names.indexOf(name)))
    assert(v.slice(2).every(x=>Number.isInteger(x)&&x>=0&&x<=255))
    r.pixels[i][name]=v.slice(2)
  }
}
function validateFrame(r){
  assert.equal(r.tris.length,4)
  for(const [i,t] of r.tris.entries()){
    assert.deepEqual(t.coords,[8,64*i+10.25,56,64*i+10.25,8,64*i+58.25])
    assert.deepEqual(t.ink,[0,0,0,i===3?.5:1])
    assert.equal(t.meta[0],0xffffffff)
    // No sharp or overlay bits, no unknown bits. Record the real draw band.
    assert.equal(t.meta[1]&~0xff00,0)
    assert.deepEqual(t.meta.slice(2),[0,0])
    assert.deepEqual(Object.keys(r.pixels[i]).sort(),names.slice().sort())
  }
}
for(const r of native.values())validateFrame(r)
const near=(a,b,t=2)=>Number.isFinite(a)&&Number.isFinite(b)&&Math.abs(a-b)<=t
const clamp=v=>Math.max(0,Math.min(1,v))
const decode=v=>v<=.04045?v/12.92:((v+.055)/1.055)**2.4
const encode=v=>v<=.0031308?v*12.92:1.055*v**(1/2.4)-.055
const gray=p=>{assert(near(p[0],p[1],1)&&near(p[1],p[2],1));return p[1]}
const analytic=(dpr,name)=>name==='outside'||name==='before'?0:name==='inside'?1:
  clamp(.5+(Math.floor(10.25*dpr)+.5-10.25*dpr))
function observe(r,dpr,backend){
  const result={backend,dpr,tris:r.tris,pixels:r.pixels,coverage:{},samples:[]}
  for(const name of names){
    // A black triangle on transparent clear makes the observed alpha an
    // independent coverage reading, irrespective of RGB conversion.
    const p=r.pixels[0][name],a=p[3]
    assert.equal(gray(p),0)
    result.coverage[name]={alpha:a,analytic:analytic(dpr,name)*255}
    for(const i of [1,2,3]){
      const pix=r.pixels[i][name],bg=gray(r.pixels[i].outside),opacity=i===3?.5:1
      const cov=a/255*opacity
      const encoded=Math.round(bg*(1-cov))
      const linear=Math.round(255*encode(decode(bg/255)*(1-cov)))
      result.samples.push({cell:i,name,bg,opacity,coverage:a,actual:gray(pix),
        alpha:pix[3],encoded,linear})
    }
  }
  // Print independent measured coverage and predictions before classifying.
  console.log(JSON.stringify(result))
  assert.equal(r.pixels[0].outside[3],0);assert.equal(r.pixels[0].inside[3],255)
  assert(r.pixels[0].edge[3]>0&&r.pixels[0].edge[3]<255,'No partial pixel coverage')
  assert.equal(r.pixels[0].edge[3],r.pixels[0].edge2[3],'Horizontal edge coverage differs')
  for(const i of [1,2,3])assert(near(gray(r.pixels[i].outside),i===2?128:255,1))
  const exact=backend!=='Canvas 2D',space=backend==='Metal'?'linear':'encoded'
  if(exact)for(const v of Object.values(result.coverage))assert(near(v.alpha,v.analytic,1),JSON.stringify(v))
  for(const s of result.samples){
    assert.equal(s.alpha,255)
    assert(near(s.actual,s[space]),JSON.stringify({backend,dpr,space,...s}))
  }
  // Strongly divergent predictions at the edge and at the half-opacity
  // interior distinguish color-space behavior from AA or channel rounding.
  for(const [cell,name] of [[1,'edge'],[3,'inside']]){
    const s=result.samples.find(t=>t.cell===cell&&t.name===name)
    assert(Math.abs(s.linear-s.encoded)>30)
    assert(!near(s.actual,s[space==='linear'?'encoded':'linear']))
  }
  return result
}
async function replay(browser,dpr,backend){
  const page=await browser.newPage({viewport:{width:64,height:256},deviceScaleFactor:dpr,reducedMotion:'reduce'})
  const errors=[];page.on('pageerror',e=>errors.push(e.message))
  try{
    await page.route('**/*',route=>{
      const {origin,pathname}=new URL(route.request().url())
      if(origin!=='http://127.0.0.1')return route.abort()
      if(pathname==='/')return route.fulfill({path:path.join(root,'index.html')})
      if(!/^\/[\w-]+\.(js|wasm|wgsl)$/.test(pathname))return route.abort()
      return route.fulfill({path:path.join(root,pathname)})
    })
    if(backend==='Canvas 2D')await page.addInitScript(()=>Object.defineProperty(navigator,'gpu',{value:undefined}))
    await page.goto('http://127.0.0.1/')
    const ready=await page.evaluate(()=>window.ready)
    assert.equal(ready.backend,backend);assert.equal(ready.scale,dpr)
    assert.equal(ready.width,64);assert.equal(ready.height,256)
    const r=record();r.tris=ready.tris
    // Capture the actual composed surface, retaining transparent alpha.
    // No replacement triangle or app-side rasterizer is used.
    const png=await page.screenshot({scale:'device',omitBackground:true})
    const measured=await page.evaluate(async({data,positions})=>{
      const im=new Image();im.src='data:image/png;base64,'+data;await im.decode()
      const c=document.createElement('canvas');c.width=im.width;c.height=im.height
      const ctx=c.getContext('2d');ctx.drawImage(im,0,0)
      return {width:c.width,height:c.height,colors:positions.map(row=>row.map(([x,y])=>Array.from(ctx.getImageData(x,y,1,1).data))),
        deviceError:window.deviceError}
    },{data:png.toString('base64'),positions:Array.from({length:4},(_,i)=>names.map((_,k)=>point(dpr,i,k)))})
    assert.equal(measured.width,64*dpr);assert.equal(measured.height,256*dpr)
    assert.equal(measured.deviceError,undefined)
    r.pixels=measured.colors.map(row=>Object.fromEntries(names.map((n,k)=>[n,row[k]])))
    validateFrame(r)
    assert.deepEqual(r.tris,native.get(dpr).tris,'Accepted triangle wire differs')
    assert.deepEqual(errors,[])
    await page.evaluate(()=>closeWitness())
    return observe(r,dpr,backend)
  }finally{await page.close()}
}
async function main(){
  const browser=await chromium.launch({executablePath:process.env.CHROME,headless:true,args:['--disable-background-networking','--no-first-run','--enable-gpu','--use-angle=metal']})
  try{
    console.error('Chromium '+browser.version())
    for(const dpr of [1,2]){
      const metal=observe(native.get(dpr),dpr,'Metal')
      const gpu=await replay(browser,dpr,'WebGPU')
      // Attribution is allowed only with independently matched alpha coverage.
      for(const name of names)assert(near(metal.coverage[name].alpha,gpu.coverage[name].alpha,1),JSON.stringify({name,metal:metal.coverage[name],gpu:gpu.coverage[name]}))
      // Standard Canvas path is a separate bounded comparator, not an AA parity test.
      await replay(browser,dpr,'Canvas 2D')
    }
  }finally{await browser.close()}
}
main().catch(e=>{console.error(e);process.exitCode=1})
