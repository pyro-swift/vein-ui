const assert=require('node:assert/strict')
const path=require('node:path')
const {chromium}=require(process.env.PLAYWRIGHT_MODULE||'playwright-core')
const site=path.resolve(process.argv[2]),registered=process.argv.includes('--font')
const loc=(page,name)=>page.locator('#surface [aria-label="'+name+'"]')
const requirements=process.argv.includes('--require-name')||process.argv.includes('--require-trigger')
const typed=process.argv.includes('--typed')
const diagnose=process.argv.includes('--diagnose-mode3')
const hostOverride=process.argv.includes('--host-override')?path.resolve(process.argv[process.argv.indexOf('--host-override')+1]):null
async function click(page,name){
  const b=await loc(page,name).boundingBox()
  assert(b&&b.width>0&&b.height>0)
  await page.mouse.click(b.x+b.width/2,b.y+b.height/2)
}
async function snapshot(page,cdp){
  const dom=await page.evaluate(()=>({
    active:document.activeElement?.ariaLabel??document.activeElement?.id,
    serial:document.querySelector('#counter').textContent,
    inert:document.querySelector('#access').inert,
    nodes:[...document.querySelectorAll('#surface [aria-label]')].map(e=>({
      name:e.ariaLabel,role:e.getAttribute('role'),id:e.id,
      expanded:e.getAttribute('aria-expanded'),popup:e.getAttribute('aria-haspopup'),
      controls:e.getAttribute('aria-controls'),modal:e.getAttribute('aria-modal')
    }))
  }))
  const {nodes}=await cdp.send('Accessibility.getFullAXTree')
  return {dom,ax:nodes.filter(n=>!n.ignored&&n.name?.value).map(n=>({
    name:n.name.value,role:n.role?.value,nodeId:n.nodeId,parentId:n.parentId,properties:Object.fromEntries((n.properties??[]).filter(p=>['expanded','hasPopup','controls','modal'].includes(p.name)).map(p=>[p.name,p.value?.value??p.value?.relatedNodes?.map(x=>x.idref)]))
  }))}
}
const find=(s,name)=>s.dom.nodes.find(n=>n.name===name)
const ax=(s,role,name)=>s.ax.some(n=>n.role===role&&n.name===name)
function genuine(s,name,expanded){
  const n=find(s,name)
  const a=s.ax.find(n=>n.role==='button'&&n.name===name)
  return !!(n&&a&&n.popup==='dialog'&&n.expanded===String(expanded)&&a.properties.hasPopup==='dialog'&&a.properties.expanded===expanded&&
    (expanded||n.controls===null))
}
function related(s,name,dialog){
  const t=find(s,name),p=s.dom.nodes.find(n=>n.role==='dialog'&&n.name===dialog)
  return !!(t&&p&&p.id&&t.controls===p.id)
}
async function run(browser,backend,mode){
  const page=await browser.newPage({viewport:{width:600,height:540},deviceScaleFactor:1,reducedMotion:'reduce'})
  page.setDefaultTimeout(4000)
  const errors=[],fonts=[]
  page.on('pageerror',e=>errors.push(e.message))
  await page.route('**/*',route=>{
    const {origin,pathname}=new URL(route.request().url())
    if(origin!=='http://127.0.0.1')return route.abort()
    if(pathname==='/')return route.fulfill({path:path.join(site,'index.html')})
    if(pathname==='/host.js'&&hostOverride)return route.fulfill({path:hostOverride})
    if(pathname.endsWith('.ttf'))fonts.push(pathname)
    if(!/^\/[\w-]+\.(js|wasm|wgsl|ttf)$/.test(pathname))return route.abort()
    return route.fulfill({path:path.join(site,pathname)})
  })
  if(backend==='Canvas 2D')await page.addInitScript(()=>{if(navigator.gpu)navigator.gpu.requestAdapter=async()=>null})
  try{
    await page.goto('http://127.0.0.1/?mode='+mode+(registered?'&font=1':''),{waitUntil:'domcontentloaded'})
    await page.evaluate(async()=>{await ready})
    await page.waitForFunction(b=>document.querySelector('#status').textContent==='Blood / Wasm / '+b,backend)
    assert.deepEqual(fonts,registered?['/Figtree.ttf']:[])
    assert.equal(await page.evaluate(()=>[...document.fonts].some(f=>f.status==='loaded'&&f.family.includes('BloodFace'))),registered)
    const cdp=await page.context().newCDPSession(page)
    if(typed&&mode===3){
      const config=loc(page,'Configure')
      await page.evaluate(()=>{window.originalTrigger=document.querySelector('button[aria-label="Configure"]')})
      assert.equal(await config.getAttribute('aria-haspopup'),'dialog')
      // The same control becomes an open select-only combo in one accepted
      // frame. Its new list relation must survive dialog attribute cleanup.
      const initial=diagnose?await snapshot(page,cdp):null
      await click(page,'Details')
      if(diagnose){
        await page.evaluate(()=>new Promise(r=>requestAnimationFrame(()=>requestAnimationFrame(r))))
        const actual=await snapshot(page,cdp)
        const wires=await page.evaluate(async(registered)=>{
          const {openWindow,loadTextFonts}=await import('./window.js')
          const {EV,A11Y_ACT}=await import('./abi.js')
          const {semantics}=await import('./host.js')
          const bytes=await(await fetch('./surface.wasm')).arrayBuffer()
          const fonts=registered?await loadTextFonts([{face:16,url:'Figtree.ttf',weight:500,range:[300,900]}]):null
          const ui=registered?await openWindow(bytes,600,300,true,fonts,19):await openWindow(bytes,600,300,true,3)
          const sync=semantics(document.createElement('div'),document.createElement('div'),()=>{},()=>{})
          try{
            const first=ui.step(1000,EV.tick),detail=first.controls.find(c=>c.name==='Details').id
            const next=ui.step(1001,EV.a11yAction,A11Y_ACT.press,Number(detail&0xffffffffn),Number(detail>>32n))
            const summarize=f=>({
              semanticOwners:f.semanticOwners,groupOwners:f.groupOwners,
              controls:f.controls.map(c=>({id:c.id,name:c.name,role:c.role,flags:c.flags,list:c.list,choice:c.choice,parent:c.parent}))
            })
            const plan=sync.prepare(next)
            return JSON.parse(JSON.stringify({first:summarize(first),next:summarize(next),
              acceptedSelect:[...(plan.triggers??new Map()).keys()],acceptedDialog:[...(plan.dialogTriggers??new Map()).keys()]},
              (_,v)=>typeof v==='bigint'?v.toString():v))
          }finally{sync.destroy();ui.close()}
        },registered)
        console.log(JSON.stringify({initial,actual,wires,status:await page.locator('#status').textContent(),error:await page.locator('#error').textContent(),errors}))
        return null
      }
      await page.waitForFunction(()=>originalTrigger.role==='combobox'&&originalTrigger.getAttribute('aria-expanded')==='true')
      const combo=await snapshot(page,cdp),trigger=find(combo,'Configure')
      assert.equal(trigger.popup,null)
      assert(trigger.controls&&combo.dom.nodes.some(n=>n.id===trigger.controls&&n.role==='listbox'))
      assert(ax(combo,'combobox','Configure')&&ax(combo,'option','One'))
      assert.equal(await page.evaluate(()=>originalTrigger===document.querySelector('button[aria-label="Configure"]')),true)
      await click(page,'One')
      await page.waitForFunction(()=>originalTrigger.role==='combobox'&&originalTrigger.getAttribute('aria-expanded')==='false')
      assert.equal(await config.getAttribute('aria-controls'),null)
      await click(page,'Details')
      await page.waitForFunction(()=>originalTrigger.getAttribute('role')===null&&originalTrigger.getAttribute('aria-expanded')==='true')
      assert.equal(await config.getAttribute('aria-controls'),null)
      assert.equal(await config.getAttribute('aria-haspopup'),null)
      assert.equal(await page.locator('[role=listbox]').count(),0)
      await click(page,'Details')
      await page.waitForFunction(()=>originalTrigger.getAttribute('aria-haspopup')==='dialog'&&originalTrigger.getAttribute('aria-expanded')==='false')
      assert.equal(await config.getAttribute('aria-controls'),null)
      assert.equal(await page.evaluate(()=>originalTrigger===document.querySelector('button[aria-label="Configure"]')),true)
      // An ordinary named dialog with only a composite editor is not a valid
      // owner witness. It must keep the actual editor and not reject the frame.
      await click(page,'Configure')
      const input=page.locator('#surface input[aria-label="Suggestions"]')
      await input.waitFor({state:'visible'})
      await page.waitForFunction(()=>document.activeElement?.ariaLabel==='Suggestions')
      assert.equal(await input.getAttribute('aria-autocomplete'),'list')
      assert.equal(await input.getAttribute('aria-expanded'),'false')
      await page.keyboard.type('abc')
      await page.waitForFunction(()=>document.querySelector('input[aria-label="Suggestions"]')?.value==='abc')
      await page.evaluate(()=>{window.originalEditor=document.querySelector('input[aria-label="Suggestions"]')})
      const editor=await snapshot(page,cdp)
      assert(ax(editor,'combobox','Suggestions')&&!editor.ax.some(n=>n.role==='dialog'))
      assert.equal(find(editor,'Configure').popup,null)
      assert.equal(find(editor,'Configure').controls,null)
      await click(page,'Review')
      await page.waitForFunction(()=>!originalEditor.isConnected&&document.activeElement?.ariaLabel==='Suggestions')
      assert.equal(await input.inputValue(),'abc')
      assert.equal(await input.getAttribute('aria-autocomplete'),'list')
      await click(page,'Review')
      await page.waitForFunction(()=>document.activeElement?.ariaLabel==='Review')
      assert.equal(await input.count(),0)
      assert.equal(await loc(page,'Review').getAttribute('aria-haspopup'),'dialog')
      assert.equal(await loc(page,'Review').getAttribute('aria-expanded'),'false')
      assert.equal(await page.locator('#error').isVisible(),false)
      assert.deepEqual(errors,[])
      console.log('PASS composite-only fallback and same-control popup-role transition',backend,registered?'font':'ordinary')
      return null
    }
    const closed=await snapshot(page,cdp)
    for(const n of ['Configure','Review','Details']) assert(ax(closed,'button',n))
    assert.equal(find(closed,'Details').expanded,'true')
    assert.equal(find(closed,'Details').popup,null)
    assert.equal(find(closed,'Details').controls,null)
    assert(!closed.ax.some(n=>n.role==='dialog'))
    if(typed){
      assert(ax(closed,'button','Invalid popup'))
      assert.equal(find(closed,'Invalid popup').popup,null)
      assert.equal(find(closed,'Invalid popup').controls,null)
      assert.notEqual(find(closed,'Invalid popup').expanded,'true')
    }
    // A normal keyboard entry uses the existing real trigger action.
    if(typed){await loc(page,'Configure').focus();await page.keyboard.press('Enter')}
    else await click(page,'Configure')
    await loc(page,'Done').waitFor({state:'attached'})
    await page.waitForFunction(()=>document.activeElement?.ariaLabel==='Done')
    const opened=await snapshot(page,cdp)
    assert.equal(opened.dom.inert,mode===1)
    assert(ax(opened,'button','Done'))
    if(mode!==1){
      assert.equal(find(opened,'Configure').expanded,'true')
      assert.notEqual(find(opened,'Review').expanded,'true')
      assert.equal(find(opened,'Details').expanded,'true')
      assert.equal(find(opened,'Details').popup,null)
      assert.equal(find(opened,'Details').controls,null)
    }else assert(!ax(opened,'button','Configure'))
    const anchor=await loc(page,'Done').boundingBox()
    await page.mouse.click(anchor.x+145,anchor.y+10)
    await loc(page,mode===2?'Done after panel':'Done').waitFor({state:'attached'})
    await click(page,'Replace')
    await loc(page,mode===2?'Done after panel':'Done').waitFor({state:'attached'})
    await page.waitForFunction(()=>document.activeElement?.ariaLabel==='Done'||document.activeElement?.ariaLabel==='Done after panel')
    const replaced=await snapshot(page,cdp)
    assert.equal(replaced.dom.inert,mode===1)
    assert(!ax(replaced,'dialog','Adjust settings'))
    if(mode!==1){
      assert.notEqual(find(replaced,'Configure').expanded,'true')
      assert.equal(find(replaced,'Review').expanded,'true')
      assert.equal(find(replaced,'Details').popup,null)
      assert.equal(find(replaced,'Details').controls,null)
    }
    await click(page,mode===2?'Done after panel':'Done')
    await page.waitForFunction(()=>document.activeElement?.ariaLabel==='Review')
    const returned=await snapshot(page,cdp)
    assert.equal(returned.dom.inert,false)
    assert(!returned.ax.some(n=>n.role==='dialog'))
    assert.equal(find(returned,'Details').expanded,'true')
    assert.equal(find(returned,'Details').popup,null)
    assert.equal(find(returned,'Details').controls,null)
    for(const n of ['Configure','Review'])assert.notEqual(find(returned,n).expanded,'true')
    await click(page,'Configure')
    await page.waitForFunction(()=>document.activeElement?.ariaLabel==='Done')
    const reopened=await snapshot(page,cdp)
    assert(!ax(reopened,'dialog','Review settings'))
    if(typed&&mode===2){
      const actual=page.locator('#surface button[aria-label="Adjust settings"]')
      assert.equal(await actual.count(),1)
      await actual.focus()
      await page.keyboard.press('Enter')
      await loc(page,'Done after panel').waitFor({state:'attached'})
      await click(page,'Done after panel')
    }else await click(page,'Done')
    await page.waitForFunction(()=>document.activeElement?.ariaLabel==='Configure')
    const reclosed=await snapshot(page,cdp)
    assert(!reclosed.ax.some(n=>n.role==='dialog'))
    assert.deepEqual(errors,[])
    const genuineOK=genuine(closed,'Configure',false)&&genuine(closed,'Review',false)&&
      genuine(returned,'Configure',false)&&genuine(returned,'Review',false)&&
      genuine(reclosed,'Configure',false)&&genuine(reclosed,'Review',false)&&
      (mode===1||(genuine(opened,'Configure',true)&&related(opened,'Configure','Adjust settings')&&genuine(opened,'Review',false)&&
        genuine(replaced,'Configure',false)&&genuine(replaced,'Review',true)&&related(replaced,'Review','Review settings')&&
        genuine(reopened,'Configure',true)&&related(reopened,'Configure','Adjust settings')))
    if(typed)for(const [state,name] of [[opened,'Adjust settings'],[replaced,'Review settings'],[reopened,'Adjust settings']]){
      const dialog=state.ax.find(n=>n.role==='dialog'&&n.name===name)
      assert(dialog)
      const children=state.ax.filter(n=>n.parentId===dialog.nodeId)
      assert(children.some(n=>n.name==='Done'||n.name==='Done after panel')&&children.some(n=>n.name==='Replace'))
      assert(!children.some(n=>n.role==='dialog'))
      if(mode===2)assert.equal(children.filter(n=>n.role==='button'&&n.name===name).length,1)
      else assert(!children.some(n=>n.name===name))
    }
    const nameOK=ax(opened,'dialog','Adjust settings')&&opened.ax.filter(n=>n.role==='dialog').length===1&&
      ax(replaced,'dialog','Review settings')&&replaced.ax.filter(n=>n.role==='dialog').length===1&&
      ax(reopened,'dialog','Adjust settings')&&reopened.ax.filter(n=>n.role==='dialog').length===1
    console.log(JSON.stringify({backend,registered,mode,nameOK,genuineOK,closed,opened,replaced,returned,reopened,reclosed}))
    console.log('PASS actual controls, replacement and dismissal',backend,registered?'font':'ordinary',mode)
    return {nameOK,genuineOK}
  }finally{await page.close()}
}
async function main(){
  const browser=await chromium.launch({executablePath:process.env.CHROME,headless:true,
    args:['--disable-background-networking','--no-first-run','--enable-gpu','--use-angle=metal']})
  const results=[]
  try{
    console.log(browser.version())
    if(diagnose)await run(browser,'Canvas 2D',3)
    else for(const backend of ['Canvas 2D','WebGPU']){
      for(const mode of [0,1,2])results.push(await run(browser,backend,mode))
      if(typed)await run(browser,backend,3)
    }
  }finally{await browser.close()}
  console.log('Declared name requirements',results.filter(x=>x.nameOK).length,'/',results.length)
  console.log('Typed trigger requirements',results.filter(x=>x.genuineOK).length,'/',results.length)
  if(requirements){
    if(process.argv.includes('--require-name'))assert(results.every(x=>x.nameOK),'declared dialog name was not exposed')
    if(process.argv.includes('--require-trigger'))assert(results.every(x=>x.genuineOK),'closed/open typed popup relationship missing')
  }
}
main().catch(e=>{console.error(e);process.exitCode=1})
