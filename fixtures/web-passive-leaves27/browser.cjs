const assert=require('node:assert/strict')
const path=require('node:path')
const {chromium}=require(process.env.PLAYWRIGHT_MODULE||'playwright-core')
const root=path.resolve(process.argv[2])
async function replay(browser,lane,backend,fault=false,pure=false){
 const page=await browser.newPage({viewport:{width:480,height:pure?1000:440},deviceScaleFactor:1,reducedMotion:'reduce'})
 page.setDefaultTimeout(5000)
 const errors=[];page.on('pageerror',e=>errors.push(e.message))
 await page.route('**/*',route=>{
   const {origin,pathname}=new URL(route.request().url())
   if(origin!=='http://127.0.0.1')return route.abort()
   if(pathname==='/')return route.fulfill({path:path.join(root,lane,'index.html')})
   if(!/^\/[\w-]+\.(js|ttf|wasm|wgsl)$/.test(pathname))return route.abort()
   return route.fulfill({path:path.join(root,lane,pathname)})
 })
 await page.addInitScript(backend=>{
   if(backend==='Canvas 2D')Object.defineProperty(navigator,'gpu',{value:undefined})
   window.paints=[]
   window.leafCopies=[]
   const instantiate=WebAssembly.instantiate
   WebAssembly.instantiate=async(...args)=>{
     const r=await instantiate.apply(WebAssembly,args),e=(r.instance??r).exports
     if(!e?.read_surface_passive_leaves)return r
     const exports={...e,read_surface_passive_leaves:(...a)=>{
       const n=e.read_surface_passive_leaves(...a)
       leafCopies.push(n)
       return window.shortLeaves&&n?n-1:n
     }}
     return r.instance?{...r,instance:{exports}}:{exports}
   }
   const fill=CanvasRenderingContext2D.prototype.fillText
   CanvasRenderingContext2D.prototype.fillText=function(text,...args){paints.push(text);return fill.call(this,text,...args)}
 },backend)
 const name=()=>page.evaluate(()=>document.activeElement?.ariaLabel||document.activeElement?.textContent)
 const focus=async n=>{await page.getByRole('button',{name:n,exact:true}).focus()}
 const key=async(k,n)=>{await page.keyboard.press(k);assert.equal(await name(),n)}
 const hit=async n=>{const b=await page.getByRole('button',{name:n,exact:true}).boundingBox();assert(b);await page.mouse.click(b.x+b.width/2,b.y+b.height/2)}
 const wait=async state=>{await page.waitForFunction(n=>window.accepted===n,state);await page.evaluate(()=>new Promise(r=>requestAnimationFrame(()=>requestAnimationFrame(r))))}
 try{
   await page.goto('http://127.0.0.1/'+(pure?'?pure=1':''))
   await page.evaluate(()=>window.ready)
   await page.waitForFunction(b=>document.querySelector('#status').textContent==='Blood / Wasm / '+b,backend)
   const cdp=await page.context().newCDPSession(page)
   if(pure){
     await wait(100)
     const ax=(await cdp.send('Accessibility.getFullAXTree')).nodes.filter(n=>!n.ignored)
     const rows=ax.filter(n=>n.role?.value==='StaticText'&&/^Item \d+$/.test(n.name?.value)).map(n=>n.name.value)
     assert.deepEqual(rows,Array.from({length:40},(_,i)=>'Item '+i))
     assert.equal(await page.getByRole('img',{name:'Passive chart'}).count(),1)
     assert.equal(await page.locator('#access button,#access input').count(),0)
     assert.equal(await page.evaluate(()=>leafCopies.at(-1)),41)
     assert(await page.evaluate(()=>paints.includes('Item 0')&&paints.includes('Item 39')))
     await focus('Before surface');await key('Tab','After surface')
     console.log('PASS passive-only nested column 41 leaves and zero controls',backend)
     return []
   }
   if(fault){
     await wait(0)
     await page.evaluate(()=>{window.shortLeaves=true})
     await hit('Advance')
     await page.locator('#error').filter({hasText:'Incomplete semantic owner plane'}).waitFor({state:'visible'})
     assert.equal(await page.evaluate(()=>accepted),0)
     assert.equal(await page.getByText('Updated note',{exact:true}).count(),0)
     assert.equal(await page.getByRole('img',{name:'Updated chart'}).count(),0)
     console.log('PASS incomplete passive transfer refused',backend)
     return []
   }
   let initial,initialLeafIds,receipts=[]
   for(const state of [0,1,2,3,0]){
     if(initial){await page.evaluate(()=>{window.paints=[]});await hit('Advance')}
     await wait(state)
     const first=state===1?'Updated note':'Initial note',image=state===1?'Updated chart':'Sample chart'
     const ax=(await cdp.send('Accessibility.getFullAXTree')).nodes
     const map=new Map(ax.map(n=>[n.nodeId,n])),ordered=[]
     function walk(node){
       if(!node)return
       const r=node.role?.value,n=node.name?.value
       if(!node.ignored&&['StaticText','image','button'].includes(r))ordered.push([r,n])
       for(const id of node.childIds??[])walk(map.get(id))
     }
     for(const node of ax.filter(n=>!n.parentId))walk(node)
     const names=new Set(['Initial note','Updated note','Sample chart','Updated chart','Decorative caption','Trailing note','Advance','Confirm'])
     const selected=ordered.filter(([,n])=>names.has(n))
     const expect=lane==='parent'?[['button','Advance'],['button','Confirm']]:[
       ['StaticText',first],...(state===2?[]:[['image',image]]),['button','Advance'],
       ...(state===3?[]:[['StaticText','Trailing note']]),['button','Confirm']]
     assert.deepEqual(selected,expect)
     const paint=await page.evaluate(()=>paints)
     assert(paint.includes(first)&&paint.includes('Decorative caption')&&paint.includes('Advance')&&paint.includes('Confirm'))
     if(state!==3)assert(paint.includes('Trailing note'))
     const surfaceBox=await page.locator('#surface').boundingBox()
     const advanceBox=await page.getByRole('button',{name:'Advance'}).boundingBox()
     const confirmBox=await page.getByRole('button',{name:'Confirm'}).boundingBox()
     const y0=advanceBox.y+advanceBox.height-surfaceBox.y+4, y1=confirmBox.y-surfaceBox.y-4
     const png=await page.locator('#surface').screenshot()
     const ink=await page.evaluate(async ({data,y0,y1})=>{
       const im=new Image();im.src=data;await im.decode()
       const c=document.createElement('canvas');c.width=im.width;c.height=im.height
       const ctx=c.getContext('2d');ctx.drawImage(im,0,0)
       const pixels=ctx.getImageData(0,0,c.width,c.height).data
       let green=0,blue=0,secondWhite=0
       for(let j=0;j<pixels.length;j+=4){
         const [r,g,b]=pixels.subarray(j,j+3)
         if(g>180&&r<30&&b<30)green++
         if(b>180&&r<30&&g<30)blue++
         const y=Math.floor(j/4/c.width)
         if(y>=y0&&y<y1&&r>200&&g>200&&b>200)secondWhite++
       }
       return {green,blue,secondWhite}
     },{data:'data:image/png;base64,'+png.toString('base64'),y0,y1})
     assert.equal(ink.green>100,state!==2);assert(ink.blue>100);assert.equal(ink.secondWhite>10,state!==3)
     const ids=await page.locator('#access button').evaluateAll(bs=>bs.map(b=>[b.ariaLabel,b.dataset.id]))
     if(!initial){initial=ids;await page.evaluate(()=>window.startNodes=[...document.querySelectorAll('#access button')])}
     assert.deepEqual(ids,initial)
     assert(await page.evaluate(()=>startNodes.every((b,i)=>b===document.querySelectorAll('#access button')[i])))
     assert.equal(await page.locator('#access button').count(),2)
     if(receipts.length)assert.equal(await name(),'Advance')
     if(lane==='candidate'){
       const leaves=await page.locator('#access [data-passive-leaf]').evaluateAll(es=>es.map(e=>({
         id:e.id,name:e.getAttribute('aria-label')||e.textContent,tag:e.tagName,tab:e.getAttribute('tabindex'),pointer:getComputedStyle(e).pointerEvents})))
       assert.equal(leaves.length,expect.length-2)
       assert.equal(await page.evaluate(()=>leafCopies.at(-1)),expect.length-2)
       assert(leaves.every(e=>e.tab===null&&e.pointer==='none'&&e.tag!=='BUTTON'&&e.tag!=='INPUT'))
       if(state===0&&!receipts.length)await page.evaluate(()=>window.originalLeaves=[...document.querySelectorAll('[data-passive-leaf]')])
       if(state===1)assert(await page.evaluate(()=>originalLeaves.every((e,i)=>e===document.querySelectorAll('[data-passive-leaf]')[i])))
       if(state===2)assert(await page.evaluate(()=>!originalLeaves[1].isConnected))
       if(state===3)assert(await page.evaluate(()=>!originalLeaves[2].isConnected))
       assert.equal(new Set(leaves.map(e=>e.id)).size,leaves.length)
       if(!initialLeafIds)initialLeafIds=leaves.map(e=>e.id)
       assert.deepEqual(leaves.map(e=>e.id),initialLeafIds.filter((_,i)=>!(state===2&&i===1)&&!(state===3&&i===2)))
     }
     receipts.push({state,ax:selected,ink})
     console.log(lane,backend,JSON.stringify(receipts.at(-1)))
   }
   await focus('Before surface');await key('Tab','Advance');await key('Tab','Confirm');await key('Tab','After surface')
   await key('Shift+Tab','Confirm');await page.keyboard.press('Enter');await wait(4)
   assert.equal(await name(),'Confirm')
   assert.deepEqual(errors,[])
   await page.evaluate(async()=>{const stop=await ready;stop()})
   assert.equal(await page.locator('#access [data-passive-leaf],#access button').count(),0)
   return receipts
 }finally{await page.close()}
}
async function main(){
 const browser=await chromium.launch({executablePath:process.env.CHROME,headless:true,args:['--disable-background-networking','--no-first-run','--enable-gpu','--use-angle=metal']})
 try{
   for(const backend of ['Canvas 2D','WebGPU']){
     const parent=await replay(browser,'parent',backend)
     if(!process.argv.includes('--parent-only')){
       const candidate=await replay(browser,'candidate',backend)
       assert.deepEqual(candidate.map(r=>r.ink),parent.map(r=>r.ink))
       await replay(browser,'candidate',backend,true)
       await replay(browser,'candidate',backend,false,true)
     }
   }
 }finally{await browser.close()}
}
main().catch(e=>{console.error(e);process.exitCode=1})
