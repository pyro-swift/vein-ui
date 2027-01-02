const assert=require('node:assert/strict'),path=require('node:path')
const {chromium}=require(process.env.PLAYWRIGHT_MODULE||'playwright-core')
const root=path.resolve(process.argv[2],'web')
const decode=n=>({focus:Math.floor(n/100000000),calls:Math.floor(n/10000000)%10,downs:Math.floor(n/1000000)%10,tail:Math.floor(n/100000)%10,ring:Math.floor(n/10000)%10,selection:[Math.floor(n/100)%100,n%100]})

async function replay(browser,backend,variant){
  const page=await browser.newPage({viewport:{width:320,height:240},deviceScaleFactor:1,reducedMotion:'reduce'})
  page.setDefaultTimeout(5000)
  try{
    await page.route('**/*',r=>{
      const {origin,pathname}=new URL(r.request().url())
      if(origin!=='http://127.0.0.1')return r.abort()
      const f=pathname==='/'?'index.html':pathname.slice(1)
      if(!/^[\w-]+\.(html|js|wasm|wgsl|ttf)$/.test(f))return r.abort()
      return r.fulfill({path:path.join(root,f)})
    })
    await page.addInitScript(backend=>{
      if(backend==='Canvas 2D')Object.defineProperty(navigator,'gpu',{value:undefined})
      window.addEventListener('pointerdown',e=>{window.lastPointer=e.pointerId},true)
    },backend)
    await page.goto('http://127.0.0.1/?variant='+variant)
    await page.evaluate(()=>ready)
    await page.locator('#status').filter({hasText:backend}).waitFor()
    await page.waitForFunction(()=>typeof accepted==='number')
    const settle=()=>page.evaluate(()=>new Promise(r=>requestAnimationFrame(()=>requestAnimationFrame(r))))
    const state=async()=>decode(await page.evaluate(()=>accepted))
    const box=await page.locator('#surface').boundingBox()
    const field=page.getByRole('textbox',{name:'Text',exact:true})
    const tail=page.getByRole('button',{name:'Go',exact:true})
    const cdp=await page.context().newCDPSession(page)
    const ax=(await cdp.send('Accessibility.getFullAXTree')).nodes.filter(n=>!n.ignored).map(n=>({role:n.role?.value,name:n.name?.value}))
    const controls=await page.locator('#surface #access :is(input,button)').evaluateAll(es=>es.map(e=>({name:e.ariaLabel,tag:e.tagName,role:e.getAttribute('role'),id:e.dataset.id})))
    console.log(backend,variant,'AX',JSON.stringify({controls,ax:ax.filter(n=>['Text','Go','Row action','Row handler'].includes(n.name))}))
    if(variant===3){
      assert.equal(await field.count(),0);assert.equal(await tail.count(),0)
      // The decorative alternative fails before text input or keyboard use:
      // the real children have been removed from the accessibility projection.
      assert(!ax.some(n=>n.name==='Text'&&n.role==='textbox')&&!ax.some(n=>n.name==='Go'&&n.role==='button'))
      return
    }
    assert.equal(await field.count(),1);assert.equal(await tail.count(),1)
    if(variant===0)assert.equal(controls.length,2)
    if(variant===1||variant===2)assert.equal(controls.length,3)
    const f=await field.boundingBox(),t=await tail.boundingBox()
    const gap1=f.x-4,gap2=(f.x+f.width+t.x)/2
    const points=[[box.x+24,box.y+32],[gap1,f.y+f.height/2],[gap2,t.y+t.height/2],[box.x+10,box.y+10]]
    assert(f.width>200&&f.height===32&&t.width===24&&t.height===24&&gap1<f.x&&gap2>f.x+f.width&&gap2<t.x)
    const clear=async()=>{await page.locator('#before').focus();await settle()}
    await clear()
    const tabs=[]
    for(let i=0;i<4;i++){
      await page.keyboard.press('Tab');await settle()
      tabs.push(await page.evaluate(()=>document.activeElement.ariaLabel||document.activeElement.id||document.activeElement.tagName))
    }
    console.log(backend,variant,'Tab',JSON.stringify(tabs))
    if(variant===0)assert.deepEqual(tabs.slice(0,3),['Text','Go','after'])
    if(variant===1)assert.deepEqual(tabs.slice(0,3),['Row action','Text','Go'])
    if(variant===2)assert.deepEqual(tabs.slice(0,3),['Row handler','Text','Go'])
    for(const [n,[x,y]] of points.entries()){
      await clear();const before=await state()
      await page.mouse.move(x,y);await page.mouse.down();await settle()
      const down=await state()
      await page.mouse.up();await settle()
      const up=await state()
      console.log(backend,variant,'gap',n,JSON.stringify({down,up}))
      assert.equal(down.calls,before.calls)
      if(variant===0)assert(down.focus===0&&up.focus===0&&up.calls===before.calls)
      if(variant===1)assert(down.focus===3&&up.focus===1&&up.calls===before.calls+1)
      if(variant===2)assert(down.focus===3&&up.focus===1&&up.downs===before.downs+1)
    }
    await clear();let before=await state()
    await page.mouse.click(f.x+f.width/2,f.y+f.height/2);await settle()
    let after=await state()
    console.log(backend,variant,'direct field',JSON.stringify(after))
    assert(after.focus===1&&after.calls===before.calls&&after.ring===1)
    await clear();before=await state()
    await page.mouse.click(t.x+t.width/2,t.y+t.height/2);await settle()
    after=await state()
    console.log(backend,variant,'direct tail',JSON.stringify(after))
    assert(after.focus===2&&after.tail===before.tail+1&&after.ring===0)
    await clear();before=await state()
    const [x,y]=points[1]
    await page.mouse.move(x,y);await page.mouse.down();await settle()
    await page.evaluate(()=>document.querySelector('#surface').dispatchEvent(new PointerEvent('pointercancel',{pointerId:lastPointer,bubbles:true,isPrimary:true})))
    await page.mouse.up();await settle()
    after=await state()
    console.log(backend,variant,'synthetic cancel',JSON.stringify(after))
    assert.equal(after.calls,before.calls)
    await clear();before=await state()
    await page.mouse.move(x,y);await page.mouse.down();await page.mouse.move(box.x+310,box.y+110);await page.mouse.up();await settle()
    after=await state()
    console.log(backend,variant,'outside drag',JSON.stringify(after))
    if(variant<2)assert.equal(after.calls,before.calls)
    else assert(after.calls===before.calls+1&&after.focus===1)
    await field.focus();await field.press('Home')
    for(let i=0;i<4;i++)await field.press('Shift+ArrowRight')
    await settle()
    const selected=await state(),domSelection=await field.evaluate(e=>[e.selectionStart,e.selectionEnd])
    assert.deepEqual(domSelection,[0,4])
    await page.mouse.move(x,y);await page.mouse.down();await settle()
    const down=await state();await page.mouse.up();await settle()
    const up=await state()
    console.log(backend,variant,'selection gap',JSON.stringify({selected,domSelection,down,up,domActive:await field.evaluate(e=>document.activeElement===e)}))

    // Separate public binder exercise. Only the fixture model changes between
    // the real down/up route; no click routing or engine bytes are replaced.
    if(variant===1){
      const results=await page.evaluate(async()=>{
        const {openWindow}=await import('./window.js'),{EV}=await import('./abi.js')
        const bytes=await(await fetch('./surface.wasm')).arrayBuffer()
        const original=WebAssembly.instantiate
        let handle,mutate
        WebAssembly.instantiate=async(...args)=>{
          const instance=await original(...args),e=instance.exports
          mutate=e.read_surface_test_target
          return {exports:{...e,open_surface(...args){handle=e.open_surface(...args);return handle}}}
        }
        const results=[]
        try{
          for(let scenario=1;scenario<=5;scenario++){
            const ui=await openWindow(bytes,320,128,true,null,1)
            try{
              let f=ui.step(0)
              const field=f.controls.find(c=>c.name==='Text')
              if(!field)throw Error('no field')
              const x=Math.round((field.rect[0]-4)*16),y=Math.round((field.rect[1]+field.rect[3]/2)*16)
              if(scenario===1){if(!mutate(handle,1))throw Error('mutation');f=ui.step(1)}
              f=ui.step(2,EV.down,0,x,y)
              if(scenario!==1){
                if(!mutate(handle,scenario===2?1:scenario===5?3:2))throw Error('mutation')
                f=ui.step(3)
                if(scenario===4){
                  if(!mutate(handle,0))throw Error('mutation')
                  f=ui.step(4)
                  const next=f.controls.find(c=>c.id===field.id)
                  if(!next||next.presentation.generation===field.presentation.generation)throw Error('generation did not change')
                }
              }
              f=ui.step(5,EV.up,0,x,y)
              results.push({scenario,state:ui.state(),focused:String(f.focus),field:String(field.id)})
            }finally{ui.close()}
          }
        }finally{WebAssembly.instantiate=original}
        return results
      })
      console.log(backend,'dynamic',JSON.stringify(results.map(r=>({...r,state:decode(r.state)}))))
      assert(results.filter(r=>r.scenario!==4).every(r=>decode(r.state).focus!==1&&decode(r.state).focus!==4))
      assert.equal(decode(results.find(r=>r.scenario===4).state).focus,1)
    }
  }finally{await page.close()}
}
(async()=>{
  const browser=await chromium.launch({executablePath:process.env.CHROME,headless:true,args:['--disable-background-networking','--no-first-run','--enable-gpu','--use-angle=metal']})
  try{
    console.log('Chrome',browser.version())
    for(const backend of ['Canvas 2D','WebGPU'])for(let variant=0;variant<4;variant++)await replay(browser,backend,variant)
  }finally{await browser.close()}
})().catch(e=>{console.error(e);process.exitCode=1})
