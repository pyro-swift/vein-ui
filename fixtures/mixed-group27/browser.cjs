const assert=require('node:assert/strict'),path=require('node:path')
const {chromium}=require(process.env.PLAYWRIGHT_MODULE||'playwright-core')
const site=path.resolve(process.argv[2]),strict=process.argv.includes('--strict'),font=process.argv.includes('--font')
const hostOverride=process.argv.includes('--host-override')?path.resolve(process.argv[process.argv.indexOf('--host-override')+1]):null
const loc=(p,n)=>p.locator('#surface [aria-label="'+n+'"]')
async function run(browser,backend){
 const page=await browser.newPage({viewport:{width:358,height:400},reducedMotion:'reduce'})
 page.setDefaultTimeout(4000)
 const errors=[];page.on('pageerror',e=>errors.push(e.message))
 await page.route('**/*',route=>{
  const {origin,pathname}=new URL(route.request().url())
  if(origin!=='http://127.0.0.1')return route.abort()
  if(pathname==='/')return route.fulfill({path:path.join(site,'index.html')})
  if(pathname==='/host.js'&&hostOverride)return route.fulfill({path:hostOverride})
  if(!/^\/[\w-]+\.(js|wasm|wgsl|ttf)$/.test(pathname))return route.abort()
  return route.fulfill({path:path.join(site,pathname)})
 })
 if(backend==='Canvas 2D')await page.addInitScript(()=>{if(navigator.gpu)navigator.gpu.requestAdapter=async()=>null})
 try{
  await page.goto('http://127.0.0.1/'+(font?'?font=1':''))
  await page.evaluate(async()=>{await ready})
  await page.waitForFunction(b=>document.querySelector('#status').textContent==='Blood / Wasm / '+b,backend)
  if(font)assert(await page.evaluate(()=>[...document.fonts].some(f=>f.status==='loaded'&&f.family.includes('BloodFace'))))
  const cdp=await page.context().newCDPSession(page),s=()=>page.evaluate(()=>states.at(-1))
  const settle=()=>page.evaluate(()=>new Promise(r=>requestAnimationFrame(()=>requestAnimationFrame(r))))
  const hit=async name=>{const b=await loc(page,name).boundingBox();assert(b&&b.width>0&&b.height>0);await page.mouse.click(b.x+b.width/2,b.y+b.height/2);await settle()}
  const at=async name=>assert.equal(await page.evaluate(()=>document.activeElement?.ariaLabel),name)
  const reports=[]
  const stable=new Map(),stableList=new Map()
  let groupId=null
  async function capture(stage,left,right,clear,named=true,replaced=false){
   const nodes=(await cdp.send('Accessibility.getFullAXTree')).nodes.filter(n=>!n.ignored)
   const ax=(role,name)=>nodes.find(n=>n.role?.value===role&&n.name?.value===name)
   const group=ax('group','Collection')
   const dom=await page.evaluate(()=>[...document.querySelectorAll('#surface [aria-label]')].map(e=>({name:e.ariaLabel,role:e.getAttribute('role'),id:e.id,key:e.dataset.id,owns:e.getAttribute('aria-owns'),position:e.getAttribute('aria-posinset'),size:e.getAttribute('aria-setsize')})))
   const find=name=>dom.find(n=>n.name===name)
   const expect=['Search',...(clear?['Clear']:[]),'Bulk A',...(left?['List A']:[]),'Bulk B',...(right?['List B']:[]),'Quantity']
   const children=group?nodes.filter(n=>n.parentId===group.nodeId).map(n=>n.name?.value):[]
   const g=find('Collection')
   const domChildren=g?.owns?.split(' ').map(id=>dom.find(n=>n.id===id)?.name)??[]
   const truthful=!!group&&expect.length===children.length&&expect.every((name,i)=>children[i]===name)&&JSON.stringify(domChildren)===JSON.stringify(expect)
   if(strict&&named){
    assert(truthful,JSON.stringify({stage,expect,children,domChildren,group:g}))
    if(groupId===null)groupId=g.id
    else if(!replaced)assert.equal(g.id,groupId)
   }
   if(!named){assert(!group);assert(!g)}
   const field=ax('textbox','Search'),quantity=ax('spinbutton','Quantity')
   assert(field&&quantity)
   assert.equal(await loc(page,'Search').getAttribute('aria-required'),'true')
   assert.equal(await loc(page,'Quantity').getAttribute('aria-valuemin'),'0')
   assert.equal(await loc(page,'Quantity').getAttribute('aria-valuemax'),'9')
   for(const [title,shown,keys] of [['List A',left,[1,2]],['List B',right,[3,4]]]){
    const list=ax('list',title),d=find(title)
    if(!shown){assert(!list&&!d);for(const k of keys)assert(!find('Inspect '+k));continue}
    assert(list&&d&&d.role==='list'&&d.id)
    if(!replaced&&stableList.has(title))assert.equal(d.id,stableList.get(title))
    stableList.set(title,d.id)
    for(const [i,key] of keys.entries()){
     const item=ax('listitem','Entry '+key),a=ax('button','Inspect '+key),r=find('Entry '+key),b=find('Inspect '+key)
     assert(item&&a&&r&&b&&item.parentId===list.nodeId&&a.parentId===item.nodeId)
     assert.equal(r.position,String(i+1));assert.equal(r.size,'2')
     assert.equal(r.owns,b.id);assert(d.owns.split(' ').includes(r.id))
     if(!replaced&&stable.has(key))assert.equal(b.key,stable.get(key))
     stable.set(key,b.key)
     assert.equal(await loc(page,'Inspect '+key).count(),1)
     assert.equal(await loc(page,'Inspect '+key).isDisabled(),key===2)
     assert.equal(await loc(page,'Inspect '+key).getAttribute('aria-selected'),null)
    }
   }
   assert.equal(await page.getByRole('listbox').count(),0);assert.equal(await page.getByRole('option').count(),0)
   reports.push({stage,children,domChildren,truthful,groupId:g?.id??null,axes:nodes.filter(n=>['group','list','listitem','spinbutton','textbox','button'].includes(n.role?.value)).map(n=>({name:n.name?.value,role:n.role?.value,id:n.nodeId,parent:n.parentId})),dom})
   return truthful
  }
  const wire=await page.evaluate(async(font)=>{
   const {openWindow,loadTextFonts}=await import('./window.js'),{EV}=await import('./abi.js')
   const bytes=await(await fetch('./surface.wasm')).arrayBuffer()
   const fonts=font?await loadTextFonts([{face:16,url:'Figtree.ttf',weight:500,range:[300,900]}]):null
   const frames=[]
   for(const mode of [0,1,2]){
    const ui=font?await openWindow(bytes,358,340,true,fonts,mode+16):await openWindow(bytes,358,340,true,mode)
    try{
     const f=ui.step(1000,EV.tick)
     const shape=r=>({id:r.id.toString(),parent:r.parent.toString(),role:r.role,name:r.name,choice:r.choice,list:r.list,flags:r.flags,pos:r.posInSet,size:r.setSize})
     frames.push({mode,controls:f.controls.map(shape),owners:f.groupOwners.map(shape),legacy:f.semanticOwners.map(shape)})
    }finally{ui.close()}
   }
   return frames
  },font)
  console.log('WIRE',JSON.stringify({backend,font,wire}))
  assert.equal(await s(),304)
  const initial=await capture('initial',true,true,false)
  await loc(page,'Quantity').focus();await page.keyboard.press('ArrowUp');await settle();assert.equal(await s(),404)
  await loc(page,'Search').focus();await page.keyboard.press('Tab');await at('Bulk A')
  await hit('Bulk A');assert.equal(await s(),110404);await settle();assert.equal(await s(),110404)
  await loc(page,'Search').focus();await page.keyboard.insertText('left');await at('Search');await settle();assert.equal(await s(),110405)
  const left=await capture('left-only',true,false,true)
  await page.keyboard.press('Tab');await at('Clear')
  await hit('Clear');await at('Search');assert.equal(await s(),110404)
  await capture('restored',true,true,false)
  await page.keyboard.insertText('right');await at('Search');await settle();assert.equal(await s(),110406)
  const right=await capture('right-only',false,true,true)
  await hit('Inspect 3');assert.equal(await s(),203406);await settle();assert.equal(await s(),203406)
  await hit('Clear');await at('Search');assert.equal(await s(),203404)
  await page.setViewportSize({width:700,height:400});await settle();await capture('wide',true,true,false)
  await page.setViewportSize({width:358,height:400});await settle();await capture('narrow',true,true,false)
  await page.evaluate(()=>{window.oldSearch=document.querySelector('input[aria-label="Search"]')})
  await hit('Replace');await at('Search');assert.equal(await s(),203414)
  assert(await page.evaluate(()=>!oldSearch.isConnected))
  await capture('replaced',true,true,false,true,true)
  await hit('Toggle name');await capture('unnamed',true,true,false,false)
  assert(!await loc(page,'Collection').count())
  await hit('Toggle name');groupId=null;await capture('named-again',true,true,false)
  assert.deepEqual(errors,[]);assert.equal(await page.locator('#error').isVisible(),false)
  if(!strict){assert(!initial&&!left&&!right);assert.deepEqual(reports.find(x=>x.stage==='left-only').children,['Clear'])}
  console.log('RESULT',JSON.stringify({backend,font,initial,left,right,reports}))
 }finally{await page.close()}
}
;(async()=>{
 const browser=await chromium.launch({executablePath:process.env.CHROME,headless:true,args:['--disable-background-networking','--no-first-run','--enable-gpu','--use-angle=metal']})
 try{for(const backend of ['Canvas 2D','WebGPU'])await run(browser,backend)}finally{await browser.close()}
})().catch(e=>{console.error(e);process.exitCode=1})
