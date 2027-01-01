const assert=require('node:assert/strict')
const fs=require('node:fs')
const path=require('node:path')
const http=require('node:http')
const crypto=require('node:crypto')
const {chromium}=require(process.env.PLAYWRIGHT_MODULE||'playwright-core')
const root=path.resolve(process.argv[2]),lanes=['ordinary','font']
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
async function replay(browser,lane,backend){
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
  const stable=new Map(),phases=[]
  async function capture(name,short,long){
    const nodes=(await cdp.send('Accessibility.getFullAXTree')).nodes.filter(n=>!n.ignored)
    const ax=(role,name)=>nodes.find(n=>n.role?.value===role&&n.name?.value===name)
    const rows=[...short,...long],ids={}
    assert.equal(await page.getByRole('listbox').count(),0)
    assert.equal(await page.getByRole('option').count(),0)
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
    phases.push({name,ids,memberships,descendants,domLists:await page.getByRole('list').count(),domItems:await page.getByRole('listitem').count()})
  }
  try{
    await page.goto(origin+'/'+lane+'/index.html'+(lane==='font'?'?font=1':''))
    assert.equal(await page.evaluate(async()=>{window.stopHost=await ready;return stopHost.ready}),'accepted')
    await page.locator('#status').filter({hasText:backend}).waitFor({state:'attached'})
    await waitState(0)
    await capture('initial',[1,2],[14,15])
    const wire=await page.evaluate(async lane=>{
      const {openWindow,loadTextFonts}=await import('./window.js'),{EV}=await import('./abi.js')
      const bytes=await(await fetch('./surface.wasm')).arrayBuffer(),r=document.querySelector('#surface').getBoundingClientRect()
      const fonts=lane==='font'?await loadTextFonts([{face:16,url:'Figtree.ttf',weight:500,range:[300,900]}]):null
      const ui=lane==='font'?await openWindow(bytes,r.width,r.height,true,fonts,1):await openWindow(bytes,r.width,r.height,true,0)
      try{
        const frame=ui.step(1000,EV.tick)
        const actions=frame.controls.filter(c=>c.name.startsWith('Inspect '))
        return {actions:actions.map(c=>({name:c.name,id:c.id.toString(16),parent:c.parent.toString(16),role:c.role,flags:c.flags,choice:c.choice??0})),
          groupOwners:frame.groupOwners?.length??0,semanticOwners:frame.semanticOwners?.length??0}
      }finally{ui.close();fonts?.close()}
    },lane)
    assert.deepEqual(wire.actions.map(a=>a.name),['Inspect 1','Inspect 2','Inspect 14','Inspect 15'])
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
    await hit(button('Dismiss'));await waitState(70)
    await capture('restored',[3,1],[16,17])
    await hit(inspect(16));await waitState(1034)
    // One pointer activation on the real retained virtual row, no duplicate.
    await page.evaluate(()=>new Promise(r=>requestAnimationFrame(()=>requestAnimationFrame(r))))
    assert.equal(await page.evaluate(()=>window.accepted),1034)
    await page.evaluate(()=>stopHost())
    assert.deepEqual(errors,[])
    const missing=phases.flatMap(p=>p.memberships.filter(m=>!m.complete).map(m=>p.name+': '+m.name))
    console.log('OBSERVED',JSON.stringify({lane,backend,phases,wire,missing,actions:2}))
  }finally{await page.close()}
}
;(async()=>{
 await new Promise(resolve=>server.listen(0,'127.0.0.1',resolve))
 const browser=await chromium.launch({executablePath:process.env.CHROME,headless:true,args:['--enable-gpu',...(process.platform==='darwin'?['--use-angle=metal']:[])]})
 try{for(const lane of lanes)for(const backend of ['Canvas 2D','WebGPU'])await replay(browser,lane,backend)}
 finally{await browser.close();server.close()}
})().catch(e=>{console.error(e);server.close();process.exitCode=1})
