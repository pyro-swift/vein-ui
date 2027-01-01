const assert=require('node:assert/strict')
const fs=require('node:fs')
const http=require('node:http')
const path=require('node:path')
const crypto=require('node:crypto')
const {chromium}=require(process.env.PLAYWRIGHT_MODULE||'playwright-core')
const root=path.resolve(process.argv[2])
const lanes=(process.argv[3]||'parent,candidate,control,compat').split(',')
const types={js:'text/javascript',wasm:'application/wasm',html:'text/html',wgsl:'text/plain'}
for(const lane of lanes){
  const dir=path.join(root,lane), manifest=fs.readFileSync(dir+'.sha256','utf8')
  for(const name of fs.readdirSync(dir)){
    const hash=crypto.createHash('sha256').update(fs.readFileSync(path.join(dir,name))).digest('hex')
    assert.ok(manifest.split('\n').includes(hash+'  '+name),lane+'/'+name)
  }
}
const server=http.createServer((req,res)=>{
  const [,lane,file]=new URL(req.url,'http://localhost').pathname.split('/')
  if(!lanes.includes(lane)||!/^[a-zA-Z0-9_.-]+$/.test(file||''))return res.writeHead(404).end()
  fs.readFile(path.join(root,lane,file),(err,data)=>{
    if(err)return res.writeHead(404).end()
    res.writeHead(200,{'Content-Type':types[file.split('.').pop()]});res.end(data)
  })
})
async function replay(b,backend,width,lane){
  const page=await b.newPage({viewport:{width,height:600},reducedMotion:'reduce'})
  page.setDefaultTimeout(5000)
  const cdp=await page.context().newCDPSession(page), errors=[]
  page.on('pageerror',e=>errors.push(e.message))
  const origin='http://127.0.0.1:'+server.address().port
  await page.route(u=>u.origin!==origin,r=>r.abort())
  await page.addInitScript(backend=>{
    if(backend==='Canvas 2D')Object.defineProperty(navigator,'gpu',{value:undefined})
    const fn=CanvasRenderingContext2D.prototype.fillText
    window.refuse=false;window.refused=0
    CanvasRenderingContext2D.prototype.fillText=function(text,...args){
      if(refuse&&text==='Alpha'){refused++;throw Error('controlled choice paint rejection')}
      return fn.call(this,text,...args)
    }
  },backend)
  const ctl=name=>page.getByLabel(name,{exact:true})
  const combo=name=>page.getByRole('combobox',{name,exact:true})
  const list=name=>page.getByRole('listbox',{name,exact:true})
  const option=name=>page.getByRole('option',{name,exact:true})
  const settle=()=>page.evaluate(()=>new Promise(r=>requestAnimationFrame(()=>requestAnimationFrame(r))))
  const hit=async name=>{const box=await ctl(name).boundingBox();assert.ok(box,name);await page.mouse.click(box.x+box.width/2,box.y+box.height/2);await settle()}
  const press=async key=>{await page.keyboard.press(key);await settle()}
  const at=async name=>{await ctl(name).waitFor();assert.equal(await ctl(name).evaluate(e=>e===document.activeElement),true,name)}
  const ax=async()=> (await cdp.send('Accessibility.getFullAXTree')).nodes.filter(n=>!n.ignored)
  const property=(node,key)=>node.properties?.find(p=>p.name===key)?.value.value
  const propNode=(nodes,role,name)=>nodes.find(n=>n.role?.value===role&&n.name?.value===name)
  async function relation(trigger,owner,covered){
    const t=combo(trigger), l=list(owner)
    await t.waitFor();await l.waitFor()
    const listId=await l.getAttribute('id')
    assert.ok(listId)
    const triggerId=await t.getAttribute('id')
    assert.ok(triggerId)
    assert.equal(await page.locator('[id="'+triggerId+'"]').count(),1)
    assert.equal(await page.locator('[id="'+listId+'"]').count(),1)
    assert.equal(await t.getAttribute('aria-controls'),listId)
    assert.equal(await t.getAttribute('aria-expanded'),'true')
    assert.equal(await t.evaluate(el=>el.tagName),covered?'DIV':'BUTTON')
    if(covered){
      assert.equal(await t.getAttribute('data-id'),null)
      assert.equal(await t.evaluate(e=>e.tabIndex),-1)
      assert.equal(await t.evaluate(e=>getComputedStyle(e).pointerEvents),'none')
    }
    const owns=(await l.getAttribute('aria-owns')).split(' ')
    const ids=await Promise.all(['Alpha','Gamma'].map(n=>option(n).getAttribute('id')))
    assert.deepEqual(owns,ids)
    assert.equal(await l.getAttribute('aria-multiselectable'),'true')
    const tree=await ax(), node=propNode(tree,'combobox',trigger), target=propNode(tree,'listbox',owner)
    assert.ok(node&&target,'computed Chrome accessibility relation')
    assert.equal(property(node,'expanded'),true)
    assert.equal(property(node,'controls'),listId)
    assert.equal(property(target,'multiselectable'),true)
    if(covered)assert.notEqual(property(node,'focusable'),true)
    return {id:triggerId,listId,owns}
  }
  async function closed(name){
    const t=combo(name);await t.waitFor()
    assert.equal(await t.getAttribute('aria-expanded'),'false')
    assert.equal(await t.getAttribute('aria-controls'),null)
    assert.equal(await t.evaluate(el=>el.tagName),'BUTTON')
    assert.equal(await page.locator('[id="'+await t.getAttribute('id')+'"]').count(),1)
    const node=propNode(await ax(),'combobox',name)
    assert.ok(node);assert.equal(property(node,'expanded'),false);assert.equal(property(node,'focusable'),true)
    assert.equal(await option('Alpha').count(),0)
  }
  async function expectChecks(first,last){
    for(const [name,value] of [['Alpha',first],['Gamma',last]]){
      const el=option(name);assert.equal(await el.getAttribute('aria-checked'),String(value))
      assert.equal(await el.getAttribute('aria-selected'),null)
      const node=propNode(await ax(),'option',name)
      assert.equal(property(node,'checked'),String(value));assert.notEqual(property(node,'selected'),true)
    }
  }
  const url=origin+'/'+lane+'/index.html'
  try{
    await page.goto(url)
    await page.locator('#status').filter({hasText:backend}).waitFor({state:'attached'})
    await ctl('Choose').waitFor()
    if(lane!=='candidate'){
      assert.equal(await combo('Choose').count(),0)
      assert.equal(await ctl('Choose').getAttribute('aria-expanded'),null)
      assert.equal(await list('Animals').count(),0)
      await hit('Choose');await at('Alpha')
      assert.equal(await ctl('Choose').getAttribute('aria-expanded'),'true')
      assert.equal(await ctl('Choose').getAttribute('aria-controls'),null)
      assert.equal(await list('Colors').count(),0)
      await press('Escape');await at('Choose')
      await hit('Use backdrop');await ctl('Choose').focus()
      await press('ArrowDown');await at('Alpha')
      assert.equal(await ctl('Choose').count(),0)
      assert.equal(await option('Alpha').getAttribute('aria-checked'),'false')
      await press('Escape');await at('Choose')
      assert.deepEqual(errors,[])
      console.log('PASS',backend,width,lane,'legacy role and backdrop semantics, no synthetic action')
      return
    }
    await closed('Choose')
    const conflict=await page.evaluate(async()=>{
      const {openWindow}=await import('./window.js')
      const {EV,A11Y_ACT}=await import('./abi.js')
      const {semantics}=await import('./host.js')
      const ui=await openWindow(await (await fetch('./surface.wasm')).arrayBuffer(),358,500,true)
      const access=document.createElement('div'), overlay=document.createElement('div')
      const sync=semantics(access,overlay,()=>{throw Error('unexpected action')},()=>{throw Error('unexpected edit')})
      try{
        let frame=ui.step(1)
        const cover=frame.controls.find(c=>c.name==='Use backdrop').id
        const trigger=frame.controls.find(c=>c.name==='Choose').id
        const before=frame.controls.find(c=>c.name==='Before').id
        const args=id=>[Number(id&0xffffffffn),Number(id>>32n)]
        frame=ui.step(2,EV.a11yAction,A11Y_ACT.press,...args(cover))
        frame=ui.step(3,EV.a11yAction,A11Y_ACT.focus,...args(trigger))
        frame=ui.step(4,EV.key,0,63233,0)
        sync.prepare(frame)
        const owner=frame.semanticOwners.find(r=>r.choice===2)
        if(!owner)throw Error('expected real covered owner')
        const malformed={...frame,semanticOwners:[...frame.semanticOwners,{...owner,id:before}]}
        let rejected=false
        try{sync.prepare(malformed)}catch(e){if(e.message==='Invalid semantic owner relation')rejected=true;else throw e}
        sync.prepare(frame)
        return rejected && !access.children.length && !overlay.children.length
      }finally{sync.destroy();ui.close()}
    })
    assert.equal(conflict,true,'two accepted-shaped records cannot claim one popup')
    assert.equal(await list('Animals').getAttribute('aria-multiselectable'),'true')
    assert.equal(await option('Dog').getAttribute('aria-checked'),'true')
    assert.equal(await page.getByRole('button',{name:'Before',exact:true}).count(),1)
    const query=ctl('Query');await query.focus();await page.keyboard.insertText('a');await settle()
    const q=combo('Query');await q.waitFor()
    const suggestions=await q.getAttribute('aria-controls')
    assert.ok(suggestions);assert.equal(await list('Query').getAttribute('id'),suggestions)
    await press('ControlOrMeta+A');await page.keyboard.insertText('b');await settle()
    assert.equal(await list('Matches').getAttribute('id'),suggestions)
    assert.equal(await list('Query').count(),0)
    await press('ControlOrMeta+A');await press('Backspace');await option('Amber').waitFor({state:'detached'})
    assert.equal(await page.getByRole('textbox',{name:'Query',exact:true}).count(),1)
    assert.equal(await query.getAttribute('aria-controls'),null)
    await hit('Choose');await at('Alpha')
    const visible=await relation('Choose','Colors',false)
    await expectChecks(false,false)
    await press('Enter');await press('ArrowDown');await at('Gamma')
    await expectChecks(true,false);await press('Enter');await expectChecks(true,true)
    await press('Escape');await closed('Choose');await at('Choose')
    await hit('Use backdrop');await ctl('Choose').focus();await press('ArrowDown');await at('Alpha')
    const initial=await relation('Choose','Colors',true)
    assert.equal(initial.id,visible.id);assert.equal(initial.listId,visible.listId)
    assert.equal(await list('Animals').count(),0)
    await combo('Choose').evaluate(el=>{el.focus();el.click()});await settle();await at('Alpha')
    await relation('Choose','Colors',true)
    await press('r');const renamed=await relation('Select','Shapes',true)
    assert.deepEqual(renamed,initial);await expectChecks(true,true)
    await press('x');const replaced=await relation('Select','Shapes',true)
    assert.equal(replaced.id,renamed.id);assert.notEqual(replaced.listId,renamed.listId)
    assert.equal(await page.locator('[id="'+renamed.listId+'"]').count(),0)
    // Preview main is capped at 488 CSS px. Changing a wide viewport
    // by two pixels alone cannot trigger an actual Surface resize.
    const recover = async ()=>{
      const original=page.viewportSize()
      const before=(await page.locator('#surface').boundingBox()).width
      const next=original.width>=600?358:(original.width===358?360:358)
      await page.setViewportSize({width:next,height:original.height})
      await page.waitForFunction(w=>Math.abs(document.querySelector('#surface').getBoundingClientRect().width-w)>1,before)
      return async()=>{await page.setViewportSize(original);await settle()}
    }
    let current=true
    for(const [key,error] of [['b','Incomplete semantic owner plane'],['i','Invalid semantic owner relation'],['n','Invalid name range'],['d','Invalid semantic owner relation']]){
      await press(key)
      await page.locator('#error').filter({hasText:error}).waitFor()
      const old=await relation(current?'Select':'Choose',current?'Shapes':'Colors',true)
      assert.equal(old.listId,replaced.listId)
      const restore=await recover()
      current=!current
      await relation(current?'Select':'Choose',current?'Shapes':'Colors',true)
      await restore()
      await relation(current?'Select':'Choose',current?'Shapes':'Colors',true)
      await expectChecks(true,true)
    }
    await press('Tab');await at('After');await closed(current?'Select':'Choose')
    // A real paint rejection must not publish a new owner/list relation.
    await ctl(current?'Select':'Choose').focus()
    await page.evaluate(()=>{window.refuse=true})
    await press('ArrowDown');await page.waitForFunction(()=>refused>0)
    await closed(current?'Select':'Choose')
    await page.evaluate(()=>{window.refuse=false})
    const restore=await recover()
    await relation(current?'Select':'Choose',current?'Shapes':'Colors',true)
    await restore()
    await relation(current?'Select':'Choose',current?'Shapes':'Colors',true)
    await press('Escape');await closed(current?'Select':'Choose');await at(current?'Select':'Choose')
    await hit('Use modal');await ctl(current?'Select':'Choose').focus();await press('ArrowDown');await at('Alpha')
    assert.equal(await combo(current?'Select':'Choose').count(),0)
    assert.equal(await list('Animals').count(),0)
    assert.equal(await list(current?'Shapes':'Colors').count(),1)
    assert.equal(propNode(await ax(),'combobox',current?'Select':'Choose'),undefined)
    assert.deepEqual(errors,[])
    console.log('PASS',backend,width,lane,'accepted semantic owner and list name, same-length delta, replacement, 4 malformed planes, paint refusal, Tab and modal isolation')
  }finally{await cdp.detach();await page.close()}
}
async function main(){
  await new Promise(r=>server.listen(0,'127.0.0.1',r))
  const b=await chromium.launch({executablePath:process.env.CHROME,headless:true,args:['--disable-background-networking','--no-first-run','--enable-gpu',...(process.platform==='darwin'?['--use-angle=metal']:[])]})
  try{
    console.log(b.version())
    for(const backend of ['Canvas 2D','WebGPU'])for(const lane of lanes){
      for(const width of lane==='candidate'?[358,700]:[358])await replay(b,backend,width,lane)
    }
  }finally{await b.close()}
}
main().catch(e=>{console.error(e);process.exitCode=1}).finally(()=>server.close())
