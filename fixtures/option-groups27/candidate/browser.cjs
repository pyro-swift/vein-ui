const assert=require('node:assert/strict')
const fs=require('node:fs')
const http=require('node:http')
const path=require('node:path')
const crypto=require('node:crypto')
const {chromium}=require(process.env.PLAYWRIGHT_MODULE||'playwright-core')
const root=path.resolve(process.argv[2])
const lanes=(process.argv[3]||'candidate,control').split(',')
const types={js:'text/javascript',wasm:'application/wasm',html:'text/html',wgsl:'text/plain',ttf:'font/ttf'}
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
  },backend)
  const settle=()=>page.evaluate(()=>new Promise(r=>requestAnimationFrame(()=>requestAnimationFrame(r))))
  const tree=async()=> (await cdp.send('Accessibility.getFullAXTree')).nodes.filter(n=>!n.ignored)
  const find=(nodes,role,name)=>nodes.find(n=>n.role?.value===role&&n.name?.value===name)
  const property=(node,key)=>node.properties?.find(p=>p.name===key)?.value.value
  const press=async key=>{await page.keyboard.press(key);await settle()}
  const hit=async el=>{const r=await el.boundingBox();assert.ok(r);await page.mouse.click(r.x+r.width/2,r.y+r.height/2);await settle()}
  const ctl=name=>page.getByLabel(name,{exact:true})
  const combo=name=>page.getByRole('combobox',{name,exact:true})
  const option=name=>page.getByRole('option',{name,exact:true})
  const at=async el=>{assert.equal(await el.evaluate(e=>document.activeElement===e),true)}
  try {
    const registered=lane==='font'
    await page.goto(origin+'/'+lane+'/index.html'+(registered?'?font=1':''))
    if(process.argv.includes('--combined')) await page.evaluate(async()=>{await ready})
    await page.locator('#status').filter({hasText:backend}).waitFor({state:'attached'})
    const enhanced=lane!=='control'
    if(process.argv.includes('--combined')) assert.equal(await page.evaluate(()=>[...document.fonts].some(f=>f.status==='loaded'&&f.family.includes('BloodFace'))),registered)
    await combo('Choose color').waitFor()
    const base=await tree()
    const plain=find(base,'button','Plain choice'),generic=find(base,'group','Display mode')
    assert.ok(plain);assert.equal(property(plain,'pressed'),'true')
    if(enhanced){
      assert.ok(generic);assert.equal(plain.parentId,generic.nodeId)
      assert.equal(await page.getByRole('group',{name:'Display mode'}).evaluate(e=>e.tabIndex),-1)
    }else assert.equal(generic,undefined)
    async function inspect(selected,grouped,mixed=false){
      const nodes=await tree(),name=selected?'Color: '+selected:'Choose color'
      const list=find(nodes,'listbox','Colors'),red=find(nodes,'option','Red'),blue=find(nodes,'option','Blue')
      const warm=find(nodes,'group','Warm'),cool=find(nodes,'group','Cool')
      if(enhanced||!grouped||mixed){
        assert.ok(list&&blue)
        assert.ok(find(nodes,'combobox',name))
        assert.equal(await page.getByRole('listbox',{name:'Colors'}).count(),1)
        assert.equal(property(blue,'selected'),selected==='Blue')
      }
      if(enhanced&&grouped){
        assert.ok(warm&&list&&red&&blue)
        assert.equal(warm.parentId,list.nodeId);assert.equal(red.parentId,warm.nodeId)
        if(mixed){assert.equal(cool,undefined);assert.equal(blue.parentId,list.nodeId)}
        else {assert.ok(cool);assert.equal(cool.parentId,list.nodeId);assert.equal(blue.parentId,cool.nodeId)}
        assert.equal(property(red,'selected'),selected==='Red')
        for(const group of mixed?['Warm']:['Warm','Cool']){
          const el=page.getByRole('group',{name:group})
          assert.equal(await el.evaluate(e=>e.tabIndex),-1)
          assert.equal(await el.getAttribute('data-id'),null)
          assert.equal(await el.evaluate(e=>getComputedStyle(e).pointerEvents),'none')
        }
      }else if(grouped){
        assert.equal(warm,undefined);assert.equal(cool,undefined)
        assert.equal(red,undefined);assert.ok(find(nodes,'button','Red'))
        if(!mixed){assert.equal(list,undefined);assert.equal(blue,undefined);assert.ok(find(nodes,'button','Blue'))}
      }else{
        assert.ok(red);assert.equal(red.parentId,list.nodeId);assert.equal(blue.parentId,list.nodeId)
        assert.equal(warm,undefined);assert.equal(cool,undefined)
      }
    }
    await hit(combo('Choose color'));await at(option('Red'));await inspect(null,false)
    await press('ArrowDown');await at(option('Blue'));await press('Enter')
    await combo('Color: Blue').waitFor();await at(combo('Color: Blue'))
    await hit(ctl('Use groups'));await hit(combo('Color: Blue'));await at(ctl('Red'));await inspect('Blue',true)
    await press('ArrowDown');await at(ctl('Blue'));await press('ArrowUp');await at(ctl('Red'));await press('Enter')
    await combo('Color: Red').waitFor();await at(combo('Color: Red'))
    assert.equal(await page.getByRole('group',{name:'Warm'}).count(),0)
    await hit(ctl('Use mixed'));await hit(combo('Color: Red'));await at(ctl('Red'));await inspect('Red',true,true)
    await press('Escape');await at(combo('Color: Red'))
    assert.equal(await page.getByRole('group',{name:'Warm'}).count(),0)
    await hit(ctl('Use flat'));await hit(combo('Color: Red'));await inspect('Red',false)
    await press('Escape');await at(combo('Color: Red'))
    if(enhanced){
      // Replay the same actual compiled frame through the complete relation
      // preparation API. Mutations are fixture counterexamples, not mocks.
      const negatives=await page.evaluate(async()=>{
        const {openWindow}=await import('./window.js')
        const {EV,A11Y_ACT}=await import('./abi.js')
        const {semantics}=await import('./host.js')
        const ui=await openWindow(await(await fetch('./surface.wasm')).arrayBuffer(),358,340,true)
        const access=document.createElement('div'),overlay=document.createElement('div')
        const sync=semantics(access,overlay,()=>{throw Error('unexpected action')},()=>{throw Error('unexpected edit')})
        try{
          let frame=ui.step(1)
          const args=id=>[Number(id&0xffffffffn),Number(id>>32n)]
          const toggle=frame.controls.find(c=>c.name==='Use groups')
          frame=ui.step(2,EV.a11yAction,A11Y_ACT.press,...args(toggle.id))
          const trigger=frame.controls.find(c=>c.name==='Choose color')
          frame=ui.step(3,EV.a11yAction,A11Y_ACT.press,...args(trigger.id))
          sync.prepare(frame)
          const groups=frame.groupOwners, option=groups.find(m=>(m.choice&36)===36), group=groups.find(m=>m.choice===4)
          const bad=[
            [...groups,option],
            groups.filter(m=>m!==option),
            groups.filter(m=>m!==group),
            groups.map(m=>m===option?{...m,parent:0n}:m)
          ]
          let count=0
          for(const records of bad){
            try{sync.prepare({...frame,groupOwners:records})}catch(e){if(!String(e).includes('group'))throw e;count++}
          }
          sync.prepare(frame)
          return count===bad.length&&!access.children.length&&!overlay.children.length
        }finally{sync.destroy();ui.close()}
      })
      assert.equal(negatives,true)
    }
    if(process.argv.includes('--combined')) {
      await hit(ctl('Reveal fields'))
      const field=i=>page.getByRole('textbox',{name:'Entry '+i,exact:true})
      await field(0).waitFor()
      const settings=find(await tree(),'group','Scroll settings')
      assert.ok(settings)
      const compact=find(await tree(),'button','Compact')
      assert.ok(compact&&compact.parentId===settings.nodeId)
      assert.equal(await field(4).count(),0)
      await hit(field(0));await at(field(0))
      for(let i=1;i<=4;i++) {
        await press('Tab')
        await field(i).waitFor()
        await at(field(i))
      }
      const b=await field(4).boundingBox(),p=await page.locator('#surface').boundingBox()
      assert.ok(Math.abs(b.height-32)<.05&&b.y>=p.y&&b.y+b.height<=p.y+p.height+.05)
      await page.keyboard.insertText('q');await settle()
      assert.equal(await field(4).inputValue(),'q')
      assert.equal(await field(4).getAttribute('aria-invalid'),null)
      assert.equal(await page.getByRole('group',{name:'Display mode'}).count(),0)
      const settingsAfter=find(await tree(),'group','Scroll settings')
      assert.ok(settingsAfter)
      assert.equal(find(await tree(),'button','Compact')?.parentId,settingsAfter.nodeId)
    }
    assert.deepEqual(errors,[])
    console.log('PASS',backend,width,lane,'flat, grouped, mixed, selected state, Escape, removal and malformed relation counterexamples')
  }finally{await cdp.detach();await page.close()}
}
async function main(){
  await new Promise(r=>server.listen(0,'127.0.0.1',r))
  const b=await chromium.launch({executablePath:process.env.CHROME,headless:true,args:['--disable-background-networking','--no-first-run','--enable-gpu',...(process.platform==='darwin'?['--use-angle=metal']:[])]})
  try{
    console.log(b.version())
    for(const backend of ['Canvas 2D','WebGPU'])for(const lane of lanes){
      for(const width of [358,700])await replay(b,backend,width,lane)
    }
  }finally{await b.close()}
}
main().catch(e=>{console.error(e);process.exitCode=1}).finally(()=>server.close())
