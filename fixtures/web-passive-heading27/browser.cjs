const assert=require('node:assert/strict')
const path=require('node:path')
const {chromium}=require(process.env.PLAYWRIGHT_MODULE||'playwright-core')
const site=path.resolve(process.argv[2])
const present=process.argv.includes('--present')
const names=['Intro note','Section title','Updated title','Ordinary title','Hidden title','Sample image','Advance','Confirm']

async function replay(browser,backend,fault=false){
  const page=await browser.newPage({viewport:{width:480,height:360},deviceScaleFactor:1,reducedMotion:'reduce'})
  page.setDefaultTimeout(5000)
  const errors=[];page.on('pageerror',e=>errors.push(e.message))
  await page.route('**/*',route=>{
    const {origin,pathname}=new URL(route.request().url())
    if(origin!=='http://127.0.0.1')return route.abort()
    if(pathname==='/')return route.fulfill({path:path.join(site,'index.html')})
    if(!/^\/[\w-]+\.(js|ttf|wasm|wgsl)$/.test(pathname))return route.abort()
    return route.fulfill({path:path.join(site,pathname)})
  })
  await page.addInitScript(backend=>{
    if(backend==='Canvas 2D')Object.defineProperty(navigator,'gpu',{value:undefined})
    window.paints=[];window.leaves=[];window.nameBytes=[]
    const instantiate=WebAssembly.instantiate
    WebAssembly.instantiate=async(...args)=>{
      const r=await instantiate.apply(WebAssembly,args),e=(r.instance??r).exports
      if(!e?.read_surface_passive_leaves)return r
      const exports={...e,
        read_surface_names:(...a)=>{
          const n=e.read_surface_names(...a)
          if(n<=a[2])window.nameBytes=new Uint8Array(e.memory.buffer,a[1],n).slice()
          return n
        },
        read_surface_passive_leaves:(...a)=>{
          const n=e.read_surface_passive_leaves(...a)
          if(n<=a[2]){
            // The existing A11yNode ABI, 64 bytes. Never synthesize a level.
            window.leaves=Array.from({length:n},(_,i)=>{
              const d=new DataView(e.memory.buffer,a[1]+i*64,64)
              return {id:d.getBigUint64(0,true).toString(16),role:d.getUint8(56),at:d.getUint32(32,true),
                len:d.getUint32(36,true),position:d.getUint32(48,true),size:d.getUint32(52,true)}
            })
          }
          return window.shortLeaves&&n?n-1:n
        }}
      return r.instance?{...r,instance:{exports}}:{exports}
    }
    const fill=CanvasRenderingContext2D.prototype.fillText
    CanvasRenderingContext2D.prototype.fillText=function(text,...args){
      paints.push(text);return fill.call(this,text,...args)
    }
  },backend)
  const focus=async n=>page.getByRole('button',{name:n,exact:true}).focus()
  const active=()=>page.evaluate(()=>document.activeElement?.ariaLabel||document.activeElement?.textContent)
  const key=async(k,n)=>{await page.keyboard.press(k);assert.equal(await active(),n)}
  const hit=async n=>{const b=await page.getByRole('button',{name:n,exact:true}).boundingBox();assert(b);await page.mouse.click(b.x+b.width/2,b.y+b.height/2)}
  const wait=async state=>{
    await page.waitForFunction(n=>window.accepted===n,state)
    await page.evaluate(()=>new Promise(r=>requestAnimationFrame(()=>requestAnimationFrame(r))))
  }
  try{
    await page.goto('http://127.0.0.1/')
    await page.evaluate(()=>window.ready)
    await page.waitForFunction(b=>document.querySelector('#status').textContent==='Blood / Wasm / '+b,backend)
    const cdp=await page.context().newCDPSession(page)
    const snapshot=async phase=>{
      const title=['Section title','Updated title','Ordinary title','Hidden title'][phase]
      const wire=await page.evaluate(()=>leaves.map(({id,role,position,size,at,len})=>({
        id,role,position,size,name:new TextDecoder().decode(nameBytes.slice(at,at+len))
      })))
      const expectWire=[[6,'Intro note'],...(phase===3?[]:phase===2?[[6,title]]:present?[[5,title]]:[]),[13,'Sample image']]
      assert.deepEqual(wire.map(r=>[r.role,r.name]),expectWire)
      assert(wire.every(r=>!r.position&&!r.size))
      const ax=(await cdp.send('Accessibility.getFullAXTree')).nodes
      const map=new Map(ax.map(n=>[n.nodeId,n])),ordered=[]
      function walk(n,headingOwner=false){
        if(!n)return
        const role=n.role?.value,name=n.name?.value
        // The StaticText descendant of a heading is its text, not a second
        // semantic owner. Record the heading's own name and reported level.
        const heading=role==='heading'&&!n.ignored
        if(!n.ignored&&names.includes(name)&&!headingOwner&&['StaticText','image','button','heading'].includes(role)){
          ordered.push({role,name,level:n.properties?.find(p=>p.name==='level')?.value?.value??null,
            focusable:n.properties?.find(p=>p.name==='focusable')?.value?.value??false})
        }
        for(const child of n.childIds??[])walk(map.get(child),headingOwner||heading)
      }
      for(const n of ax.filter(n=>!n.parentId))walk(n)
      const expectAX=[['StaticText','Intro note'],...(phase===3?[]:phase===2?[['StaticText',title]]:present?[['heading',title]]:[]),
        ['image','Sample image'],['button','Advance'],['button','Confirm']]
      assert.deepEqual(ordered.map(r=>[r.role,r.name]),expectAX)
      assert(ordered.filter(r=>r.role!=='button').every(r=>!r.focusable))
      const leafDOM=await page.locator('#access [data-passive-leaf]').evaluateAll(es=>es.map(e=>({
        name:e.getAttribute('aria-label')||e.textContent,tag:e.tagName,role:e.getAttribute('role'),
        level:e.getAttribute('aria-level'),tab:e.getAttribute('tabindex'),pointer:getComputedStyle(e).pointerEvents
      })))
      assert.equal(leafDOM.length,expectWire.length)
      assert(leafDOM.every(e=>e.tab===null&&e.level===null&&e.pointer==='none'&&e.tag!=='BUTTON'&&e.tag!=='INPUT'))
      const paint=await page.evaluate(()=>paints.slice())
      assert(paint.includes('Intro note')&&paint.includes('Advance')&&paint.includes('Confirm'))
      if(phase!==3)assert(paint.includes(title))
      const png=await page.locator('#surface').screenshot()
      const ink=await page.evaluate(async data=>{
        const im=new Image();im.src=data;await im.decode()
        const c=document.createElement('canvas');c.width=im.width;c.height=im.height
        const ctx=c.getContext('2d');ctx.drawImage(im,0,0)
        const pixels=ctx.getImageData(0,0,c.width,c.height).data
        let green=0,blue=0
        for(let j=0;j<pixels.length;j+=4){
          const [r,g,b]=pixels.subarray(j,j+3)
          if(g>128&&r<32&&b<32)green++
          if(b>180&&r<30&&g<30)blue++
        }
        return {green,blue}
      },'data:image/png;base64,'+png.toString('base64'))
      assert.equal(ink.green>10,phase!==3);assert(ink.blue>100)
      const ids=await page.locator('#access button').evaluateAll(bs=>bs.map(b=>[b.ariaLabel,b.dataset.id]))
      assert.equal(ids.length,2)
      console.log(backend,JSON.stringify({phase,wire,ax:ordered,leafDOM,ink,ids}))
      return {wire,ids,ink}
    }
    await wait(0)
    if(fault){
      await focus('Advance')
      const before=await page.locator('#access [data-passive-leaf]').evaluateAll(es=>es.map(e=>e.getAttribute('aria-label')||e.textContent))
      await page.evaluate(()=>{window.shortLeaves=true})
      await page.keyboard.press('Enter')
      await page.locator('#error').filter({hasText:'Incomplete semantic owner plane'}).waitFor({state:'visible'})
      assert.equal(await page.evaluate(()=>accepted),0)
      assert.equal(await page.getByText('Updated title',{exact:true}).count(),0)
      assert.equal(await page.getByRole('heading',{name:'Updated title'}).count(),0)
      // The previous accepted snapshot may remain visible. No rejected
      // name or paint can escape into it.
      assert.deepEqual(await page.locator('#access [data-passive-leaf]').evaluateAll(es=>es.map(e=>e.getAttribute('aria-label')||e.textContent)),before)
      assert(!(await page.evaluate(()=>paints.includes('Updated title'))))
      console.log(backend,'incomplete leaf transfer refused; previous accepted names',JSON.stringify(before))
      return
    }
    const initial=await snapshot(0)
    let titleId=initial.wire.find(r=>r.name==='Section title')?.id
    for(const phase of [1,2,3,0]){
      await page.evaluate(()=>{window.paints=[]})
      await hit('Advance');await wait(phase)
      const receipt=await snapshot(phase)
      assert.deepEqual(receipt.ids,initial.ids)
      assert.equal(await active(),'Advance')
      const id=receipt.wire.find(r=>r.name===['Section title','Updated title','Ordinary title','Hidden title'][phase])?.id
      if(present&&phase!==3)assert.equal(id,titleId)
      if(phase===2)assert(id)
    }
    for(const width of [240,480]){
      await page.evaluate(()=>{window.paints=[]})
      await page.setViewportSize({width,height:360})
      await page.waitForFunction(w=>document.querySelector('#labels').width===w&&paints.includes('Section title'),width)
      await wait(0)
      assert.deepEqual((await snapshot(0)).ids,initial.ids)
      assert.equal(await active(),'Advance')
    }
    await focus('Before surface');await key('Tab','Advance');await key('Tab','Confirm');await key('Tab','After surface')
    await key('Shift+Tab','Confirm');await page.keyboard.press('Enter');await wait(4)
    assert.equal(await active(),'Confirm')
    assert.deepEqual(errors,[])
    await page.evaluate(async()=>{const stop=await ready;stop()})
    assert.equal(await page.locator('#access [data-passive-leaf],#access button').count(),0)
  }finally{await page.close()}
}
async function main(){
  const browser=await chromium.launch({executablePath:process.env.CHROME,headless:true,args:['--disable-background-networking','--no-first-run','--enable-gpu','--use-angle=metal']})
  try{
    console.error('Chromium '+browser.version())
    for(const backend of ['Canvas 2D','WebGPU']){
      await replay(browser,backend)
      await replay(browser,backend,true)
    }
  }finally{await browser.close()}
}
main().catch(e=>{console.error(e);process.exitCode=1})
