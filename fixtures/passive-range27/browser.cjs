const assert=require('node:assert/strict')
const path=require('node:path')
const {chromium}=require(process.env.PLAYWRIGHT_MODULE||'playwright-core')
const root=path.resolve(process.argv[2])
const separatorMode=process.argv.includes('--separator')
const progressMode=process.argv.includes('--progress')||separatorMode
async function replay(browser,lane,backend,{hostLane=lane,fault=null}={}){
 const modern=lane==='current'||progressMode
 const progress=separatorMode||(progressMode&&lane==='current')
 const separator=separatorMode&&lane==='current'
 const incompatible=(separatorMode?separator:progress)&&hostLane==='baseline'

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
           const tag=d.getUint16(58,true),sep=window.progressFault.startsWith('separator-')
           if(sep?tag!==3&&tag!==4:tag!==1)continue
           if(window.progressFault==='separator-payload')d.setUint32(48,1,true)
           if(window.progressFault==='separator-unknown')d.setUint16(58,5,true)
           if(window.progressFault==='separator-short')return n-1
           if(window.progressFault==='separator-role')d.setUint8(56,7)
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
     await page.locator('#error').filter({hasText:separatorMode?/Invalid passive progress V1 record|Invalid semantic owner kind/:'Invalid passive leaf relation'}).waitFor({state:'visible'})
     assert.equal(await page.getByRole('progressbar').count(),0)
     if(separatorMode)assert.equal(await page.getByRole('separator').count(),0)
     console.log('PASS old host rejects new passive tag',backend)
     return
   }
   await page.evaluate(()=>window.ready)
   await page.waitForFunction(b=>document.querySelector('#status').textContent==='Blood / Wasm / '+b,backend)
   const cdp=await page.context().newCDPSession(page)
   if(fault){
     await wait(0)
     assert.equal(await page.getByRole('progressbar',{name:'Progress sample'}).count(),1)
     if(separatorMode)assert.equal(await page.getByRole('separator',{name:'Named divider'}).count(),1)
     await focus('Advance')
     await page.evaluate(f=>{window.progressFault=f},fault)
     await page.keyboard.press('Enter')
     await page.locator('#error').filter({hasText:separatorMode?/Invalid passive separator V1 record|Invalid semantic owner kind|Incomplete semantic owner plane/:/Invalid passive progress V1 record|Incomplete semantic owner plane/}).waitFor({state:'visible'})
     assert.equal(await page.locator('[role=progressbar][aria-valuenow="75"]').count(),0)
     if(separatorMode)assert.equal(await page.locator('[role=separator][aria-orientation=vertical]').count(),0)
     console.log(separatorMode?'PASS malformed separator record rejected':'PASS malformed progress record rejected',backend,fault)
     return
   }
   for(const phase of separatorMode?[0,1,2,3,4,5,6,7,8]:[0,1,2,3,4,5,6]){
     if(phase){await focus(phase===8?'Named divider':phase===6?'Close':'Advance');await page.keyboard.press('Enter')}
     await wait(phase)
     const ax=(await cdp.send('Accessibility.getFullAXTree')).nodes.filter(n=>!n.ignored)
     const relevant=ax.filter(n=>/^(Progress sample|Named divider|Decorative divider|Passive note|Adjustable sample|Advance|Confirm|Close)$/.test(n.name?.value??''))
     const roles=relevant.map(n=>[n.role.value,n.name.value])
     console.log(JSON.stringify({lane,backend,phase,roles,range:relevant.filter(n=>n.role.value==='slider').map(n=>({value:n.value,properties:n.properties}))}))
     assert(!ax.some(n=>n.role?.value==='meter'))
     const expectedProgress=progress&&phase!==3&&phase!==5
     const expectedDividerProgress=separatorMode&&phase===2
     const expectedDividerButton=separatorMode&&phase===7
     const expectedSeparator=separator&&[0,1,3,6,8].includes(phase)
     const separators=ax.filter(n=>n.role?.value==='separator')
     assert.equal(separators.length,expectedSeparator?1:0)
     const progressRows=ax.filter(n=>n.role?.value==='progressbar')
     assert.equal(progressRows.length,Number(expectedProgress)+Number(expectedDividerProgress))
     if(expectedProgress){
       const p=progressRows.find(n=>n.name.value==='Progress sample')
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
     if(expectedSeparator||expectedDividerProgress){
       const row=expectedSeparator?separators[0]:progressRows.find(n=>n.name.value==='Named divider')
       const orientation=phase===1||phase===6?'vertical':'horizontal'
       const prop=k=>row.properties?.find(q=>q.name===k)?.value?.value
       assert.equal(row.name.value,'Named divider')
       assert.notEqual(prop('focusable'),true)
       // Chromium reports settable=true even for a native noninteractive hr.
       // A passive separator has no actual focus or numerical range action.
       if(!expectedSeparator)assert.notEqual(prop('settable'),true)
       const dom=await page.getByRole(expectedSeparator?'separator':'progressbar',{name:'Named divider'}).evaluate(node=>{
         const prior=window.priorDivider
         const order=[...node.parentElement.children].map(n=>n.ariaLabel||n.textContent)
         window.priorDivider=node
         const previous=document.activeElement;node.focus()
         return {focusStayed:document.activeElement===previous&&document.activeElement!==node,orientation:node.getAttribute('aria-orientation'),min:node.getAttribute('aria-valuemin'),max:node.getAttribute('aria-valuemax'),
           now:node.getAttribute('aria-valuenow'),disabled:node.getAttribute('aria-disabled'),tabindex:node.getAttribute('tabindex'),same:node===prior,order}
       })
       assert.equal(dom.tabindex,null);assert(dom.focusStayed)
       assert(dom.order.indexOf('Advance')<dom.order.indexOf('Named divider')&&dom.order.indexOf('Named divider')<dom.order.indexOf('Confirm'))
       if(separator&&[1,2,3].includes(phase))assert(dom.same)
       if(separator&&phase===8)assert(!dom.same)
       if(phase===2)assert(dom.order.indexOf('Named divider')<dom.order.indexOf('Progress sample'))
       else if([0,1,6,8].includes(phase))assert(dom.order.indexOf('Progress sample')<dom.order.indexOf('Named divider'))
       if(expectedSeparator){
         assert.equal(prop('orientation'),orientation)
         assert.equal(dom.orientation,orientation)
         assert.equal(row.value,undefined)
         assert.equal(prop('valuemin'),undefined);assert.equal(prop('valuemax'),undefined)
         assert.equal(dom.min,null);assert.equal(dom.max,null);assert.equal(dom.now,null)
         assert.equal(dom.disabled,phase===6?'true':null)
         if(phase===6)assert.equal(prop('disabled'),true)
       }else{
         assert.equal(row.value.value,30)
         assert.equal(prop('valuemin'),0);assert.equal(prop('valuemax'),100)
         assert.equal(dom.now,'30');assert.equal(dom.orientation,null)
       }
       console.log(JSON.stringify({divider:phase,lane,backend,role:row.role.value,value:row.value,properties:row.properties,dom}))
     }
     assert.equal(ax.filter(n=>n.name?.value==='Named divider').length,Number(expectedDividerProgress||expectedSeparator||expectedDividerButton))
     if(expectedDividerButton)assert.equal(await page.getByRole('button',{name:'Named divider'}).count(),1)
     if(separatorMode&&phase===8){
       assert.equal(await page.getByRole('button',{name:'Named divider'}).count(),0)
       assert.notEqual(await name(),'Named divider')
     }
     assert(!ax.some(n=>['Decorative divider','Invalid progress','Duplicate progress','Generic range conflict','Duplicate separator','Conflicting separator'].includes(n.name?.value)))
     assert.equal(ax.filter(n=>n.name?.value==='Progress sample').length,expectedProgress?1:0)
     const normal=phase!==5
     const buttons=normal?(expectedDividerButton?['Advance','Named divider','Confirm']:['Advance','Confirm']):['Close']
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
       if(expectedDividerButton)await key('Tab','Named divider')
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
// Chromium's settable flag alone does not distinguish passive separators.
// Freeze the browser-native reference and an actual focusable range control.
async function separatorReference(browser){
 const page=await browser.newPage()
 try{
   await page.setContent('<button>Before</button><hr aria-label="Native rule"><span role="separator" aria-label="Passive rule" aria-orientation="vertical"></span><span role="separator" aria-label="Adjustable rule" tabindex="0" aria-valuenow="30"></span><button>After</button>')
   const cdp=await page.context().newCDPSession(page)
   const rows=(await cdp.send('Accessibility.getFullAXTree')).nodes.filter(n=>!n.ignored&&n.role?.value==='separator')
   const rule=n=>rows.find(r=>r.name?.value===n),prop=(r,k)=>r.properties?.find(p=>p.name===k)?.value?.value
   const native=rule('Native rule'),passive=rule('Passive rule'),adjustable=rule('Adjustable rule')
   assert(native&&passive&&adjustable)
   for(const row of [native,passive]){
     assert.notEqual(prop(row,'focusable'),true)
     assert.equal(row.value,undefined)
     assert.equal(prop(row,'valuemin'),undefined);assert.equal(prop(row,'valuemax'),undefined)
   }
   assert.equal(prop(passive,'orientation'),'vertical')
   assert.equal(prop(native,'settable'),prop(passive,'settable'))
   assert.equal(prop(adjustable,'focusable'),true);assert.equal(adjustable.value.value,30)
   await page.getByRole('button',{name:'Before'}).focus()
   await page.keyboard.press('Tab')
   assert.equal(await page.evaluate(()=>document.activeElement.ariaLabel),'Adjustable rule')
   await page.keyboard.press('Tab')
   assert.equal(await page.evaluate(()=>document.activeElement.textContent),'After')
   console.log('PASS native HTML/ARIA passive reference',JSON.stringify(rows.map(r=>({name:r.name.value,value:r.value,properties:r.properties}))))
 }finally{await page.close()}
}
async function main(){
 const browser=await chromium.launch({executablePath:process.env.CHROME,headless:true,args:['--disable-background-networking','--no-first-run','--enable-gpu','--use-angle=metal']})
 try{
   if(separatorMode)await separatorReference(browser)
   for(const backend of ['Canvas 2D','WebGPU']){
     for(const lane of ['baseline','current'])await replay(browser,lane,backend)
     if(progressMode){
       await replay(browser,'current',backend,{hostLane:'baseline'})
       await replay(browser,'baseline',backend,{hostLane:'current'})
       for(const fault of separatorMode?['separator-payload','separator-unknown','separator-short','separator-role']:['bad-bounds','unknown-tag','short-copy','foreign-role'])await replay(browser,'current',backend,{fault})
     }
   }
 }finally{await browser.close()}
}
main().catch(e=>{console.error(e);process.exitCode=1})
