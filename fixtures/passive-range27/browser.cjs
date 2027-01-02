const assert=require('node:assert/strict')
const path=require('node:path')
const {chromium}=require(process.env.PLAYWRIGHT_MODULE||'playwright-core')
const root=path.resolve(process.argv[2])
async function replay(browser,lane,backend){
 const page=await browser.newPage({viewport:{width:320,height:320},deviceScaleFactor:1,reducedMotion:'reduce'})
 page.setDefaultTimeout(5000)
 const errors=[];page.on('pageerror',e=>errors.push(e.message))
 await page.route('**/*',route=>{
   const {origin,pathname}=new URL(route.request().url())
   if(origin!=='http://127.0.0.1')return route.abort()
   if(pathname==='/')return route.fulfill({path:path.join(root,lane,'index.html')})
   if(!/^\/[\w-]+\.(js|ttf|wasm|wgsl)$/.test(pathname))return route.abort()
   return route.fulfill({path:path.join(root,lane,pathname)})
 })
 // The stock host predates onState. Observe the actual Surface after each
 // successful step, without changing its declarations, bindings or DOM.
 await page.addInitScript(backend=>{
   if(backend==='Canvas 2D')Object.defineProperty(navigator,'gpu',{value:undefined})
   const instantiate=WebAssembly.instantiate
   WebAssembly.instantiate=async(...args)=>{
     const r=await instantiate.apply(WebAssembly,args),e=(r.instance??r).exports
     if(!e?.read_surface_state)return r
     const exports={...e,step_surface:(...a)=>{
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
   await page.goto('http://127.0.0.1/'+(lane==='baseline'?'?stock=1':''))
   await page.evaluate(()=>window.ready)
   await page.waitForFunction(b=>document.querySelector('#status').textContent==='Blood / Wasm / '+b,backend)
   const cdp=await page.context().newCDPSession(page)
   let initial
   for(const phase of [0,1,2,3,4,5,6]){
     if(phase){await focus(phase===6?'Close':'Advance');await page.keyboard.press('Enter')}
     await wait(phase)
     const ax=(await cdp.send('Accessibility.getFullAXTree')).nodes.filter(n=>!n.ignored)
     const relevant=ax.filter(n=>/^(Progress sample|Named divider|Decorative divider|Passive note|Adjustable sample|Advance|Confirm|Close)$/.test(n.name?.value??''))
     const roles=relevant.map(n=>[n.role.value,n.name.value])
     console.log(JSON.stringify({lane,backend,phase,roles,range:relevant.filter(n=>n.role.value==='slider').map(n=>({value:n.value,properties:n.properties}))}))
     assert(!ax.some(n=>['progressbar','meter','separator'].includes(n.role?.value)))
     assert(!ax.some(n=>n.name?.value==='Decorative divider'))
     assert(!ax.some(n=>['Progress sample','Named divider'].includes(n.name?.value)))
     const normal=phase!==5
     const buttons=normal?['Advance','Confirm']:['Close']
     assert.deepEqual(roles.filter(([r])=>r==='button').map(([,n])=>n),lane==='baseline'&&phase===6?['Advance','Adjustable sample','Confirm']:buttons)
     if(phase<5){
       const handles=await page.evaluate(()=>{
         const nodes=[...document.querySelectorAll('#access button')]
         if(!window.original)window.original=nodes
         return nodes.length===2&&nodes.every((n,i)=>n===window.original[i])
       })
       assert(handles,'ordinary button DOM identity/order changed')
     }
     if(lane==='current'&&normal)assert(roles.some(([r,n])=>r==='StaticText'&&n==='Passive note'))
     if(phase===5){
       assert(!roles.some(([,n])=>n==='Passive note'))
       await focus('Close');assert.equal(await name(),'Close')
     }else{
       await focus('Before surface')
       await key('Tab','Advance')
       if(phase===6){
         await key('Tab','Adjustable sample')
         const slider=relevant.find(n=>n.name.value==='Adjustable sample')
         if(lane==='current'){
           assert.equal(slider.role.value,'slider')
           assert.equal(slider.value.value,60)
           assert.equal(slider.properties.find(p=>p.name==='valuemin').value.value,0)
           assert.equal(slider.properties.find(p=>p.name==='valuemax').value.value,100)
         }
         await page.keyboard.press('ArrowUp');await wait(lane==='current'?16:6)
         if(lane==='current'){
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
   for(const backend of ['Canvas 2D','WebGPU'])for(const lane of ['baseline','current'])await replay(browser,lane,backend)
 }finally{await browser.close()}
}
main().catch(e=>{console.error(e);process.exitCode=1})
