const assert=require('node:assert/strict')
const fs=require('node:fs')
const path=require('node:path')
const crypto=require('node:crypto')
const {chromium}=require(process.env.PLAYWRIGHT_MODULE||'playwright-core')
const root=path.resolve(process.argv[2])
const sha=bytes=>crypto.createHash('sha256').update(bytes).digest('hex')
for(const line of fs.readFileSync(path.join(__dirname,'SHA256SUMS'),'utf8').trim().split('\n')){
  const [digest,name]=line.trim().split(/\s+/)
  assert.equal(sha(fs.readFileSync(path.join(root,name))),digest)
}
const old=fs.readFileSync(path.join(__dirname,'geometry.tsv'))
assert.equal(sha(old),'c30ec18d41ac094f03890a0fe40a81d781223f61e1027bfc07b83b24ee3d79e2')
const [header,...lines]=old.toString().trim().split('\n').map(l=>l.split('\t'))
const cases=lines.map(row=>Object.fromEntries(header.map((key,i)=>[key,key==='text'?row[i]:Number(row[i])])))
assert.equal(cases.length,16)
assert.equal(new Set(cases.map(c=>[c.dpr,c.pt,c.pitch,c.text].join('/'))).size,16)
const close=(a,b,tol=.02)=>assert.ok(Number.isFinite(a)&&Number.isFinite(b)&&Math.abs(a-b)<tol,a+' vs '+b)

async function replay(browser,backend,dpr){
  const page=await browser.newPage({viewport:{width:64,height:320},deviceScaleFactor:dpr,reducedMotion:'reduce'})
  const errors=[]
  page.on('pageerror',e=>errors.push(e.message))
  try{
    await page.route('**/*',route=>{
      const {origin,pathname}=new URL(route.request().url())
      if(origin!=='http://127.0.0.1')return route.abort()
      if(pathname==='/')return route.fulfill({path:path.join(root,'index.html')})
      if(!/^\/[\w-]+\.(js|woff2|wasm|wgsl)$/.test(pathname))return route.abort()
      return route.fulfill({path:path.join(root,pathname)})
    })
    await page.addInitScript(backend=>{
      if(backend==='Canvas 2D')Object.defineProperty(navigator,'gpu',{value:undefined})
      window.measurements=[];window.paints=[]
      const proto=CanvasRenderingContext2D.prototype,measure=proto.measureText,fill=proto.fillText
      proto.measureText=function(text){
        const m=measure.call(this,text)
        if(this.font.includes('BloodFace')&&text==='H'){
          measurements.push({font:this.font,asc:m.fontBoundingBoxAscent,desc:m.fontBoundingBoxDescent})
        }
        return m
      }
      proto.fillText=function(text,x,y,...rest){
        if(this.font.includes('BloodFace')){
          const t=this.getTransform(),m=measure.call(this,text)
          paints.push({text,font:this.font,baseline:this.textBaseline,y:t.d*y+t.f,
            sx:t.a,sy:t.d,width:m.width,asc:m.fontBoundingBoxAscent,desc:m.fontBoundingBoxDescent,
            inkLeft:m.actualBoundingBoxLeft,inkRight:m.actualBoundingBoxRight,
            inkAscent:m.actualBoundingBoxAscent,inkDescent:m.actualBoundingBoxDescent})
        }
        return fill.call(this,text,x,y,...rest)
      }
    },backend)
    await page.goto('http://127.0.0.1/')
    const actual=await page.evaluate(()=>window.ready)
    assert.equal(actual.backend,backend)
    const matched=cases.filter(c=>c.dpr===dpr)
    assert.equal(matched.length,8)
    assert.equal(actual.runs.length,matched.length)
    // Actual screenshot of composed WebGPU or Canvas2D surface, not a re-draw.
    const png=await page.locator('#surface').screenshot({scale:'device'})
    const observed=await page.evaluate(async data=>{
      const im=new Image();im.src=data;await im.decode()
      const c=document.createElement('canvas');c.width=im.width;c.height=im.height
      const ctx=c.getContext('2d');ctx.drawImage(im,0,0)
      const px=ctx.getImageData(0,0,c.width,c.height).data
      const bands=Array.from({length:8},()=>[c.height,0])
      const pitch=40*devicePixelRatio
      for(let i=1;i<px.length;i+=4){
        if(px[i]<16)continue
        const y=Math.floor(i/4/c.width),k=Math.floor(y/pitch),b=bands[k]
        const local=y-k*pitch-8*devicePixelRatio
        b[0]=Math.min(b[0],local);b[1]=Math.max(b[1],local+1)
      }
      return {width:c.width,height:c.height,bands,paints,measurements,deviceError:window.deviceError}
    },'data:image/png;base64,'+png.toString('base64'))
    assert.equal(observed.width,64*dpr);assert.equal(observed.height,320*dpr)
    assert.equal(observed.deviceError,undefined)
    assert.equal(observed.paints.length,8)
    const runs=actual.runs.slice().sort((a,b)=>a.y-b.y)
    const paints=observed.paints.slice().sort((a,b)=>a.y-b.y)
    const results=[]
    for(const [i,c] of matched.entries()){
      const r=runs[i],p=paints[i],weight=c.pt===12?600:400,face=c.pt===12?17:16
      assert.equal(r.text,c.text);assert.equal(r.face,face);close(r.size,c.pt)
      assert.equal(p.text,c.text);assert.equal(p.baseline,'alphabetic')
      assert.match(r.font,new RegExp('^'+weight+' '+c.pt+'px .*BloodFace'))
      assert.equal(r.canvasFont,p.font)
      close(r.x,8);close(r.y,40*i+8);close(p.sx,dpr);close(p.sy,dpr)
      const measured=observed.measurements.filter(m=>m.font===p.font)
      assert.ok(measured.length>0,'Missing host font-box measurement')
      for(const m of measured){close(m.asc,p.asc);close(m.desc,p.desc)}
      close(p.width,c.cssAdvance)
      const protrudes=p.inkLeft>0||p.inkRight>p.width
      const reserved=protrudes?p.width+Math.max(0,Math.ceil(p.inkLeft))+Math.max(0,Math.ceil(p.inkRight)-p.width):p.width
      close(r.w,reserved)
      const height=c.pitch||p.asc+p.desc
      close(r.h,height)
      const base=p.y/dpr-r.y
      // Source-derived baseline for the accepted View's untrimmed positive
      // surplus. This is a calculation from the measured font box, not a
      // second observation of the baseline.
      const viewBase=height*p.asc/(p.asc+p.desc)
      const centeredBase=height/2+(p.asc-p.desc)/2
      close(base,centeredBase)
      const [top,end]=observed.bands[i]
      assert.ok(top>=0&&top<end&&end<32*dpr,JSON.stringify({c,top,end}))
      const result={backend,dpr,pt:c.pt,pitch:c.pitch,text:c.text,face,
        native:{height:c.height,base:c.base,top:c.top,end:c.end,asc:c.asc,desc:c.desc},
        dom:{height:c.cssHeight,base:c.cssBase,top:c.cssTop,end:c.cssEnd},
        web:{w:r.w,h:r.h,asc:p.asc,desc:p.desc,viewBase,paintBase:base,top,end,clip:r.bounds,
          font:p.font,inkAscent:p.inkAscent,inkDescent:p.inkDescent}}
      results.push(result)
      console.log(JSON.stringify(result))
    }
    assert.deepEqual(errors,[])
    await page.evaluate(()=>window.closeWitness())
    return results
  }finally{await page.close()}
}

async function main(){
  const browser=await chromium.launch({executablePath:process.env.CHROME,headless:true,args:['--disable-background-networking','--no-first-run','--enable-gpu','--use-angle=metal']})
  try{
    console.error('Chromium '+browser.version())
    assert.equal(browser.version(),'159.0.8154.113','Historical DOM reference uses a different Chromium build')
    for(const dpr of [1,2]){
      const canvas=await replay(browser,'Canvas 2D',dpr)
      const gpu=await replay(browser,'WebGPU',dpr)
      for(let i=0;i<canvas.length;i++){
        for(const key of ['w','h','asc','desc','viewBase','paintBase'])close(canvas[i].web[key],gpu[i].web[key])
      }
    }
  }finally{await browser.close()}
}
main().catch(e=>{console.error(e);process.exitCode=1})
