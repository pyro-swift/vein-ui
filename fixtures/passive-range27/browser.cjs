const assert=require('node:assert/strict')
const path=require('node:path')
const {chromium}=require(process.env.PLAYWRIGHT_MODULE||'playwright-core')
const root=path.resolve(process.argv[2])
const progressMode=process.argv.includes('--progress')
async function replay(browser,lane,backend,{hostLane=lane,fault=null}={}){
 const modern=lane==='current'||progressMode
 const progress=progressMode&&lane==='current'
 const incompatible=progress&&hostLane==='baseline'

 const page=await browser.newPage({viewport:{width:320,height:320},deviceScaleFactor:1,reducedMotion:'reduce'})
 page.setDefaultTimeout(5000)
 const errors=[];page.on('pageerror',e=>errors.push(e.message))
 await page.route('**/*',route=>{
   const {origin,pathname}=new URL(route.request().url())
   if(origin!=='http://127.0.0.1')return route.abort()
   if(pathname==='/')return route.fulfill({path:path.join(root,lane,'index.html')})
   if(!/^\/[\w-]+\.(js|ttf|wasm|wgsl)$/.test(pathname))return route.abort()
   return route.fulfill({path:path.join(root,/^\/(host|window|abi)\.js$/.test(pathname)?hostLane:lane,pathname)})
 })
 // The stock host predates onState. Observe the actual Surface after each
 // successful step, without changing its declarations, bindings or DOM.
 await page.addInitScript(backend=>{
   if(backend==='Canvas 2D')Object.defineProperty(navigator,'gpu',{value:undefined})
   const instantiate=WebAssembly.instantiate
   WebAssembly.instantiate=async(...args)=>{
     const r=await instantiate.apply(WebAssembly,args),e=(r.instance??r).exports
     if(!e?.read_surface_state)return r
     const exports={...e,...(e.read_surface_passive_leaves?{read_surface_passive_leaves:(...a)=>{
       const n=e.read_surface_passive_leaves(...a)
       if(window.progressFault&&n){
         for(let i=0;i<n;i++){
           const d=new DataView(e.memory.buffer,a[1]+64*i,64)
           if(d.getUint16(58,true)!==1)continue
           if(window.progressFault==='bad-bounds')d.setFloat32(48,1000,true)
           if(window.progressFault==='unknown-tag')d.setUint16(58,3,true)
           if(window.progressFault==='short-copy')return n-1
           if(window.progressFault==='foreign-role')d.setUint8(56,7)
           break
         }
       }
       return n
     }}:{}),step_surface:(...a)=>{
       const n=e.step_surface(...a)
       if(n)window.accepted=e.read_surface_state(a[0])
       return n
     }}
     return r.instance?{...r,instance:{exports}}:{exports}
   }
 },backend)
 const name=()=>page.evaluate(()=>document.activeElement?.ariaLabel||document.activeElement?.textContent)
 const focus=async n=>{await page.getByRole('button',{name:n,exact:true}).focus()}
 const key=async(k,n)=>{await page.keyboard.press(k);assert.equal(await name(),n)}
 const wait=async state=>{await page.waitForFunction(n=>window.accepted===n,state);await page.evaluate(()=>new Promise(r=>requestAnimationFrame(()=>requestAnimationFrame(r))))}
 try{
   await page.goto('http://127.0.0.1/'+(!modern?'?stock=1':''))
   if(incompatible){
     await page.locator('#error').filter({hasText:'Invalid passive leaf relation'}).waitFor({state:'visible'})
     assert.equal(await page.getByRole('progressbar').count(),0)
     console.log('PASS old host rejects new passive tag',backend)
     return
   }
   await page.evaluate(()=>window.ready)
   await page.waitForFunction(b=>document.querySelector('#status').textContent==='Blood / Wasm / '+b,backend)
   const cdp=await page.context().newCDPSession(page)
   if(fault){
     await wait(0)
     assert.equal(await page.getByRole('progressbar',{name:'Progress sample'}).count(),1)
     await focus('Advance')
     await page.evaluate(f=>{window.progressFault=f},fault)
     await page.keyboard.press('Enter')
     await page.locator('#error').filter({hasText:/Invalid passive progress V1 record|Incomplete semantic owner plane/}).waitFor({state:'visible'})
     assert.equal(await page.locator('[role=progressbar][aria-valuenow="75"]').count(),0)
     console.log('PASS malformed progress record rejected',backend,fault)
     return
   }
   for(const phase of [0,1,2,3,4,5,6]){
     if(phase){await focus(phase===6?'Close':'Advance');await page.keyboard.press('Enter')}
     await wait(phase)
     const ax=(await cdp.send('Accessibility.getFullAXTree')).nodes.filter(n=>!n.ignored)
     const relevant=ax.filter(n=>/^(Progress sample|Named divider|Decorative divider|Passive note|Adjustable sample|Advance|Confirm|Close)$/.test(n.name?.value??''))
     const roles=relevant.map(n=>[n.role.value,n.name.value])
     console.log(JSON.stringify({lane,backend,phase,roles,range:relevant.filter(n=>n.role.value==='slider').map(n=>({value:n.value,properties:n.properties}))}))
     assert(!ax.some(n=>['meter','separator'].includes(n.role?.value)))
     const expectedProgress=progress&&phase!==3&&phase!==5
     const progressRows=ax.filter(n=>n.role?.value==='progressbar')
     assert.equal(progressRows.length,expectedProgress?1:0)
     if(expectedProgress){
       const p=progressRows[0]
       assert.equal(p.name.value,'Progress sample')
       const prop=k=>p.properties?.find(q=>q.name===k)?.value?.value
       assert.notEqual(prop('focusable'),true);assert.notEqual(prop('settable'),true)
       const dom=await page.getByRole('progressbar',{name:'Progress sample'}).evaluate(node=>{
         const existing=window.priorProgress
         const order=[...node.parentElement.children].map(n=>n.ariaLabel||n.textContent)
         window.priorProgress=node
         return {min:node.getAttribute('aria-valuemin'),max:node.getAttribute('aria-valuemax'),now:node.getAttribute('aria-valuenow'),
           disabled:node.getAttribute('aria-disabled'),tabindex:node.getAttribute('tabindex'),same:node===existing,order}
       })
       assert.equal(dom.tabindex,null)
       assert.equal(dom.disabled,phase===4?'true':null)
       if(phase===4)assert.equal(prop('disabled'),true)
       if(phase===1||phase===2)assert(dom.same)
       assert(dom.order.indexOf('Advance')<dom.order.indexOf('Progress sample')&&dom.order.indexOf('Progress sample')<dom.order.indexOf('Confirm'))
       if(phase===2){
         assert.equal(dom.now,null);assert.equal(dom.min,null);assert.equal(dom.max,null)
         assert.equal(p.value,undefined)
       }else{
         const current=phase===0?60:phase===6?75.125:75,min=phase===1?-5.5:0,max=phase===1?120.25:100
         assert.equal(p.value.value,current);assert.equal(prop('valuemin'),min);assert.equal(prop('valuemax'),max)
         assert.equal(dom.now,String(current));assert.equal(dom.min,String(min));assert.equal(dom.max,String(max))
       }
       console.log(JSON.stringify({progress:phase,backend,value:p.value,properties:p.properties,dom}))
     }
     assert(!ax.some(n=>n.name?.value==='Decorative divider'))
     assert(!ax.some(n=>['Named divider','Invalid progress','Duplicate progress','Generic range conflict'].includes(n.name?.value)))
     assert.equal(ax.filter(n=>n.name?.value==='Progress sample').length,expectedProgress?1:0)
     const normal=phase!==5
     const buttons=normal?['Advance','Confirm']:['Close']
     assert.deepEqual(roles.filter(([r])=>r==='button').map(([,n])=>n),!modern&&phase===6?['Advance','Adjustable sample','Confirm']:buttons)
     if(phase<5){
       const handles=await page.evaluate(()=>{
         const nodes=[...document.querySelectorAll('#access button')]
         if(!window.original)window.original=nodes
         return nodes.length===2&&nodes.every((n,i)=>n===window.original[i])
       })
       assert(handles,'ordinary button DOM identity/order changed')
     }
     if(modern&&normal)assert(roles.some(([r,n])=>r==='StaticText'&&n==='Passive note'))
     if(phase===5){
       assert(!roles.some(([,n])=>n==='Passive note'))
       await focus('Close');assert.equal(await name(),'Close')
     }else{
       await focus('Before surface')
       await key('Tab','Advance')
       if(phase===6){
         await key('Tab','Adjustable sample')
         const slider=relevant.find(n=>n.name.value==='Adjustable sample')
         if(modern){
           assert.equal(slider.role.value,'slider')
           assert.equal(slider.value.value,60)
           assert.equal(slider.properties.find(p=>p.name==='valuemin').value.value,0)
           assert.equal(slider.properties.find(p=>p.name==='valuemax').value.value,100)
         }
         await page.keyboard.press('ArrowUp');await wait(modern?16:6)
         if(modern){
           const changed=(await cdp.send('Accessibility.getFullAXTree')).nodes.find(n=>!n.ignored&&n.name?.value==='Adjustable sample')
           assert.equal(changed.value.value,61)
         }
       }
       await key('Tab','Confirm')
       await key('Tab','After surface')
     }
   }
   assert.deepEqual(errors,[])
   console.log('PASS',lane,backend)
 }finally{await page.close()}
}
async function main(){
 const browser=await chromium.launch({executablePath:process.env.CHROME,headless:true,args:['--disable-background-networking','--no-first-run','--enable-gpu','--use-angle=metal']})
 try{
   for(const backend of ['Canvas 2D','WebGPU']){
     for(const lane of ['baseline','current'])await replay(browser,lane,backend)
     if(progressMode){
       await replay(browser,'current',backend,{hostLane:'baseline'})
       await replay(browser,'baseline',backend,{hostLane:'current'})
       for(const fault of ['bad-bounds','unknown-tag','short-copy','foreign-role'])await replay(browser,'current',backend,{fault})
     }
   }
 }finally{await browser.close()}
}
main().catch(e=>{console.error(e);process.exitCode=1})
