const assert=require('node:assert/strict'),path=require('node:path')
const {chromium}=require(process.env.PLAYWRIGHT_MODULE||'playwright-core')
const site=path.resolve(process.argv[2]),oldSite=process.argv[3]?path.resolve(process.argv[3]):null
const titles=new Set(['Intro note','Same title','Unlevelled title','Invalid level','Conflicting title','Sample image','Advance','Confirm'])
const phases=[0,1,2,3,4,5,0]
const faults=['unknown','foreign-role','set-field','short','foreign-plane']
const oldOnly=process.argv.includes('--old-only')
if(oldOnly)assert(oldSite,'--old-only requires the previous site')

async function replay(browser,backend,fault=null,old=false){
  const page=await browser.newPage({viewport:{width:480,height:500},deviceScaleFactor:1,reducedMotion:'reduce'})
  page.setDefaultTimeout(5000)
  const errors=[];page.on('pageerror',e=>errors.push(e.message))
  try{
    await page.route('**/*',route=>{
      const {origin,pathname}=new URL(route.request().url())
      if(origin!=='http://127.0.0.1')return route.abort()
      if(pathname==='/')return route.fulfill({path:path.join(site,'index.html')})
      if(!/^\/[\w-]+\.(js|ttf|wasm|wgsl)$/.test(pathname))return route.abort()
      return route.fulfill({path:path.join(old&&pathname.endsWith('.js')?oldSite:site,pathname)})
    })
    await page.addInitScript(backend=>{
      if(backend==='Canvas 2D')Object.defineProperty(navigator,'gpu',{value:undefined})
      window.leaves=[];window.paints=[];window.nameBytes=[];window.didFault=false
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
          read_surface_group_owners:(...a)=>{
            const n=e.read_surface_group_owners(...a)
            if(n&&n<=a[2]&&window.fault==='foreign-plane'){
              // Tag 10 means level 6 only in the passive-leaf plane. A named
              // Group record cannot be read as an authored heading.
              const d=new DataView(e.memory.buffer,a[1],64)
              d.setUint16(58,10,true);window.didFault=true
            }
            return n
          },
          read_surface_passive_leaves:(...a)=>{
            const n=e.read_surface_passive_leaves(...a)
            if(n&&n<=a[2]){
              const records=Array.from({length:n},(_,i)=>new DataView(e.memory.buffer,a[1]+i*64,64))
              const h=records.find(d=>d.getUint8(56)===5&&d.getUint16(58,true)>=5)
              if(h&&window.fault&&window.fault!=='foreign-plane'){
                if(fault==='unknown')h.setUint16(58,11,true)
                else if(fault==='foreign-role')h.setUint8(56,6)
                else if(fault==='set-field')h.setUint32(48,1,true)
                window.didFault=true
                if(fault==='short')return n-1
              }
              window.leaves=records.map(d=>({id:d.getBigUint64(0,true).toString(16),role:d.getUint8(56),
                tag:d.getUint16(58,true),at:d.getUint32(32,true),len:d.getUint32(36,true),
                pos:d.getUint32(48,true),size:d.getUint32(52,true)}))
            }
            return n
          }}
        return r.instance?{...r,instance:{exports}}:{exports}
      }
      const fill=CanvasRenderingContext2D.prototype.fillText
      CanvasRenderingContext2D.prototype.fillText=function(text,...args){paints.push(text);return fill.call(this,text,...args)}
    },backend)
    await page.goto('http://127.0.0.1/')
    await page.evaluate(()=>window.ready)
    if(old){
      await page.locator('#error').filter({hasText:'Invalid semantic owner kind'}).waitFor({state:'visible'})
      assert.equal(await page.evaluate(()=>window.accepted),undefined)
      assert.equal(await page.locator('[data-passive-leaf]').count(),0)
      console.log(backend,'old host rejected explicit heading tags')
      return
    }
    await page.waitForFunction(b=>document.querySelector('#status').textContent==='Blood / Wasm / '+b,backend)
    const cdp=await page.context().newCDPSession(page)
    const wait=async phase=>{
      await page.waitForFunction(p=>window.accepted===p,phase)
      await page.evaluate(()=>new Promise(r=>requestAnimationFrame(()=>requestAnimationFrame(r))))
    }
    const focus=async n=>page.getByRole('button',{name:n,exact:true}).focus()
    const active=()=>page.evaluate(()=>document.activeElement?.ariaLabel||document.activeElement?.textContent)
    const advance=async()=>{await focus('Advance');await page.keyboard.press('Enter')}
    const key=async(k,n)=>{await page.keyboard.press(k);assert.equal(await active(),n)}
    const dom=()=>page.locator('#access [data-passive-leaf]').evaluateAll(es=>es.map(e=>({
      id:e.id,name:e.getAttribute('aria-label')||e.textContent,role:e.getAttribute('role'),
      level:e.getAttribute('aria-level'),tab:e.getAttribute('tabindex'),pointer:getComputedStyle(e).pointerEvents
    })))
    const ax=async()=>{
      const nodes=(await cdp.send('Accessibility.getFullAXTree')).nodes
      const map=new Map(nodes.map(n=>[n.nodeId,n])),out=[]
      function walk(n,inside=false){
        if(!n)return
        const role=n.role?.value,name=n.name?.value,heading=role==='heading'&&!n.ignored
        if(!inside&&!n.ignored&&titles.has(name)&&['heading','StaticText','image','button'].includes(role)){
          out.push({name,role,level:n.properties?.find(p=>p.name==='level')?.value?.value??null,
            focusable:n.properties?.find(p=>p.name==='focusable')?.value?.value??false})
        }
        for(const c of n.childIds??[])walk(map.get(c),inside||heading)
      }
      for(const n of nodes.filter(n=>!n.parentId))walk(n)
      return out
    }
    const screenshotInk=async()=>{
      const png=await page.locator('#surface').screenshot()
      return page.evaluate(async data=>{
        const im=new Image();im.src=data;await im.decode()
        const c=document.createElement('canvas');c.width=im.width;c.height=im.height
        const ctx=c.getContext('2d');ctx.drawImage(im,0,0)
        const px=ctx.getImageData(0,0,c.width,c.height).data
        const counts=Array(6).fill(0)
        for(let j=0;j<px.length;j+=4){
          if(px[j+1]<=128||px[j]>32||px[j+2]>32)continue
          const row=Math.floor((Math.floor(j/4/c.width)-36)/28)
          if(row>=0&&row<6)counts[row]++
        }
        return counts
      },'data:image/png;base64,'+png.toString('base64'))
    }
    await wait(0)
    if(fault){
      await focus('Advance')
      const before=await dom(),oldAX=await ax()
      assert(before.some(r=>r.name==='Same title'&&r.level==='2'))
      await page.evaluate(f=>{window.fault=f;window.paints=[]},fault)
      await page.keyboard.press('Enter')
      await page.locator('#error').waitFor({state:'visible'})
      assert.equal(await page.evaluate(()=>didFault),true)
      assert.equal(await page.evaluate(()=>accepted),0)
      assert.deepEqual(await dom(),before)
      assert.deepEqual(await ax(),oldAX)
      assert.equal(await page.evaluate(()=>paints.length),0)
      console.log(backend,'refused',fault,await page.locator('#error').textContent())
      return
    }
    const ids=[]
    let initialDom,initialInk
    for(const phase of phases){
      if(initialDom){await advance();await wait(phase)}
      const actual=await page.evaluate(()=>leaves.map(({at,len,...r})=>({...r,name:new TextDecoder().decode(nameBytes.slice(at,at+len))})))
      const expected=[{name:'Intro note',role:6,tag:0}]
      const levels=[]
      for(let i=1;i<=6;i++){
        if(i===2&&phase===5)continue
        const explicit=i===2&&phase===2?null:i===2&&phase===4?null:i===2&&phase===1?6:i
        const role=i===2&&phase===4?6:5
        expected.push({name:'Same title',role,tag:explicit===null?0:explicit+4})
        levels.push({name:'Same title',role:role===5?'heading':'StaticText',level:role===5?(explicit??2):null})
      }
      expected.push({name:'Unlevelled title',role:5,tag:0},{name:'Invalid level',role:6,tag:0},{name:'Sample image',role:13,tag:0})
      assert.deepEqual(actual.map(({name,role,tag})=>({name,role,tag})),expected)
      assert(actual.every(r=>!r.pos&&!r.size))
      const mirror=await dom(),tree=await ax()
      assert.deepEqual(mirror.map(r=>[r.name,r.role,r.level]),expected.map(r=>[r.name,r.role===5?'heading':r.role===13?'img':null,r.tag?String(r.tag-4):null]))
      assert(mirror.every(r=>r.tab===null&&r.pointer==='none'))
      assert.deepEqual(tree.map(({name,role,level})=>({name,role,level})),[
        {name:'Intro note',role:'StaticText',level:null},...levels,{name:'Unlevelled title',role:'heading',level:2},
        {name:'Invalid level',role:'StaticText',level:null},{name:'Sample image',role:'image',level:null},
        {name:'Advance',role:'button',level:null},{name:'Confirm',role:'button',level:null}])
      assert(tree.filter(r=>r.role!=='button').every(r=>!r.focusable))
      const ink=await screenshotInk()
      assert(ink.every((n,i)=>i===1&&phase===5?n===0:n>10))
      if(!initialInk)initialInk=ink
      if(phase!==5)assert.deepEqual(ink,initialInk)
      if(!initialDom){initialDom=mirror;ids.push(...actual.map(r=>r.id))}
      else {
        assert.deepEqual(actual.map(r=>r.id),ids.filter((_,i)=>!(phase===5&&i===2)))
        assert.equal(await active(),'Advance')
      }
      console.log(backend,JSON.stringify({phase,wire:actual,ax:tree,ink,mirror}))
    }
    await focus('Before surface');await key('Tab','Advance');await key('Tab','Confirm');await key('Tab','After surface')
    await key('Shift+Tab','Confirm');await page.keyboard.press('Enter');await wait(6)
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
      if(!oldOnly){
        await replay(browser,backend)
        for(const fault of faults)await replay(browser,backend,fault)
      }
      if(oldSite)await replay(browser,backend,null,true)
    }
  }finally{await browser.close()}
}
main().catch(e=>{console.error(e);process.exitCode=1})
