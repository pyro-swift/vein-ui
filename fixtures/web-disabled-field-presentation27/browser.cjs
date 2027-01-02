const assert=require('node:assert/strict'),path=require('node:path')
const {chromium}=require(process.env.PLAYWRIGHT_MODULE||'playwright-core')
const root=path.resolve(process.argv[2])
const cases=['baseline','disabled','readonly','disabled button','disabled ancestor','disabled isolated','composite button','spacer','zero height','disabled readonly','disabled readonly isolated','toggle disabled','toggle inherited','toggle disabled readonly']
async function replay(browser,lane,backend,mode){
  const page=await browser.newPage({viewport:{width:360,height:360},deviceScaleFactor:1,reducedMotion:'reduce'})
  page.setDefaultTimeout(5000)
  try{
    await page.route('**/*',r=>{
      const {origin,pathname}=new URL(r.request().url())
      if(origin!=='http://127.0.0.1')return r.abort()
      const f=pathname==='/'?'index.html':pathname.slice(1)
      if(!/^[\w-]+\.(html|js|wasm|wgsl|ttf)$/.test(f))return r.abort()
      return r.fulfill({path:path.join(root,lane,f)})
    })
    await page.addInitScript(backend=>{
      if(backend==='Canvas 2D')Object.defineProperty(navigator,'gpu',{value:undefined})
    },backend)
    await page.goto('http://127.0.0.1/?mode='+mode)
    await page.evaluate(async()=>{try{await ready}catch{}})
    const disabled=[1,4,5,9,10,11,12,13].includes(mode)
    const corrected=lane==='candidate'
    const host=await page.evaluate(()=>({
      status:document.querySelector('#status').textContent,error:document.querySelector('#error').textContent,
      inputs:[...document.querySelectorAll('#surface input')].map(e=>{
        const css=getComputedStyle(e),r=e.getBoundingClientRect()
        return {name:e.ariaLabel,disabled:e.disabled,readonly:e.readOnly,placeholder:e.placeholder,value:e.value,
          font:css.fontFamily,size:css.fontSize,pad:css.padding,outer:[r.width,r.height]}
      }),
      buttons:[...document.querySelectorAll('#surface button')].map(e=>({name:e.ariaLabel,disabled:e.disabled}))
    }))
    if(corrected&&disabled){
      assert(host.status.includes(backend)&&!host.error)
      const sentinel=page.locator('#surface input[aria-label="Sentinel"]')
      assert.equal(await page.getByRole('textbox',{name:'Sentinel',exact:true}).count(),1)
      const before=await sentinel.evaluate(e=>{
        window.originalSentinel=e
        e.focus()
        return {disabled:e.disabled,readOnly:e.readOnly,focus:document.activeElement===e,value:e.value,name:e.ariaLabel}
      })
      const readOnly=[9,10,13].includes(mode)
      assert.deepEqual(before,{disabled:true,readOnly,focus:false,value:'',name:'Sentinel'})
      if(mode!==5&&mode!==10){
        const a=page.getByRole('textbox',{name:'Field A',exact:true})
        await a.focus();await a.press('x');assert.equal(await a.inputValue(),'x')
      }
      if(mode>=11){
        const toggle=page.getByRole('button',{name:'Toggle'})
        const click=async()=>{const r=await toggle.boundingBox();await page.mouse.click(r.x+r.width/2,r.y+r.height/2)}
        await click()
        await page.waitForFunction(()=>!document.querySelector('input[aria-label="Sentinel"]').disabled)
        assert(await sentinel.evaluate(e=>e===originalSentinel))
        assert.equal(await sentinel.evaluate(e=>e.readOnly),readOnly)
        if(!readOnly){await sentinel.focus();await sentinel.press('y');assert.equal(await sentinel.inputValue(),'y')}
        await click()
        await page.waitForFunction(()=>document.querySelector('input[aria-label="Sentinel"]').disabled)
        assert(await sentinel.evaluate(e=>e===originalSentinel&&document.activeElement!==e))
        assert.equal(await sentinel.inputValue(),readOnly?'':'y')
      }
    }
    // Inspect a separate instance through the exact public binder. Wrappers
    // only copy live wire data; do not modify any frame or host behavior.
    const raw=await page.evaluate(async({mode,corrected})=>{
      const {openWindow,loadTextFonts}=await import('./window.js')
      const {HEADER,A11Y,STRIDE,ROLE,A11Y_FLAG,EV,A11Y_ACT,EDIT_OP}=await import('./abi.js')
      const bytes=await (await fetch('./surface.wasm')).arrayBuffer()
      const fonts=await loadTextFonts([{face:16,url:'Figtree.ttf',weight:400,range:[300,900]}])
      const instantiate=WebAssembly.instantiate
      let headers,controls=[],owners=[],names,handle,probe,fault=""
      WebAssembly.instantiate=async(...args)=>{
        const instance=await instantiate(...args),e=instance.exports
        const exports={...e,open_surface(...args){handle=e.open_surface(...args);return handle},step_surface(...args){
          const result=e.step_surface(...args)
          const hv=new DataView(e.memory.buffer,Number(args[6]),128)
          headers={abi:hv.getUint32(0,true),controls:hv.getUint32(44,true),presentations:hv.getUint32(120,true),serial:hv.getUint32(124,true)}
          return result
        },read_surface_controls(...args){
          const n=e.read_surface_controls(...args)
          controls=[]
          if(n<=args[2])for(let i=0;i<n;i++){
            const d=new DataView(e.memory.buffer,Number(args[1])+i*STRIDE.control,STRIDE.control)
            controls.push({id:d.getBigUint64(A11Y.id,true).toString(),role:d.getUint8(A11Y.role),flags:d.getUint8(A11Y.flags),at:d.getUint32(A11Y.labelAt,true),len:d.getUint32(A11Y.labelLen,true)})
          }
          return n
        },read_surface_names(...args){
          const n=e.read_surface_names(...args)
          if(n<=args[2])names=new Uint8Array(e.memory.buffer,Number(args[1]),n).slice()
          return n
        }}
        if(corrected)probe=e.read_surface_unavailable_probe
        exports.read_surface_field_presentations=(...args)=>{
          const n=e.read_surface_field_presentations(...args)
          owners=[]
          if(n<=args[2])for(let i=0;i<n;i++){
            const d=new DataView(e.memory.buffer,Number(args[1])+48*i,48)
            owners.push({id:d.getBigUint64(0,true).toString(),generation:d.getBigUint64(8,true).toString()})
          }
          if(fault==='short'&&n)return n-1
          if(fault==='stale'&&n){
            const d=new DataView(e.memory.buffer,Number(args[1]),48)
            d.setUint32(16,d.getUint32(16,true)-1,true)
          }
          return n
        }
        return {exports}
      }
      let ui
      try{
        ui=await openWindow(bytes,360,320,true,fonts,mode)
        let frame,error=''
        try{frame=ui.step(0)}catch(e){error=e.message}
        const diagnostic=ui.state()
        const bits=Object.fromEntries(['semantic','textField','disabled','readonly','control','mirrorHit','projectedTarget','right','rightEnabled','fieldBinding','bindingReadonly','admittedControl'].map((s,i)=>[s,!!(diagnostic&(1<<i))]))
        const decoder=new TextDecoder()
        const wire=controls.map(({at,len,...c})=>({...c,name:names?decoder.decode(names.slice(at,at+len)):null,field:c.role===ROLE.textField,disabled:!!(c.flags&A11Y_FLAG.disabled),readonly:!!(c.flags&A11Y_FLAG.readOnly),presentation:owners.find(p=>p.id===c.id)?.generation??null}))
        const snapshot={headers,wire,owners,bits,error}
        const disabled=[1,4,5,9,10,11,12,13].includes(mode)
        const act=(id,action,now)=>ui.step(now,EV.a11yAction,action,Number(id&0xffffffffn),Number(id>>32n))
        const editA=()=>{
          const id=frame.controls.find(c=>c.name==='Field A').id
          frame=act(id,A11Y_ACT.focus,1)
          if(frame.focus!==id)throw Error('working sibling focus failed')
          if(!ui.edit(2,id,EDIT_OP.type,0,0,'x',0n))throw Error('working sibling edit rejected')
          frame=ui.step(3)
          if(frame.controls.find(c=>c.id===id)?.value!=='x')throw Error('working sibling edit not accepted')
          snapshot.edit=true
        }
        if(corrected&&frame){
          if(typeof probe!=='function')throw Error('missing actual membership witness')
          const tested=probe(handle)
          const want=bits.mirrorHit?(bits.disabled?6:1):0
          if(tested!==want)throw Error('membership witness '+tested+' != '+want)
          snapshot.probe=tested
        }
        if(frame&&(mode===0||mode===9))editA()
        if(frame&&mode===0&&corrected){
          for(const kind of ['stale','short']){
            fault=kind;let rejected=''
            try{ui.step(4)}catch(e){rejected=e.message}
            fault=''
            if(!rejected.includes(kind==='stale'?'Invalid field presentation':'Incomplete semantic owner plane'))throw Error('invalid transfer accepted '+kind)
            frame=ui.step(5)
            if(frame.controls.find(c=>c.name==='Field A')?.value!=='x')throw Error('valid recovery failed')
          }
          snapshot.wireFaults=true
        }
        if(frame&&disabled){
          const initial=frame.controls.find(c=>c.name==='Sentinel')
          const id=initial.id, generation=initial.presentation?.generation
          if(!initial.presentation||!(initial.flags&A11Y_FLAG.disabled)||initial.value!=='')throw Error('disabled presentation lost')
          frame=act(id,A11Y_ACT.focus,6)
          if(frame.focus===id||ui.edit(7,id,EDIT_OP.type,0,0,'x',0n))throw Error('disabled sentinel acquired authority')
          snapshot.unavailable=true
          if(mode>=11){
            const toggle=frame.controls.find(c=>c.name==='Toggle').id
            frame=act(toggle,A11Y_ACT.press,8)
            const enabled=frame.controls.find(c=>c.id===id)
            if(!enabled||enabled.flags&A11Y_FLAG.disabled||enabled.presentation.generation!==generation)throw Error('enable transition lost owner')
            if(probe(handle)!==1)throw Error('enabled field admitted by unavailable lookup')
            frame=act(id,A11Y_ACT.focus,9)
            const readOnly=mode===13
            const accepted=ui.edit(10,id,EDIT_OP.type,0,0,'y',frame.focusRev)
            if(accepted===readOnly)throw Error('enabled edit permission wrong')
            frame=ui.step(11)
            const changed=frame.controls.find(c=>c.id===id)
            if(changed?.value!==(readOnly?'':'y'))throw Error('transition edit value')
            frame=act(toggle,A11Y_ACT.press,12)
            const locked=frame.controls.find(c=>c.id===id)
            if(!locked||!(locked.flags&A11Y_FLAG.disabled)||locked.presentation.generation!==generation||frame.focus===id)throw Error('disable transition lost identity or retained focus')
            if(probe(handle)!==6||ui.edit(13,id,EDIT_OP.type,0,0,'z',0n))throw Error('disable transition granted edit')
            if(locked.value!==(readOnly?'':'y'))throw Error('disabled value changed')
            snapshot.transition={generation:String(generation),readOnly,value:locked.value}
          }
        }
        return snapshot
      }finally{ui?.close();fonts.close();WebAssembly.instantiate=instantiate}
    },{mode,corrected})
    console.log(JSON.stringify({lane,backend,mode,name:cases[mode],host,raw}))
    return {host,raw}
  }finally{await page.close()}
}
(async()=>{
  const b=await chromium.launch({executablePath:process.env.CHROME,headless:true,args:['--disable-background-networking','--no-first-run','--enable-gpu','--use-angle=metal']})
  try{
    console.log('Chrome',b.version())
    for(const backend of ['Canvas 2D','WebGPU'])for(const mode of cases.keys()){
      const parent=await replay(b,'parent',backend,mode)
      const candidate=await replay(b,'candidate',backend,mode)
      const disabled=[1,4,5,9,10,11,12,13].includes(mode)
      if(disabled){
        assert.equal(parent.raw.error,'Invalid field presentation count')
        assert.equal(parent.host.status,'Preview unavailable')
        assert.equal(parent.raw.headers.presentations,parent.raw.headers.controls-1-(mode>=11?1:0))
        assert(candidate.raw.unavailable)
        assert(candidate.raw.bits.disabled&&!candidate.raw.bits.projectedTarget&&candidate.raw.bits.right&&!candidate.raw.bits.rightEnabled&&!candidate.raw.bits.admittedControl)
        assert.equal(candidate.raw.probe,6)
        if(mode>=11)assert(candidate.raw.transition)
      }else{
        assert(!parent.raw.error&&parent.host.status.includes(backend))
        if(mode===0)assert(parent.raw.edit&&candidate.raw.edit&&candidate.raw.wireFaults)
      }
      assert(!candidate.raw.error&&candidate.host.status.includes(backend))
      assert(candidate.host.inputs.every(i=>i.font.includes('BloodFace')&&i.size==='14px'&&i.pad==='4px 10px'))
      assert(candidate.host.inputs.filter(i=>i.name==='Sentinel').every(i=>i.outer[0]===240&&i.outer[1]===32))
      assert.equal(candidate.raw.headers.presentations,candidate.raw.wire.filter(c=>c.field).length)
      assert(candidate.raw.wire.every(c=>c.field===!!c.presentation))
      if(mode===2)assert(candidate.raw.bits.readonly&&candidate.raw.bits.projectedTarget&&candidate.raw.bits.rightEnabled)
      if(mode===3||mode===6)assert(!candidate.raw.bits.textField)
      if(mode===8)assert(!candidate.raw.bits.control&&!candidate.raw.bits.mirrorHit)
      if(mode===9)assert(candidate.raw.edit)
    }
  }finally{await b.close()}
})().catch(e=>{console.error(e);process.exitCode=1})
