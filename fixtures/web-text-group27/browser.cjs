const assert=require('node:assert/strict')
const fs=require('node:fs')
const path=require('node:path')
const http=require('node:http')
const crypto=require('node:crypto')
const {chromium}=require(process.env.PLAYWRIGHT_MODULE||'playwright-core')
const root=path.resolve(process.argv[2]),lanes=['ordinary','font']
const enhanced=process.argv.includes('--ordinary-groups')
const sources=enhanced?[...lanes,'legacy']:lanes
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
const DETAIL='The complete instructions remain available when this line has limited room.'
const BUTTON='Open the complete instructions'
const near=(a,b)=>Math.abs(a-b)<.1
async function replay(browser,lane,backend,width){
  const page=await browser.newPage({viewport:{width,height:320},reducedMotion:'reduce'})
  page.setDefaultTimeout(4000)
  const errors=[],cdp=await page.context().newCDPSession(page)
  page.on('pageerror',e=>errors.push(e.message))
  const origin='http://127.0.0.1:'+server.address().port
  await page.route(u=>u.origin!==origin,r=>r.abort())
  if(backend==='Canvas 2D')await page.addInitScript(()=>Object.defineProperty(navigator,'gpu',{value:undefined}))
  // Observe the real renderer's text and rectangular scissor, not a second
  // DOM text tree. Native canvas methods still receive the original arguments.
  await page.addInitScript(({detail,button})=>{
    const proto=CanvasRenderingContext2D.prototype,states=new WeakMap()
    window.drawTrace=[]
    function state(ctx){if(!states.has(ctx))states.set(ctx,{stack:[],path:null,clip:null});return states.get(ctx)}
    function observe(name,f){const actual=proto[name];proto[name]=function(...args){f(this,args);return actual.apply(this,args)}}
    observe('save',ctx=>{const s=state(ctx);s.stack.push(s.clip)})
    observe('restore',ctx=>{const s=state(ctx);s.clip=s.stack.pop()??null})
    observe('beginPath',ctx=>{state(ctx).path=null})
    observe('rect',(ctx,[x,y,w,h])=>{const m=ctx.getTransform();state(ctx).path={x:m.a*x+m.e,y:m.d*y+m.f,w:m.a*w,h:m.d*h}})
    observe('clip',ctx=>{const s=state(ctx),b=s.path;if(!b)return;const a=s.clip
      s.clip=a?{x:Math.max(a.x,b.x),y:Math.max(a.y,b.y),w:Math.min(a.x+a.w,b.x+b.w)-Math.max(a.x,b.x),h:Math.min(a.y+a.h,b.y+b.h)-Math.max(a.y,b.y)}:b})
    observe('fillText',(ctx,[text,x,y])=>{
      const box=document.querySelector('#back'),c=ctx.canvas
      if(!box||!c.getBoundingClientRect||!c.width||(!text.startsWith(detail.slice(0,12))&&!text.startsWith(button.slice(0,12))))return
      const r=c.getBoundingClientRect(),base=box.getBoundingClientRect(),m=ctx.getTransform(),k=r.width/c.width
      if(window.drawTrace.length<256)window.drawTrace.push({text,x:m.a*x*k+r.x-base.x,measure:ctx.measureText(text).width*m.a*k,
          clip:state(ctx).clip?.w*k,viewport:base.width})
    })
  },{detail:DETAIL,button:BUTTON})
  const ctl=name=>page.getByRole('button',{name,exact:true})
  const combo=()=>page.getByRole('combobox',{name:/^(Choose|Choice chosen)$/})
  const option=()=>page.getByRole('option',{name:'Choice',exact:true})
  const tree=async()=> (await cdp.send('Accessibility.getFullAXTree')).nodes.filter(n=>!n.ignored)
  const ax=(nodes,role,name)=>nodes.find(n=>n.role?.value===role&&n.name?.value===name)
  const settle=()=>page.evaluate(()=>new Promise(r=>requestAnimationFrame(()=>requestAnimationFrame(r))))
  const at=async el=>assert.equal(await el.evaluate(e=>e===document.activeElement),true)
  const hit=async el=>{await el.waitFor();const r=await el.boundingBox();assert.ok(r);await page.mouse.click(r.x+r.width/2,r.y+r.height/2);await settle()}
  const state=()=>page.evaluate(()=>window.accepted??0)
  const waitState=n=>page.waitForFunction(n=>window.accepted===n,n)
  async function plainGroup(marked=false){
    const nodes=await tree(),groupName=marked?'Active group':'Action group'
    const trigger=ax(nodes,'combobox','Choose')??ax(nodes,'combobox','Choice chosen')
    const confirm=ax(nodes,'button','Confirm'),group=ax(nodes,'group',groupName)
    const marker=ax(nodes,'button','Mark'),positive=ax(nodes,'group','Selectable group'),clear=ax(nodes,'button','Clear mark')
    assert.ok(trigger&&confirm&&marker&&positive&&clear)
    assert.equal(await ctl('Confirm').getAttribute('aria-pressed'),null)
    assert.equal(await ctl('Clear mark').getAttribute('aria-pressed'),null)
    assert.equal(marker.parentId,positive.nodeId)
    if(enhanced){
      assert.ok(group);assert.equal(trigger.parentId,group.nodeId);assert.equal(confirm.parentId,group.nodeId)
      assert.deepEqual(group.childIds,[trigger.nodeId,confirm.nodeId])
      assert.equal(clear.parentId,positive.nodeId)
      assert.deepEqual(positive.childIds,[marker.nodeId,clear.nodeId])
      assert.equal(ax(nodes,'group',marked?'Action group':'Active group'),undefined)
      for(const name of [groupName,'Selectable group']){
        const el=page.getByRole('group',{name,exact:true})
        assert.equal(await el.count(),1)
        assert.equal(await el.evaluate(e=>e.tabIndex),-1)
        assert.equal(await el.getAttribute('data-id'),null)
        assert.equal(await el.evaluate(e=>getComputedStyle(e).pointerEvents),'none')
      }
    }else{
      // Known negative: real controls remain admitted but ordinary Group
      // projection is missing; the selectable child remains a positive.
      assert.equal(group,undefined);assert.notEqual(clear.parentId,positive.nodeId)
    }
    return {ordinaryGroup:!!group,selectableGroup:true}
  }
  async function paint(w){
    await page.evaluate(()=>{window.drawTrace=[]})
    await page.setViewportSize({width:w,height:320})
    // Force a genuine redraw from a resize, including when the requested
    // width is the original width. The other width is always used first.
    await page.waitForFunction(w=>window.drawTrace.some(d=>d.viewport===w&&d.text.startsWith('The complete')),w)
    await settle()
    const found=await page.evaluate(({detail,button})=>({detail:window.drawTrace.filter(p=>p.text===detail).at(-1),button:window.drawTrace.filter(p=>p.text.startsWith(button.slice(0,12))).at(-1)}),{detail:DETAIL,button:BUTTON})
    assert.ok(found.detail&&found.button&&Number.isFinite(found.detail.clip),JSON.stringify(found))
    assert.equal(found.detail.text,DETAIL)
    assert.equal(found.detail.measure>found.detail.clip+.5,w===358,'narrow raw text is clipped; wide text fits')
    return found
  }
  try{
    await page.goto(origin+'/'+lane+'/index.html'+(lane==='font'?'?font=1':''))
    await page.evaluate(async()=>{await ready})
    await page.locator('#status').filter({hasText:backend}).waitFor({state:'attached'})
    await combo().waitFor()
    assert.equal(await page.evaluate(()=>[...document.fonts].some(f=>f.status==='loaded'&&f.family.includes('BloodFace'))),lane==='font')
    const initial=await plainGroup()
    const initialRect=await ctl('Apply').boundingBox()
    // Same live scene: expand, contract and restore. A separate accepted
    // frame read from the public binder checks the exact allocated run.
    const second=await paint(width===358?700:358),restored=await paint(width)
    const finalRect=await ctl('Apply').boundingBox()
    assert.ok(['x','y','width','height'].every(k=>near(initialRect[k],finalRect[k])))
    const packet=await page.evaluate(async({lane,detail,enhanced})=>{
      const {openWindow,loadTextFonts}=await import('./window.js'),{EV}=await import('./abi.js')
      const bytes=await(await fetch('./surface.wasm')).arrayBuffer(),r=document.querySelector('#surface').getBoundingClientRect()
      const fonts=lane==='font'?await loadTextFonts([{face:16,url:'Figtree.ttf',weight:500,range:[300,900]}]):null
      const ui=lane==='font'?await openWindow(bytes,r.width,r.height,true,fonts,1):await openWindow(bytes,r.width,r.height,true,0)
      try{
        const f=ui.step(1000,EV.tick),run=f.runs.find(r=>r.text===detail),name=f.runs.find(r=>r.text==='Notes')
        const action=f.controls.find(c=>c.name==='Apply')
        let refusals=0
        if(enhanced){
          const {semantics}=await import('./host.js')
          const access=document.createElement('div'),overlay=document.createElement('div')
          const sync=semantics(access,overlay,()=>{throw Error('unexpected action')},()=>{throw Error('unexpected edit')})
          try{
            const plan=sync.prepare(f),records=f.groupOwners
            const group=records.find(m=>m.choice===4&&m.name==='Action group')
            const member=records.find(m=>m.choice===5&&m.name==='Choose')
            const confirm=records.find(m=>m.choice===5&&m.name==='Confirm')
            const trigger=f.controls.find(c=>c.name==='Choose')
            if(!group||!member||!confirm||!trigger||member.parent!==group.id||confirm.parent!==group.id||
                (BigInt(member.posInSet)|(BigInt(member.setSize)<<32n))!==trigger.parent||
                trigger.parent===group.id||trigger.choice||trigger.list||(trigger.flags&16)||
                plan.groups.get(group.id)?.children.length!==2)throw Error('Invalid actual ordinary membership')
            const wrong=[
              {...f,groupOwners:[...records,member]},
              {...f,groupOwners:records.filter(m=>m!==group)},
              {...f,groupOwners:records.map(m=>m===member?{...m,posInSet:(m.posInSet+1)>>>0}:m)},
              {...f,groupOwners:records.map(m=>m===member?{...m,parent:0n}:m)},
              {...f,groupOwners:records.map(m=>m===member?{...m,flags:m.flags|16}:m)},
              {...f,controls:f.controls.filter(c=>c!==trigger)},
              {...f,modal:true}
            ]
            for(const malformed of wrong){
              let rejected=false
              try{sync.prepare(malformed)}catch(e){if(!String(e).includes('group'))throw e;rejected=true}
              if(!rejected)throw Error('Malformed ordinary group accepted')
              refusals++
            }
            sync.prepare(f)
            // Existing v2-only record shape still takes its original plan.
            // This is a parser control, not a second compiled legacy module.
            const legacy=sync.prepare({...f,groupOwners:records.filter(m=>m.choice!==5&&m!==group)})
            if(legacy.groups.has(group.id)||legacy.members.has(confirm.id)||!legacy.groups.size)throw Error('Legacy record plan changed')
            if(access.children.length||overlay.children.length)throw Error('Preparation created a control')
          }finally{sync.destroy()}
        }
        return {run,name,action:action?.rect,groups:f.groupOwners?.length??0,refusals}
      }finally{ui.close();fonts?.close()}
    },{lane,detail:DETAIL,enhanced})
    assert.ok(packet.run&&packet.name&&packet.action,JSON.stringify(packet))
    assert.ok(packet.name.x+packet.name.w<=packet.run.x+.1&&packet.run.x+packet.run.w<=packet.action[0]+.1)
    assert.ok(near(packet.action[2],finalRect.width)&&near(packet.run.w,restored.detail.clip))
    await hit(ctl('Apply'));await waitState(1)
    await hit(ctl('Disable confirm'));await waitState(1025)
    assert.equal(await ctl('Confirm').isDisabled(),true)
    await plainGroup()
    await hit(ctl('Confirm'));assert.equal(await state(),1025)
    await hit(ctl('Enable confirm'));await waitState(1)
    await hit(ctl('Confirm'));await waitState(17)
    await combo().focus();await page.keyboard.press('ArrowDown');await option().waitFor();await at(option())
    await waitState(273)
    const opened=await tree(),name=ax(opened,'combobox','Choose')
    assert.ok(name&&ax(opened,'listbox','Choices')&&ax(opened,'option','Choice'))
    assert.equal(ax(opened,'button','Confirm'),undefined)
    assert.equal(ax(opened,'group','Action group'),undefined)
    assert.equal(ax(opened,'group','Selectable group'),undefined)
    const overlayDialog=opened.some(n=>n.role?.value==='dialog')
    if(enhanced)assert.equal(overlayDialog,false,'nonmodal accepted popup must not expose a dialog')
    await page.keyboard.press('Escape');await combo().waitFor();await at(combo());await waitState(17)
    await plainGroup()
    await page.keyboard.press('ArrowDown');await option().waitFor()
    await page.keyboard.press('Tab');await ctl('Confirm').waitFor();await at(ctl('Confirm'));await waitState(17)
    await combo().focus();await page.keyboard.press('ArrowDown');await option().waitFor()
    await hit(option());await combo().waitFor();await at(combo());await waitState(529)
    await plainGroup()
    const oldGroup=enhanced?await page.getByRole('group',{name:'Action group',exact:true}).getAttribute('id'):null
    await hit(ctl('Mark'));await waitState(2577)
    assert.equal(await ctl('Mark').getAttribute('aria-pressed'),'true')
    if(enhanced){
      await plainGroup(true)
      assert.equal(await page.getByRole('group',{name:'Active group',exact:true}).getAttribute('id'),oldGroup)
      await hit(ctl('Clear mark'));await waitState(529)
      await plainGroup()
      assert.equal(await page.getByRole('group',{name:'Action group',exact:true}).getAttribute('id'),oldGroup)
    }
    assert.deepEqual(errors,[])
    console.log('OBSERVED',JSON.stringify({lane,backend,width,initial,second,restored,packet,overlayDialog,
      defaultTextClip:true,strictMissing:enhanced?[]:['generic named AX group','narrow end ellipsis'],actions:await state()}))
  }finally{await page.close()}
}
async function rejectLegacy(browser){
 const page=await browser.newPage({viewport:{width:358,height:320},reducedMotion:'reduce'})
 try{
   const origin='http://127.0.0.1:'+server.address().port
   await page.route(u=>u.origin!==origin,r=>r.abort())
   await page.addInitScript(()=>Object.defineProperty(navigator,'gpu',{value:undefined}))
   await page.goto(origin+'/legacy/index.html')
   await page.locator('#error').filter({hasText:'Invalid passive group relation'}).waitFor({state:'visible',timeout:5000})
   assert.equal(await page.locator('#access').locator('button,input,[role=combobox]').count(),0)
   assert.equal(await page.evaluate(()=>window.accepted),undefined)
   console.log('PASS incompatible previous host explicitly refused the new ordinary membership record before actions')
 }finally{await page.close()}
}
;(async()=>{
 await new Promise(resolve=>server.listen(0,'127.0.0.1',resolve))
 const browser=await chromium.launch({executablePath:process.env.CHROME,headless:true,args:['--enable-gpu',...(process.platform==='darwin'?['--use-angle=metal']:[])]})
 try{for(const lane of lanes)for(const backend of ['Canvas 2D','WebGPU'])for(const width of [358,700])await replay(browser,lane,backend,width);if(enhanced)await rejectLegacy(browser)}
 finally{await browser.close();server.close()}
})().catch(e=>{console.error(e);server.close();process.exitCode=1})
