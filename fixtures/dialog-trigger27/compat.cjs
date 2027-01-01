const assert=require('node:assert/strict'),path=require('node:path')
const {chromium}=require(process.env.PLAYWRIGHT_MODULE||'playwright-core')
const proof=path.resolve(process.argv[2])
async function run(browser,registered){
  const site=path.join(proof,registered?'font-site':'site')
  const previous=path.join(proof,'previous-host',registered?'font.js':'web.js')
  for(const oldHost of [false,true]){
    const page=await browser.newPage({viewport:{width:600,height:540},reducedMotion:'reduce'})
    await page.addInitScript(()=>{if(navigator.gpu)navigator.gpu.requestAdapter=async()=>null})
    await page.route('**/*',route=>{
      const {origin,pathname}=new URL(route.request().url())
      if(origin!=='http://127.0.0.1')return route.abort()
      if(pathname==='/')return route.fulfill({path:path.join(site,'index.html')})
      if(oldHost&&pathname==='/host.js')return route.fulfill({path:previous})
      if(!/^\/[\w-]+\.(js|wasm|wgsl|ttf)$/.test(pathname))return route.abort()
      return route.fulfill({path:path.join(site,pathname)})
    })
    try{
      await page.goto('http://127.0.0.1/?mode=0'+(registered?'&font=1':''))
      if(oldHost){
        await page.locator('#error').filter({hasText:'Invalid passive group relation'}).waitFor({state:'visible',timeout:5000})
        assert.equal(await page.locator('#surface [aria-label]').count(),0)
        await page.mouse.click(50,50);await page.keyboard.press('Enter')
        assert.equal(await page.locator('#surface [aria-label]').count(),0)
        assert(!/^[1-9]/.test(await page.locator('#counter').textContent()))
        console.log('PASS old host refuses typed closed records before first accepted frame',registered)
        continue
      }
      await page.evaluate(async()=>{await ready})
      const result=await page.evaluate(async(registered)=>{
        const check=(v,m)=>{if(!v)throw Error(m)}
        const {openWindow,loadTextFonts}=await import('./window.js')
        const {EV,A11Y_ACT}=await import('./abi.js')
        const {semantics}=await import('./host.js')
        const bytes=await(await fetch('./surface.wasm')).arrayBuffer()
        const fonts=registered?await loadTextFonts([{face:16,url:'Figtree.ttf',weight:500,range:[300,900]}]):null
        const ui=registered?await openWindow(bytes,600,300,true,fonts,16):await openWindow(bytes,600,300,true,0)
        const access=document.createElement('div'),overlay=document.createElement('div')
        const sync=semantics(access,overlay,()=>{throw Error('unexpected dispatch')},()=>{throw Error('unexpected edit')})
        let now=1000,refusals=0
        const act=(frame,name)=>{
          const id=frame.controls.find(c=>c.name===name).id
          return ui.step(++now,EV.a11yAction,A11Y_ACT.press,Number(id&0xffffffffn),Number(id>>32n))
        }
        const refuse=frame=>{
          let rejected=false
          try{sync.prepare(frame)}catch(e){if(!/Invalid (dialog owner|passive group) relation/.test(String(e)))throw e;rejected=true}
          check(rejected,'malformed relation was accepted');refusals++
        }
        try{
          const closed=ui.step(now,EV.tick)
          const c=sync.prepare(closed)
          check(!c.dialog&&c.dialogTriggers.size===2,'closed record count')
          const closedTrigger=closed.groupOwners.find(m=>m.choice===7)
          refuse({...closed,groupOwners:[...closed.groupOwners,closedTrigger]})
          refuse({...closed,groupOwners:closed.groupOwners.map(m=>m===closedTrigger?{...m,posInSet:1}:m)})
          refuse({...closed,groupOwners:closed.groupOwners.map(m=>m===closedTrigger?{...m,flags:m.flags|2}:m)})
          const open=act(closed,'Configure'),plan=sync.prepare(open)
          check(plan.dialog.record.name==='Adjust settings'&&plan.dialog.children.length===2,'open exact owner')
          const owner=open.groupOwners.find(m=>m.choice===6)
          const trigger=open.groupOwners.find(m=>m.choice===7&&m.name==='Configure')
          check(trigger&&owner&&trigger.id===owner.parent,'open exact anchor')
          refuse({...open,groupOwners:[...open.groupOwners,owner]})
          refuse({...open,groupOwners:open.groupOwners.filter(m=>m!==owner)})
          refuse({...open,groupOwners:open.groupOwners.map(m=>m===trigger?{...m,posInSet:(m.posInSet+1)>>>0}:m)})
          refuse({...open,groupOwners:open.groupOwners.map(m=>m===owner?{...m,parent:0n}:m)})
          refuse({...open,groupOwners:open.groupOwners.map(m=>m===owner?{...m,list:1}:m)})
          refuse({...open,groupOwners:open.groupOwners.map(m=>m===owner?{...m,flags:m.flags&127}:m)})
          // A corrupted owner with only unsupported composite children is
          // invalid. The real writer must instead omit such an owner.
          refuse({...open,controls:open.controls.map(c=>c.parent===owner.id?{...c,listAutocomplete:true}:c)})
          const replaced=act(open,'Replace'),replacement=sync.prepare(replaced)
          check(replacement.dialog.record.name==='Review settings'&&replacement.dialog.record.id!==owner.id,'accepted replacement')
          refuse({...replaced,groupOwners:[...replaced.groupOwners,owner]})
          refuse({...replaced,groupOwners:replaced.groupOwners.map(m=>m.choice===6?owner:m)})
          const done=act(replaced,'Done'),final=sync.prepare(done)
          check(!final.dialog&&final.dialogTriggers.size===2,'dismissal')
          refuse({...done,groupOwners:[...done.groupOwners,owner]})
          const mixed=registered?await openWindow(bytes,600,300,true,fonts,19):await openWindow(bytes,600,300,true,3)
          try{
            let n=2000
            const press=(frame,name)=>{
              const id=frame.controls.find(c=>c.name===name).id
              return mixed.step(++n,EV.a11yAction,A11Y_ACT.press,Number(id&0xffffffffn),Number(id>>32n))
            }
            const start=mixed.step(n,EV.tick),combo=press(start,'Details'),plan=sync.prepare(combo)
            const select=combo.semanticOwners.find(m=>m.choice===1&&m.name==='Configure')
            check(select&&plan.triggers.has(select.id)&&plan.dialogTriggers.size===1&&
              combo.groupOwners.every(m=>m.choice===7),'lost existing v1 relation alongside dialog record')
            // The legacy records may not be duplicated into an extended
            // plane with no actual group projection.
            refuse({...combo,groupOwners:[...combo.groupOwners,select]})
            const closedCombo=press(combo,'One'),closedPlan=sync.prepare(closedCombo)
            const c=closedCombo.controls.find(c=>c.id===select.id)
            check(c&&closedPlan.triggers.has(c.id)&&!(c.flags&2),'select-only close failed')
            // One raw action cannot simultaneously declare two popup types.
            refuse({...closedCombo,groupOwners:[...closedCombo.groupOwners,
              {...c,choice:7,ownedNav:0,list:0,posInSet:0,setSize:0}]})
          }finally{mixed.close()}
          check(!access.children.length&&!overlay.children.length,'preparation created controls')
          return {refusals,oldId:owner.id.toString(),newId:replacement.dialog.record.id.toString()}
        }finally{sync.destroy();ui.close()}
      },registered)
      assert.equal(result.refusals,15)
      console.log('PASS actual wire plan, stale and malformed refusals',registered,JSON.stringify(result))
    }finally{await page.close()}
  }
}
;(async()=>{
 const browser=await chromium.launch({executablePath:process.env.CHROME,headless:true,args:['--disable-background-networking','--no-first-run','--enable-gpu','--use-angle=metal']})
 try{for(const registered of [false,true])await run(browser,registered)}finally{await browser.close()}
})().catch(e=>{console.error(e);process.exitCode=1})
