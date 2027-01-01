const assert=require('node:assert/strict')
const fs=require('node:fs')
const path=require('node:path')
const http=require('node:http')
const crypto=require('node:crypto')
const {chromium}=require(process.env.PLAYWRIGHT_MODULE||'playwright-core')
const root=path.resolve(process.argv[2]),lanes=['ordinary','font']
const strict=process.argv.includes('--ordinary-lists')
const sources=lanes
const types={js:'text/javascript',wasm:'application/wasm',html:'text/html',wgsl:'text/plain',ttf:'font/ttf'}
for(const lane of sources){
  const dir=path.join(root,lane),manifest=fs.readFileSync(dir+'.sha256','utf8')
  for(const name of fs.readdirSync(dir)){
    const hash=crypto.createHash('sha256').update(fs.readFileSync(path.join(dir,name))).digest('hex')
    assert.ok(manifest.split('\n').includes(hash+'  '+name),lane+'/'+name)
  }
}
const server=http.createServer((req,res)=>{
  const [,lane,file]=new URL(req.url,'http://localhost').pathname.split('/')
  if(!sources.includes(lane)||!/^[a-zA-Z0-9_.-]+$/.test(file||''))return res.writeHead(404).end()
  fs.readFile(path.join(root,lane,file),(err,data)=>{
    if(err)return res.writeHead(404).end()
    res.writeHead(200,{'Content-Type':types[file.split('.').pop()]});res.end(data)
  })
})
async function replay(browser,lane,backend,mixed=false){
  const page=await browser.newPage({viewport:{width:358,height:380},reducedMotion:'reduce'})
  page.setDefaultTimeout(4000)
  const errors=[],cdp=await page.context().newCDPSession(page)
  page.on('pageerror',e=>errors.push(e.message))
  const origin='http://127.0.0.1:'+server.address().port
  await page.route(u=>u.origin!==origin,r=>r.abort())
  if(backend==='Canvas 2D')await page.addInitScript(()=>Object.defineProperty(navigator,'gpu',{value:undefined}))
  const button=name=>page.getByRole('button',{name,exact:true})
  const inspect=n=>button('Inspect '+n)
  async function hit(el){await el.waitFor();const r=await el.boundingBox();assert.ok(r);await page.mouse.click(r.x+r.width/2,r.y+r.height/2)}
  const waitState=n=>page.waitForFunction(n=>window.accepted===n,n)
  const at=async el=>assert.equal(await el.evaluate(e=>e===document.activeElement),true)
  const stable=new Map(),stableRows=new Map(),stableLists=new Map(),phases=[]
  async function capture(name,short,long,choiceOpen=false){
    const nodes=(await cdp.send('Accessibility.getFullAXTree')).nodes.filter(n=>!n.ignored)
    const ax=(role,name)=>nodes.find(n=>n.role?.value===role&&n.name?.value===name)
    const rows=[...short,...long],ids={}
    assert.equal(await page.getByRole('listbox').count(),choiceOpen?1:0)
    assert.equal(await page.getByRole('option').count(),choiceOpen?1:0)
    const descendants=[]
    for(const key of rows){
      const action=inspect(key)
      assert.equal(await action.count(),1)
      assert.equal(await action.isDisabled(),key===2)
      assert.equal(await action.getAttribute('aria-selected'),null)
      assert.equal(await action.getAttribute('aria-pressed'),null)
      const id=await action.getAttribute('data-id')
      assert.ok(id)
      if(stable.has(key))assert.equal(id,stable.get(key),'action key changed on reorder')
      stable.set(key,id);ids[key]=id
      const a=ax('button','Inspect '+key);assert.ok(a)
      const item=nodes.find(n=>n.nodeId===a.parentId)
      const list=nodes.find(n=>n.nodeId===item?.parentId)
      descendants.push({key,action:a.name.value,parentRole:item?.role?.value,parentName:item?.name?.value,
        listRole:list?.role?.value,listName:list?.name?.value})
    }
    for(const key of [1,2,3,14,15,16,17].filter(k=>!rows.includes(k)))assert.equal(await inspect(key).count(),0,'stale unmounted control '+key)
    const memberships=[['Nearby items',short],['More items',long]].map(([name,items])=>{
      const list=ax('list',name)
      const complete=!!list&&items.every(key=>descendants.some(d=>d.key===key&&d.parentRole==='listitem'&&d.parentName==='Item '+key&&d.listRole==='list'&&d.listName===name))
      return {name,present:!!list,complete}
    })
    if(strict){
      assert.ok(memberships.every(m=>m.complete),JSON.stringify(memberships))
      assert.equal(await page.getByRole('list').count(),2)
      assert.equal(await page.getByRole('listitem').count(),rows.length)
      for(const [title,keys,positions,size] of [
        ['Nearby items',short,short.map((_,i)=>i+1),short.length],
        ['More items',long,long.map(k=>k-9),100]
      ]){
        const list=page.getByRole('list',{name:title,exact:true})
        const listId=await list.getAttribute('id')
        assert.ok(listId)
        if(stableLists.has(title))assert.equal(listId,stableLists.get(title))
        stableLists.set(title,listId)
        const rowIds=[],axRowIds=[]
        for(const [i,key] of keys.entries()){
          const row=page.getByRole('listitem',{name:'Item '+key,exact:true})
          const rowId=await row.getAttribute('id')
          assert.ok(rowId)
          if(stableRows.has(key))assert.equal(rowId,stableRows.get(key))
          stableRows.set(key,rowId);rowIds.push(rowId)
          const a=ax('listitem','Item '+key);assert.ok(a)
          axRowIds.push(a.nodeId)
          assert.equal(await row.getAttribute('aria-posinset'),String(positions[i]))
          assert.equal(await row.getAttribute('aria-setsize'),String(size))
          assert.equal(await row.getAttribute('aria-owns'),await inspect(key).getAttribute('id'))
          assert.equal(await row.getAttribute('aria-selected'),null)
          assert.equal(await row.evaluate(e=>e.tabIndex),-1)
        }
        assert.equal(await list.getAttribute('aria-owns'),rowIds.join(' '))
        assert.equal(await list.getAttribute('aria-multiselectable'),null)
        assert.equal(await list.evaluate(e=>e.tabIndex),-1)
        assert.deepEqual(ax('list',title).childIds,axRowIds)
      }
      for(const key of [1,2,3,14,15,16,17].filter(k=>!rows.includes(k))) {
        assert.equal(await page.getByRole('listitem',{name:'Item '+key,exact:true}).count(),0)
      }
    }
    phases.push({name,ids,memberships,descendants,domLists:await page.getByRole('list').count(),domItems:await page.getByRole('listitem').count()})
  }
  try{
    await page.goto(origin+'/'+lane+'/index.html?'+(lane==='font'?'font=1&':'')+(mixed?'mixed=1':''))
    assert.equal(await page.evaluate(async()=>{window.stopHost=await ready;return stopHost.ready}),'accepted')
    await page.locator('#status').filter({hasText:backend}).waitFor({state:'attached'})
    await waitState(0)
    await capture('initial',[1,2],[14,15])
    const wire=await page.evaluate(async ({lane,mixed,strict})=>{
      const {openWindow,loadTextFonts}=await import('./window.js'),{EV}=await import('./abi.js')
      const bytes=await(await fetch('./surface.wasm')).arrayBuffer(),r=document.querySelector('#surface').getBoundingClientRect()
      const fonts=lane==='font'?await loadTextFonts([{face:16,url:'Figtree.ttf',weight:500,range:[300,900]}]):null
      const init=(lane==='font'?1:0)+(mixed?2:0)
      const ui=lane==='font'?await openWindow(bytes,r.width,r.height,true,fonts,init):await openWindow(bytes,r.width,r.height,true,init)
      try{
        const frame=ui.step(1000,EV.tick)
        const actions=frame.controls.filter(c=>c.name.startsWith('Inspect '))
        let refusals=0
        if(strict){
          const {semantics}=await import('./host.js')
          const access=document.createElement('div'),overlay=document.createElement('div')
          const sync=semantics(access,overlay,()=>{throw Error('unexpected dispatch')},()=>{throw Error('unexpected edit')})
          const check=(cond,msg)=>{if(!cond)throw Error(msg)}
          const owners=frame.groupOwners,rows=owners.filter(m=>m.choice===9),lists=owners.filter(m=>m.choice===8)
          const plan=sync.prepare(frame),item=rows[0],list=lists[0]
          check(rows.length===4&&lists.length===2&&owners.length===6,'raw owner records')
          check(plan.groups.size===6&&plan.members.size===4,'ordinary plan')
          check(actions.every(c=>rows.some(m=>m.id===c.parent)),'real parents')
          check(rows.every(m=>m.role===4&&m.posInSet>0&&m.setSize>=m.posInSet),'row wire data')
          check(lists.every(m=>m.role===3&&m.posInSet===0&&m.setSize===0),'list wire data')
          check(!!plan.triggers?.size===mixed,'legacy selector coexistence')
          const refuse=changed=>{
            let rejected=false
            try{sync.prepare(changed)}catch(e){
              if(!/Invalid (ordinary list|passive group|semantic owner) relation/.test(String(e)))throw e
              rejected=true
            }
            check(rejected,'malformed list relation was accepted');refusals++
          }
          const replace=(old,delta)=>({...frame,groupOwners:owners.map(m=>m===old?{...m,...delta}:m)})
          refuse({...frame,groupOwners:[...owners,item]})
          refuse({...frame,groupOwners:[...owners,list]})
          refuse({...frame,groupOwners:owners.filter(m=>m!==list)})
          refuse(replace(item,{posInSet:0}))
          refuse(replace(item,{setSize:0}))
          refuse(replace(item,{setSize:item.setSize+1}))
          refuse(replace(item,{id:item.id^1n}))
          refuse(replace(item,{flags:item.flags|128}))
          refuse(replace(item,{flags:item.flags|16}))
          refuse(replace(item,{parent:item.id}))
          refuse(replace(list,{id:actions[0].id}))
          refuse(replace(list,{role:0}))
          refuse(replace(item,{choice:10}))
          refuse({...frame,controls:frame.controls.map(c=>c.parent===item.id?{...c,listAutocomplete:true}:c)})
          if(mixed)refuse({...frame,groupOwners:[...owners,frame.semanticOwners[0]]})
          const mode=lane==='font'?5:4
          const mixedRows=lane==='font'?await openWindow(bytes,r.width,r.height,true,fonts,mode):await openWindow(bytes,r.width,r.height,true,mode)
          try{
            const other=mixedRows.step(1000,EV.tick)
            const byName=name=>other.controls.find(c=>c.name===name)
            const mixedPlan=sync.prepare(other)
            const mark=byName('Mark 1'),first=byName('Inspect 1'),extra=byName('Extra 14'),inspect14=byName('Inspect 14')
            check(mark&&first&&mark.parent===first.parent&&(mark.flags&16),'actual selectable sibling')
            check(!mixedPlan.groups.has(first.parent)&&!mixedPlan.members.has(first.id)&&!mixedPlan.members.has(mark.id),'partially claimed mixed row')
            check(extra&&inspect14&&extra.parent===inspect14.parent&&mixedPlan.groups.get(extra.parent).children.length===2,'multi-action direct row')
            check(mixedPlan.groups.size===5&&mixedPlan.members.size===4,'mixed row refused, remaining rows witnessed')
          }finally{mixedRows.close()}
          check(!access.children.length&&!overlay.children.length,'preparation mutated DOM')
          sync.destroy()
        }
        return {actions:actions.map(c=>({name:c.name,id:c.id.toString(16),parent:c.parent.toString(16),role:c.role,flags:c.flags,choice:c.choice??0})),
          groupOwners:frame.groupOwners?.length??0,semanticOwners:frame.semanticOwners?.length??0,refusals}
      }finally{ui.close();fonts?.close()}
    },{lane,mixed,strict})
    assert.deepEqual(wire.actions.map(a=>a.name),['Inspect 1','Inspect 2','Inspect 14','Inspect 15'])
    if(strict){
      assert.equal(wire.groupOwners,6)
      assert.equal(wire.refusals,mixed?15:14)
      assert.equal(wire.semanticOwners,mixed?1:0)
      for(const a of wire.actions)assert.ok(stableRows.get(Number(a.name.slice(8))).endsWith('-'+a.parent))
    }
    assert.equal(new Set(wire.actions.map(a=>a.parent)).size,4,'stable row ancestry is not a shared anonymous parent')
    for(const a of wire.actions){
      assert.equal(a.choice,0)
      assert.equal(a.id.padStart(16,'0'),stable.get(Number(a.name.slice(8))))
    }
    await inspect(1).focus();await page.keyboard.press('Tab');await at(inspect(14))
    await hit(button('Advance'));await waitState(1)
    await capture('insert-reorder',[3,2,1],[15,16])
    await inspect(3).focus();await page.keyboard.press('Tab');await at(inspect(1))
    await page.keyboard.press('Enter');await waitState(69)
    await hit(button('Advance'));await waitState(70)
    await capture('remove',[3,1],[16,17])
    await hit(button('Cover'));await waitState(8262)
    await button('Dismiss').waitFor()
    for(const key of [1,2,3,14,15,16,17])assert.equal(await inspect(key).count(),0)
    assert.equal(await page.getByRole('list',{name:'Nearby items',exact:true}).count(),0)
    assert.equal(await page.getByRole('list',{name:'More items',exact:true}).count(),0)
    if(strict)assert.equal(await page.locator('[role="listitem"]').count(),0)
    await hit(button('Dismiss'));await waitState(70)
    await capture('restored',[3,1],[16,17])
    await hit(inspect(16));await waitState(1034)
    // One pointer activation on the real retained virtual row, no duplicate.
    await page.evaluate(()=>new Promise(r=>requestAnimationFrame(()=>requestAnimationFrame(r))))
    assert.equal(await page.evaluate(()=>window.accepted),1034)
    if(strict){
      await hit(button('Advance'));await waitState(1032)
      await capture('reinsert',[1,2],[14,15])
      if(mixed){
        const combo=page.getByRole('combobox',{name:'Choose',exact:true})
        assert.equal(await combo.getAttribute('aria-expanded'),'false')
        await combo.focus();await page.keyboard.press('ArrowDown');await waitState(17416)
        const list=page.getByRole('listbox',{name:'Choices',exact:true})
        assert.equal(await combo.getAttribute('aria-controls'),await list.getAttribute('id'))
        await capture('choice-open',[1,2],[14,15],true)
        await at(page.getByRole('option',{name:'Choice',exact:true}))
        await page.keyboard.press('Enter');await waitState(33800)
        const selected=page.getByRole('combobox',{name:'Selected',exact:true})
        await at(selected);assert.equal(await selected.getAttribute('aria-expanded'),'false')
        await capture('choice-pick',[1,2],[14,15])
      }
    }
    await page.evaluate(()=>stopHost())
    assert.deepEqual(errors,[])
    const missing=phases.flatMap(p=>p.memberships.filter(m=>!m.complete).map(m=>p.name+': '+m.name))
    if(strict)assert.equal(missing.length,0)
    console.log(strict?'PASS':'OBSERVED',JSON.stringify({lane,backend,mixed,phases,wire,missing,actions:2}))
  }finally{await page.close()}
}
;(async()=>{
 await new Promise(resolve=>server.listen(0,'127.0.0.1',resolve))
 const browser=await chromium.launch({executablePath:process.env.CHROME,headless:true,args:['--enable-gpu',...(process.platform==='darwin'?['--use-angle=metal']:[])]})
 try{
   for(const lane of lanes)for(const backend of ['Canvas 2D','WebGPU'])await replay(browser,lane,backend,strict)
   if(strict)await replay(browser,'ordinary','Canvas 2D',false)
 }
 finally{await browser.close();server.close()}
})().catch(e=>{console.error(e);server.close();process.exitCode=1})
