const assert=require('node:assert/strict'),fs=require('node:fs'),path=require('node:path'),crypto=require('node:crypto')
const {chromium}=require(process.env.PLAYWRIGHT_MODULE||'playwright-core')
const root=path.resolve(process.argv[2]),nativeFile=path.resolve(process.argv[3])
const prior=path.join(__dirname,'../line-geometry27')
const sha=bytes=>crypto.createHash('sha256').update(bytes).digest('hex')
function table(name,digest){
  const bytes=fs.readFileSync(path.join(prior,name));assert.equal(sha(bytes),digest)
  const [header,...lines]=bytes.toString().trim().split('\n').map(l=>l.split('\t'))
  assert.equal(lines.length,16)
  const rows=lines.map(row=>Object.fromEntries(header.map((key,i)=>[key,key==='text'?row[i]:Number(row[i])])))
  const records=new Map(rows.map(r=>[[r.dpr,r.pt,r.pitch,r.text].join('/'),r]))
  assert.equal(records.size,16);return records
}
const metal=table('geometry.tsv','c30ec18d41ac094f03890a0fe40a81d781223f61e1027bfc07b83b24ee3d79e2')
const isolatedWeb=table('web-geometry.tsv','41a81797c3e938c2fe20b75330801ba6d2be26944181908ab8a7070033136c5e')
const fonts=[]
for(const line of fs.readFileSync(path.join(prior,'SHA256SUMS'),'utf8').trim().split('\n')){
  const [digest,name]=line.split(/\s+/),bytes=fs.readFileSync(path.join(root,name))
  assert.equal(sha(bytes),digest);fonts.push({name,data:bytes.toString('base64'),weight:name.includes('-600-')?600:400})
}
assert.equal(fonts.length,2)
const cases=[
  {align:true,pitch:0,text:'x',reverse:false},
  {align:true,pitch:20,text:'x',reverse:false},
  {align:false,pitch:0,text:'x',reverse:false},
  {align:false,pitch:20,text:'x',reverse:false},
  {align:true,pitch:20,text:'Hpg',reverse:false},
  {align:true,pitch:20,text:'Hpg',reverse:true},
  {align:true,pitch:0,text:'Hpg',reverse:true},
]
const close=(a,b,tol=.02)=>assert(Number.isFinite(a)&&Number.isFinite(b)&&Math.abs(a-b)<tol,a+' vs '+b)
const delta=r=>r[1]-r[0] // signed 14pt minus 12pt, independent of source order
const key=(dpr,pt,c)=>[dpr,pt,c.pitch,c.text].join('/')
const native=new Map()
for(const line of fs.readFileSync(nativeFile,'utf8').trim().split('\n')){
  const fields=line.split(' '),names='dpr case pt pitch text asc desc rowY rowH x y w h base top end'.split(' ')
  assert.equal(fields.length,names.length)
  const r=Object.fromEntries(names.map((k,i)=>[k,k==='text'?fields[i]:Number(fields[i])]))
  assert(Object.entries(r).every(([k,v])=>k==='text'||Number.isFinite(v)))
  const c=cases[r.case],old=metal.get(key(r.dpr,r.pt,c))
  assert(old);assert.equal(r.text,c.text);assert.equal(r.pitch,c.pitch)
  close(r.asc,old.asc);close(r.desc,old.desc);close(r.w,old.advance);close(r.h,old.height);close(r.base,old.base)
  assert(r.top<r.end)
  // Actual framebuffer ink, referenced to isolated same-face ink offsets.
  // This infers two estimates of the painted baseline; it is not a Metal trace.
  const snap=Math.round((r.y+r.base)*r.dpr)
  const topBase=r.top-old.top+old.snapPx,endBase=r.end-old.end+old.snapPx
  r.inkBaseline=[topBase/r.dpr,endBase/r.dpr]
  r.snap=snap
  assert(Math.abs(topBase-snap)<=1&&Math.abs(endBase-snap)<=1,JSON.stringify(r))
  const k=[r.dpr,r.case,r.pt].join('/')
  assert(!native.has(k));native.set(k,r)
}
assert.equal(native.size,28)
function nativePair(dpr,i){
  const c=cases[i],pair=[12,14].map(pt=>native.get([dpr,i,pt].join('/')))
  assert(pair.every(Boolean))
  const [small,large]=pair,up=Math.max(...pair.map(r=>r.base)),down=Math.max(...pair.map(r=>r.h-r.base))
  for(const r of pair){
    close(r.rowY,40*i+8)
    close(r.rowH,c.align?up+down:Math.max(...pair.map(t=>t.h)))
    close(r.y,r.rowY+(c.align?up-r.base:0))
  }
  close(c.reverse?large.x:small.x,8)
  close(c.reverse?small.x-large.x-large.w:large.x-small.x-small.w,12)
  return {pair,layoutDelta:delta(pair.map(r=>r.y+r.base)),snappedDelta:delta(pair.map(r=>r.snap/dpr)),
    inferredInkDelta:[delta(pair.map(r=>r.inkBaseline[0])),delta(pair.map(r=>r.inkBaseline[1]))]}
}
async function domRows(browser,dpr){
  const page=await browser.newPage({viewport:{width:128,height:280},deviceScaleFactor:dpr})
  try{
    await page.setContent('<!doctype html><style>body{margin:0;background:black;color:white;font-synthesis:none}.cell{box-sizing:border-box;height:40px;padding:8px}.row{display:flex;gap:12px}.line{white-space:nowrap}.marker{display:inline-block;width:0;height:0;vertical-align:baseline}</style>')
    const rows=await page.evaluate(async({fonts,cases})=>{
      for(const f of fonts){
        const face=new FontFace('Witness',Uint8Array.from(atob(f.data),v=>v.charCodeAt(0)),{weight:String(f.weight)})
        document.fonts.add(await face.load())
      }
      for(const [i,c] of cases.entries()){
        const cell=document.createElement('div'),row=document.createElement('div')
        cell.className='cell';row.className='row';row.style.alignItems=c.align?'baseline':'flex-start'
        for(const pt of c.reverse?[14,12]:[12,14]){
          const el=document.createElement('div'),marker=document.createElement('span')
          el.className='line';el.id='line-'+i+'-'+pt;marker.className='marker'
          el.style.font=(pt===12?600:400)+' '+pt+'px/'+(c.pitch?c.pitch+'px':'normal')+' Witness'
          el.append(c.text,marker);row.append(el)
        }
        cell.append(row);document.body.append(cell)
      }
      await document.fonts.ready
      return [...document.querySelectorAll('.row')].map(row=>{
        const r=row.getBoundingClientRect()
        return {y:r.y,h:r.height,pair:[...row.children].map(el=>{
          const box=el.getBoundingClientRect(),m=el.lastChild.getBoundingClientRect()
          return {id:el.id,pt:Number(el.id.split('-').at(-1)),x:box.x,y:box.y,w:box.width,h:box.height,baseline:m.y,marker:m.height}
        }).sort((a,b)=>a.pt-b.pt)}
      })
    },{fonts,cases})
    const session=await page.context().newCDPSession(page)
    await session.send('DOM.enable');await session.send('CSS.enable')
    const {root}=await session.send('DOM.getDocument')
    for(const [i,row] of rows.entries())for(const r of row.pair){
      const old=metal.get(key(dpr,r.pt,cases[i]));close(r.w,old.cssAdvance);close(r.h,old.cssHeight);close(r.baseline-r.y,old.cssBase)
      assert.equal(r.marker,0)
      const {nodeId}=await session.send('DOM.querySelector',{nodeId:root.nodeId,selector:'#'+r.id})
      const {fonts}=await session.send('CSS.getPlatformFontsForNode',{nodeId})
      assert.equal(fonts.length,1);assert(fonts[0].isCustomFont);assert.equal(fonts[0].glyphCount,cases[i].text.length)
      assert.equal(fonts[0].postScriptName,r.pt===12?'FigtreeLight-SemiBold':'FigtreeLight-Regular')
    }
    return rows.map(r=>({...r,delta:delta(r.pair.map(t=>t.baseline))}))
  }finally{await page.close()}
}
async function replay(browser,backend,dpr,dom){
  const page=await browser.newPage({viewport:{width:128,height:280},deviceScaleFactor:dpr,reducedMotion:'reduce'})
  const errors=[];page.on('pageerror',e=>errors.push(e.message))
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
      window.paints=[]
      const proto=CanvasRenderingContext2D.prototype,fill=proto.fillText,measure=proto.measureText
      proto.fillText=function(text,x,y,...rest){
        if(this.font.includes('BloodFace')){
          const t=this.getTransform(),m=measure.call(this,text)
          paints.push({text,font:this.font,baseline:this.textBaseline,x:t.a*x+t.e,y:t.d*y+t.f,
            sx:t.a,sy:t.d,w:m.width,asc:m.fontBoundingBoxAscent,desc:m.fontBoundingBoxDescent})
        }
        return fill.call(this,text,x,y,...rest)
      }
    },backend)
    await page.goto('http://127.0.0.1/')
    const actual=await page.evaluate(()=>ready)
    assert.equal(actual.backend,backend);assert.equal(actual.runs.length,14)
    const rows=cases.map((_,i)=>actual.runs.filter(r=>Math.floor(r.y/40)===i).sort((a,b)=>a.x-b.x))
    assert(rows.every(r=>r.length===2))
    const png=await page.locator('#surface').screenshot({scale:'device'})
    const painted=await page.evaluate(async({data,cuts})=>{
      const im=new Image();im.src=data;await im.decode()
      const canvas=document.createElement('canvas');canvas.width=im.width;canvas.height=im.height
      const ctx=canvas.getContext('2d');ctx.drawImage(im,0,0)
      const px=ctx.getImageData(0,0,canvas.width,canvas.height).data
      const bands=cuts.map(()=>[[canvas.height,0],[canvas.height,0]])
      for(let i=1;i<px.length;i+=4){
        if(px[i]<16)continue
        const p=(i-1)/4,y=Math.floor(p/canvas.width),x=p%canvas.width,k=Math.floor(y/(40*devicePixelRatio))
        const band=bands[k][x<cuts[k]?0:1]
        band[0]=Math.min(band[0],y);band[1]=Math.max(band[1],y+1)
      }
      return {w:canvas.width,h:canvas.height,bands,paints,deviceError:window.deviceError}
    },{data:'data:image/png;base64,'+png.toString('base64'),cuts:rows.map(r=>Math.floor((r[0].x+r[0].w+6)*dpr))})
    assert.equal(painted.w,128*dpr);assert.equal(painted.h,280*dpr)
    assert.equal(painted.deviceError,undefined);assert.equal(painted.paints.length,14)
    const results=[]
    for(const [i,c] of cases.entries()){
      const runs=rows[i],ps=painted.paints.filter(p=>Math.floor(p.y/dpr/40)===i).sort((a,b)=>a.x-b.x)
      assert.equal(ps.length,2)
      const pair=[]
      for(const [j,r] of runs.entries()){
        const pt=r.face===17?12:14,old=isolatedWeb.get(key(dpr,pt,c)),p=ps[j]
        assert.equal(r.face,(c.reverse?[16,17]:[17,16])[j]);assert.equal(r.text,c.text);assert.equal(p.text,c.text)
        close(r.size,pt);assert.equal(p.font,r.canvasFont);assert.equal(p.baseline,'alphabetic')
        close(p.sx,dpr);close(p.sy,dpr);close(p.asc,old.asc);close(p.desc,old.desc)
        close(r.w,old.w);close(r.h,old.h)
        close(p.w,metal.get(key(dpr,pt,c)).cssAdvance)
        const [top,end]=painted.bands[i][j],base=p.y/dpr,viewBase=old.viewBase
        assert(top<end&&top>=i*40*dpr&&end<=(i+1)*40*dpr)
        // Translate the prior isolated ink by the actual emitted baseline.
        // Fractional coverage can change either vertical edge by one pixel.
        const translation=p.y-old.paintBase*dpr
        assert(Math.abs(top-old.top-translation)<=1.01&&Math.abs(end-old.end-translation)<=1.01)
        pair.push({pt,x:r.x,y:r.y,w:r.w,h:r.h,viewBase,paintBase:base,localPaintBase:base-r.y,
          expectedLocalPaintBase:old.paintBase,asc:p.asc,desc:p.desc,top,end})
      }
      close(pair[0].x,8);close(pair[1].x-pair[0].x-pair[0].w,12)
      pair.sort((a,b)=>a.pt-b.pt)
      const layoutDelta=delta(pair.map(r=>r.y+r.viewBase)),paintDelta=delta(pair.map(r=>r.paintBase))
      // Row hull is derived from real accepted child runs, not a separately
      // exported layout rectangle. Metal supplies the actual row rect.
      const hull=Math.max(...pair.map(r=>r.y+r.h))-Math.min(...pair.map(r=>r.y))
      const result={backend,dpr,case:i,...c,web:{pair,hull,layoutDelta,paintDelta,
        aligned:Math.abs(paintDelta)<.02},native:nativePair(dpr,i),dom:dom[i]}
      results.push(result);console.log(JSON.stringify(result))
    }
    // Real positive and negative controls, independent of CSS preference.
    close(results[0].web.paintDelta,0);assert(Math.abs(results[2].web.paintDelta)>1)
    close(results[0].native.layoutDelta,0);assert(Math.abs(results[2].native.layoutDelta)>1)
    for(const i of [1,4,5])close(results[i].native.layoutDelta,0)
    for(const i of [0,1,4,5,6])close(results[i].dom.delta,0)
    // Reorder cannot change the signed baseline difference by face.
    close(results[4].web.paintDelta,results[5].web.paintDelta)
    assert.deepEqual(errors,[])
    await page.evaluate(()=>closeWitness())
    return results
  }finally{await page.close()}
}
async function main(){
  const browser=await chromium.launch({executablePath:process.env.CHROME,headless:true,args:['--disable-background-networking','--no-first-run','--enable-gpu','--use-angle=metal']})
  try{
    assert.equal(browser.version(),'159.0.8154.113','Different Chromium from the pinned reference')
    for(const dpr of [1,2]){
      const dom=await domRows(browser,dpr)
      const canvas=await replay(browser,'Canvas 2D',dpr,dom),gpu=await replay(browser,'WebGPU',dpr,dom)
      for(const [i,r] of canvas.entries()){
        close(r.web.paintDelta,gpu[i].web.paintDelta);close(r.web.layoutDelta,gpu[i].web.layoutDelta);close(r.web.hull,gpu[i].web.hull)
        for(const [j,p] of r.web.pair.entries())for(const name of ['x','y','w','h','paintBase'])close(p[name],gpu[i].web.pair[j][name])
      }
    }
  }finally{await browser.close()}
}
main().catch(e=>{console.error(e);process.exitCode=1})
