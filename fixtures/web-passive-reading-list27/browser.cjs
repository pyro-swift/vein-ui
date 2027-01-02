const assert=require('node:assert/strict'),path=require('node:path')
const {chromium}=require(process.env.PLAYWRIGHT_MODULE||'playwright-core')
const site=path.resolve(process.argv[2]),oldSite=process.argv[3]?path.resolve(process.argv[3]):null
const oldOnly=process.argv.includes('--old-only')
if(oldOnly)assert(oldSite,'--old-only requires the previous site')
const faults=['unknown','foreign-role','parent','count','duplicate-content','short','foreign-plane']
const phases=[0,1,2,3,4,0]
const idsAt=phase=>phase===0?[1,2]:phase===1?[3,2,1]:[3,1]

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
      window.leaves=[];window.groups=[];window.nameBytes=[];window.paints=[];window.didFault=false
      const instantiate=WebAssembly.instantiate
      WebAssembly.instantiate=async(...args)=>{
        const r=await instantiate.apply(WebAssembly,args),e=(r.instance??r).exports
        if(!e?.read_surface_passive_leaves)return r
        const entries=(a,n)=>Array.from({length:n},(_,i)=>new DataView(e.memory.buffer,a[1]+i*64,64))
        const snapshot=records=>records.map(d=>({id:d.getBigUint64(0,true).toString(16),parent:d.getBigUint64(8,true).toString(16),
          at:d.getUint32(32,true),len:d.getUint32(36,true),pos:d.getUint32(48,true),size:d.getUint32(52,true),
          role:d.getUint8(56),tag:d.getUint16(58,true),ordinal:d.getUint32(60,true)}))
        const exports={...e,
          read_surface_names:(...a)=>{
            const n=e.read_surface_names(...a)
            if(n<=a[2])window.nameBytes=new Uint8Array(e.memory.buffer,a[1],n).slice()
            return n
          },
          read_surface_group_owners:(...a)=>{
            const n=e.read_surface_group_owners(...a)
            if(n&&n<=a[2]){
              const rows=entries(a,n)
              if(window.fault==='foreign-plane'){rows[0].setUint16(58,11,true);window.didFault=true}
              window.groups=snapshot(rows)
            }
            return n
          },
          read_surface_passive_leaves:(...a)=>{
            const n=e.read_surface_passive_leaves(...a)
            if(n&&n<=a[2]){
              const rows=entries(a,n)
              const l=rows.find(d=>d.getUint16(58,true)===11),item=rows.find(d=>d.getUint16(58,true)===12)
              const text=rows.find(d=>d.getUint16(58,true)===13)
              if(l&&item&&window.fault&&window.fault!=='foreign-plane'){
                if(window.fault==='unknown')l.setUint16(58,14,true)
                else if(window.fault==='foreign-role')l.setUint8(56,6)
                else if(window.fault==='parent')item.setBigUint64(8,0n,true)
                else if(window.fault==='count')item.setUint32(52,item.getUint32(52,true)+1,true)
                else if(window.fault==='duplicate-content'){
                  if(!text)throw Error('Missing actual nested text corruption witness')
                  const parent=rows.find(d=>d.getBigUint64(0,true)===text.getBigUint64(8,true))
                  parent.setUint32(32,text.getUint32(32,true),true);parent.setUint32(36,text.getUint32(36,true),true)
                }
                window.didFault=true
                if(window.fault==='short')return n-1
              }
              window.leaves=snapshot(rows)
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
      console.log(backend,'old host rejected passive list tags')
      return
    }
    await page.waitForFunction(b=>document.querySelector('#status').textContent==='Blood / Wasm / '+b,backend)
    const cdp=await page.context().newCDPSession(page)
    const wait=async n=>{
      await page.waitForFunction(value=>window.accepted===value,n)
      await page.evaluate(()=>new Promise(r=>requestAnimationFrame(()=>requestAnimationFrame(r))))
    }
    const focus=async n=>page.getByRole('button',{name:n,exact:true}).focus()
    const active=()=>page.evaluate(()=>document.activeElement?.ariaLabel||document.activeElement?.textContent)
    const key=async(k,n)=>{await page.keyboard.press(k);assert.equal(await active(),n)}
    const advance=async()=>{await focus('Advance');await page.keyboard.press('Enter')}
    const tree=async()=>{
      const nodes=(await cdp.send('Accessibility.getFullAXTree')).nodes
      const map=new Map(nodes.map(n=>[n.nodeId,n])),ordered=[]
      function walk(n){if(!n)return;if(!n.ignored)ordered.push(n);for(const id of n.childIds??[])walk(map.get(id))}
      for(const n of nodes.filter(n=>!n.parentId))walk(n)
      const role=n=>n?.role?.value,name=n=>n?.name?.value??''
      function children(n){return (n.childIds??[]).flatMap(id=>{const c=map.get(id);return !c?[]:c.ignored?children(c):[c]})}
      function descendants(n){return children(n).flatMap(c=>[c,...descendants(c)])}
      return {map,ordered,role,name,children,descendants}
    }
    const dom=()=>page.locator('#access > [data-passive-leaf]').evaluateAll(es=>es.map(e=>{
      const info=n=>({id:n.id,role:n.getAttribute('role'),name:n.getAttribute('aria-label'),text:n.getAttribute('role')==='list'?null:n.textContent,
        pos:n.getAttribute('aria-posinset'),size:n.getAttribute('aria-setsize'),level:n.getAttribute('aria-level'),
        tab:n.getAttribute('tabindex'),pointer:getComputedStyle(n).pointerEvents,children:[...n.children].map(info)})
      return info(e)
    }))
    const ink=async()=>{
      const png=await page.locator('#surface').screenshot()
      return page.evaluate(async data=>{
        const im=new Image();im.src=data;await im.decode()
        const c=document.createElement('canvas');c.width=im.width;c.height=im.height
        const ctx=c.getContext('2d');ctx.drawImage(im,0,0)
        const px=ctx.getImageData(0,0,c.width,c.height).data
        let green=0,magenta=0
        for(let j=0;j<px.length;j+=4){
          const [r,g,b]=px.subarray(j,j+3)
          if(g>128&&r<32&&b<32)green++
          if(r>128&&b>128&&g<32)magenta++
        }
        return {green,magenta}
      },'data:image/png;base64,'+png.toString('base64'))
    }
    await wait(0)
    if(fault){
      await focus('Advance')
      const before=await dom()
      assert.equal(before.filter(n=>n.role==='list').length,2)
      await page.evaluate(f=>{window.fault=f;window.paints=[]},fault)
      await page.keyboard.press('Enter')
      await page.locator('#error').waitFor({state:'visible'})
      assert.equal(await page.evaluate(()=>didFault),true)
      assert.equal(await page.evaluate(()=>accepted),0)
      assert.deepEqual(await dom(),before)
      assert.equal(await page.evaluate(()=>paints.length),0)
      console.log(backend,'refused',fault,await page.locator('#error').textContent())
      return
    }
    const stable=new Map(), receipts=[]
    for(const phase of phases){
      if(receipts.length){await advance();await wait(phase)}
      const actual=await page.evaluate(()=>({
        leaves:leaves.map(({at,len,...r})=>({...r,name:new TextDecoder().decode(nameBytes.slice(at,at+len))})),
        groups:groups.map(({at,len,...r})=>({...r,name:new TextDecoder().decode(nameBytes.slice(at,at+len))}))
      }))
      assert.deepEqual(actual.groups.map(r=>[r.tag,r.name]),[[8,'Action list'],[9,'Action item']])
      const expected=[[0,6,'Ordinary note',0,0,0]],want=idsAt(phase)
      function listRecords(named){
        expected.push([11,3,named?'Reading list':'',0,0,1])
        for(const [i,k] of want.entries()){
          expected.push([12,4,!named&&k===2?'':(named?'Article ':'Note ')+k,i+1,want.length,1])
          if(!named&&k===2)expected.push([13,6,'Note 2',0,0,1])
        }
      }
      if(phase!==3)listRecords(true)
      expected.push([8,5,'Section',0,0,1]) // Authored heading level 4.
      if(phase!==3)listRecords(false)
      expected.push([0,6,'Closing note',0,0,1])
      assert.deepEqual(actual.leaves.map(r=>[r.tag,r.role,r.name,r.pos,r.size,r.ordinal]),expected)
      const mirror=await dom(),lists=mirror.filter(n=>n.role==='list')
      assert.equal(lists.length,phase===3?0:2)
      assert.deepEqual(mirror.map(n=>n.role==='list'?[n.role,n.name]:[n.role,n.text]),[
        [null,'Ordinary note'],...(phase===3?[]:[['list','Reading list']]),['heading','Section'],
        ...(phase===3?[]:[['list',null]]),[null,'Closing note']])
      assert.equal(mirror.find(n=>n.role==='heading').level,'4')
      function passive(n){assert.equal(n.tab,null);assert.equal(n.pointer,'none');for(const c of n.children)passive(c)}
      for(const n of mirror)passive(n)
      for(const [index,l] of lists.entries()){
        const named=index===0
        const listWire=actual.leaves.find(r=>r.tag===11&&r.name===(named?'Reading list':''))
        assert.equal(l.id.endsWith(listWire.id),true)
        assert.equal(l.children.length,want.length)
        const listKey=named?'named':'anonymous'
        if(stable.has(listKey))assert.equal(l.id,stable.get(listKey));else stable.set(listKey,l.id)
        for(const [i,row] of l.children.entries()){
          const k=want[i],name=(named?'Article ':'Note ')+k
          assert.equal(row.role,'listitem');assert.equal(row.name,null);assert.equal(row.text,name)
          assert.equal(row.pos,String(i+1));assert.equal(row.size,String(want.length))
          const wire=actual.leaves.filter(r=>r.tag===12&&r.parent===listWire.id)[i]
          assert.equal(row.id.endsWith(wire.id),true)
          const rowKey=listKey+k
          if(stable.has(rowKey))assert.equal(row.id,stable.get(rowKey));else stable.set(rowKey,row.id)
          if(!named&&k===2){
            assert.equal(row.children.length,1);assert.equal(row.children[0].role,null);assert.equal(row.children[0].text,'Note 2')
            assert.equal(actual.leaves.find(r=>r.tag===13&&r.parent===wire.id).name,'Note 2')
          }else assert.equal(row.children.length,0)
        }
      }
      const {map,ordered,role,name,children,descendants}=await tree()
      const axLists=ordered.filter(n=>role(n)==='list')
      assert.equal(axLists.length,phase===3?1:3)
      const reading=axLists.filter(n=>name(n)!=='Action list')
      assert.deepEqual(reading.map(name),phase===3?[]:['Reading list',''])
      for(const [index,l] of reading.entries()){
        const rows=children(l)
        assert.equal(rows.length,want.length)
        for(const [i,row] of rows.entries()){
          assert.equal(role(row),'listitem')
          assert.equal(row.properties?.find(p=>p.name==='focusable')?.value?.value??false,false)
          assert.deepEqual(descendants(row).filter(n=>role(n)==='StaticText').map(name),[(index===0?'Article ':'Note ')+want[i]])
        }
      }
      const inspect=ordered.find(n=>role(n)==='button'&&name(n)==='Inspect')
      assert(inspect)
      let owner=map.get(inspect.parentId)
      while(owner&&owner.ignored)owner=map.get(owner.parentId)
      assert.equal(role(owner),'listitem')
      let actionList=map.get(owner.parentId)
      while(actionList&&actionList.ignored)actionList=map.get(actionList.parentId)
      assert.equal(role(actionList),'list')
      assert.equal(name(actionList),'Action list')
      const idx=(r,n)=>ordered.findIndex(x=>role(x)===r&&name(x)===n)
      const intro=idx('StaticText','Ordinary note'),adv=idx('button','Advance'),heading=idx('heading','Section'),closing=idx('StaticText','Closing note')
      assert(intro>=0&&intro<adv&&adv<heading&&heading<closing)
      if(phase!==3)assert(adv<idx('list','Reading list')&&idx('list','Reading list')<heading&&heading<idx('list','')&&idx('list','')<closing)
      const painted=await ink()
      if(phase===3){
        assert.equal(painted.green,0)
        assert(painted.magenta>10&&painted.magenta<receipts[2].painted.magenta)
      }else assert(painted.green>10&&painted.magenta>10)
      if(phase===4)assert.deepEqual(painted,receipts[2].painted)
      const controlIds=await page.locator('#access button').evaluateAll(es=>es.map(e=>[e.ariaLabel,e.dataset.id]))
      assert.equal(controlIds.length,3)
      if(receipts.length)assert.deepEqual(controlIds,receipts[0].controlIds)
      receipts.push({painted,controlIds})
      console.log(backend,JSON.stringify({phase,wire:actual,mirror,ax:reading.map(l=>({name:name(l),rows:children(l).map(row=>descendants(row).filter(n=>role(n)==='StaticText').map(name))})),painted,controlIds}))
    }
    await focus('Before surface');await key('Tab','Advance');await key('Tab','Inspect')
    await page.keyboard.press('Enter');await wait(10)
    await key('Tab','Confirm');await page.keyboard.press('Enter');await wait(110)
    await key('Tab','After surface')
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
