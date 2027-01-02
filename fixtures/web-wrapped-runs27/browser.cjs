const assert = require('node:assert/strict')
const path = require('node:path')
const {chromium} = require(process.env.PLAYWRIGHT_MODULE || 'playwright-core')
const root = path.resolve(process.argv[2])
const samples = [
  {key:'soft',color:'#00ff00',text:'A measured line needs to retain its final words when the available space changes OMEGA',end:'OMEGA'},
  {key:'hard',color:'#ff00ff',text:'First\nSecond',end:'Second'},
  {key:'token',color:'#00ffff',text:'WWWWWWWWWWWWWWWWWWWWWWWWWTAIL',end:'TAIL'}
]

const anchored=process.argv[3]==='--anchored-runs'
assert.equal(process.argv.length,anchored?4:3,'usage: browser.cjs <output> [--anchored-runs]')
assert.equal(require('node:fs').existsSync(path.join(root,'passive','surface.wasm')),anchored,
  'The browser mode must match the built fixture')
async function readInk(page,options) {
  const snapshot=await page.locator('#surface').screenshot(options)
  return page.evaluate(async data=>{
    const im=new Image();im.src=data;await im.decode()
    const c=document.createElement('canvas');c.width=im.width;c.height=im.height
    const ctx=c.getContext('2d');ctx.drawImage(im,0,0)
    const pixels=ctx.getImageData(0,0,c.width,c.height).data,bands={}
    for (let j=0;j<pixels.length;j+=4) {
      const [r,g,b]=pixels.subarray(j,j+3)
      const color=g>128&&r<40&&b<40?'#00ff00':r>128&&b>128&&g<40?'#ff00ff':g>128&&b>128&&r<40?'#00ffff':null
      if (!color) continue
      const y=Math.floor(j/4/c.width),x=j/4%c.width
      const line=(bands[color]??={})[y]??=[c.width,0]
      line[0]=Math.min(line[0],x);line[1]=Math.max(line[1],x+1)
    }
    return bands
  },'data:image/png;base64,'+snapshot.toString('base64'))
}

async function replay(browser, lane, backend) {
  const page = await browser.newPage({viewport:anchored?{width:320,height:420}:{width:800,height:480},deviceScaleFactor:1,reducedMotion:'reduce'})
  page.setDefaultTimeout(5000)
  const errors = []
  page.on('pageerror',e=>errors.push(e.message))
  try {
    await page.route('**/*',route=>{
      const {origin,pathname}=new URL(route.request().url())
      if (origin!=='http://127.0.0.1') return route.abort()
      if (pathname==='/') return route.fulfill({path:path.join(root,lane,'index.html')})
      if (!/^\/[\w-]+\.(js|ttf|wasm|wgsl)$/.test(pathname)) return route.abort()
      return route.fulfill({path:path.join(root,lane,pathname)})
    })
    await page.addInitScript(backend=>{
      if(backend==='Canvas 2D') Object.defineProperty(navigator,'gpu',{value:undefined})
      const proto=CanvasRenderingContext2D.prototype, original=proto.fillText
      window.trace=[]
      proto.fillText=function(text,x,y,...rest){
        const color=this.fillStyle
        if (['#00ff00','#ff00ff','#00ffff'].includes(color)) {
          const m=this.measureText(text), t=this.getTransform()
          trace.push({color,text,font:this.font,left:t.a*(x-m.actualBoundingBoxLeft)+t.e,right:t.a*(x+m.actualBoundingBoxRight)+t.e,
            top:t.d*(y-m.actualBoundingBoxAscent)+t.f,bottom:t.d*(y+m.actualBoundingBoxDescent)+t.f,
            viewport:this.canvas.width})
        }
        return original.call(this,text,x,y,...rest)
      }
    },backend)
    await page.goto('http://127.0.0.1/')
    await page.evaluate(()=>window.ready)
    await page.locator('#status').filter({hasText:'Blood / Wasm / '+backend}).waitFor()
    if(anchored) {
      const result=await require('./anchor/replay.cjs')(page,root,lane,backend,readInk)
      assert.deepEqual(errors,[])
      return result
    }
    let ids, wide, reduced
    const receipts=[]
    for (const width of [800,320,180,800]) {
      if (width !== 800 || ids) {
        await page.evaluate(()=>{window.trace=[]})
        await page.setViewportSize({width,height:480})
      }
      await page.waitForFunction(width=>trace.some(row=>row.viewport===width&&row.color==='#00ffff'),width)
      await page.evaluate(()=>new Promise(resolve=>requestAnimationFrame(()=>requestAnimationFrame(resolve))))
      const controls=await page.locator('#access button').evaluateAll(bs=>bs.map(b=>({
        name:b.ariaLabel,id:b.dataset.id,top:b.getBoundingClientRect().top,bottom:b.getBoundingClientRect().bottom
      })).filter(b=>b.name?.startsWith('After ')))
      assert.deepEqual(controls.map(b=>b.name),samples.map(s=>'After '+s.key))
      assert(controls.every(b=>/^[0-9a-f]{16}$/.test(b.id)))
      if (!ids) ids=controls.map(b=>b.id)
      assert.deepEqual(controls.map(b=>b.id),ids)
      receipts.push(controls)
      const rows=await page.evaluate(width=>trace.filter(r=>r.viewport===width),width)
      const ink=await readInk(page)
      for(const [i,s] of samples.entries()){
        // Multiple identical frame paints are allowed; retain each unique
        // actual call, ordered vertically rather than relying on call counts.
        const seen=[...new Map(rows.filter(r=>r.color===s.color).map(r=>[JSON.stringify(r),r])).values()].sort((a,b)=>a.top-b.top)
        assert(seen.length>0,s.key)
        const lineText=seen.map(r=>r.text)
        const upper=i?controls[i-1].bottom+4:8
        const lower=controls[i].top-4
        const right=width-8
        const bands=Object.entries(ink[s.color]??{}).map(([y,x])=>[+y,...x])
        assert(bands.length>0&&bands.every(([y,l,r])=>y>=upper-1&&y<lower+1&&l>=8&&r<=right+1),s.key)
        const inkHeight=Math.max(...bands.map(b=>b[0]))-Math.min(...bands.map(b=>b[0]))+1
        assert(controls[i].top>upper)
        const reconstructed=lineText.join(s.key==='token'?'':s.key==='hard'?'\n':' ')
        if(lane==='parent'&&(s.key==='hard'||width<800)){
          assert.deepEqual(lineText,[s.text],s.key)
          if(s.key!=='hard')assert(seen[0].right>right,s.key)
          // A multi-line box has only one short band of actual colored ink.
          assert(inkHeight<20,s.key+' unexpected multiple bands')
        }else{
          assert.equal(reconstructed,s.text,s.key)
          if(s.key==='hard')assert.deepEqual(lineText,['First','Second'])
          if(s.key!=='hard'&&width<800)assert(seen.length>1,s.key)
          assert(seen.every(r=>r.left>=7.99&&r.right<=right+.02&&r.top>=upper-1&&r.bottom<=lower+1),JSON.stringify({s,seen,upper,lower,right}))
          for(let k=1;k<seen.length;k++) assert(seen[k-1].bottom<=seen[k].top,s.key)
          const last=seen.at(-1)
          assert(last.text.endsWith(s.end))
          // The screenshot must contain the final line's trailing ink, not
          // merely an attempted fillText that was wholly scissored or hidden.
          assert(bands.some(([y,,r])=>y>=last.top-1&&y<=last.bottom+1&&r>=last.right-5),s.key+' final ink missing')
        }
        console.log(lane,backend,width,s.key,JSON.stringify({box:[upper,lower],lines:lineText,inkRight:Math.max(...seen.map(r=>r.right)),inkHeight}))
      }
      if(width===800){
        if(wide) assert.deepEqual(controls,wide)
        else wide=controls
      }
      if(width===320)reduced=controls[0].top
      if(width===180)assert(controls[0].top>reduced)
    }
    assert.deepEqual(errors,[])
    return receipts
  } finally { await page.close() }
}

async function main(){
  const browser=await chromium.launch({executablePath:process.env.CHROME,headless:true,args:['--disable-background-networking','--no-first-run','--enable-gpu','--use-angle=metal']})
  try {
    console.log('Chromium',browser.version())
    for(const backend of ['Canvas 2D','WebGPU']){
      const parent=await replay(browser,'parent',backend)
      assert.deepEqual(await replay(browser,'candidate',backend),parent)
      if(anchored)assert.deepEqual(await replay(browser,'passive',backend),parent)
    }
  } finally { await browser.close() }
}
main().catch(e=>{console.error(e);process.exitCode=1})
