const assert=require('node:assert/strict')
const path=require('node:path')
const {chromium}=require(process.env.PLAYWRIGHT_MODULE||'playwright-core')
const site=path.resolve(process.argv[2]),strict=process.argv.includes('--strict')
const registered=process.argv.includes("--font"),legacyWasm=process.argv.includes("--legacy-wasm")
const hostOverride=process.argv.includes("--host-override")?path.resolve(process.argv[process.argv.indexOf("--host-override")+1]):null
const oldHost=process.argv.includes('--old-host')?path.resolve(process.argv[process.argv.indexOf('--old-host')+1]):null
const loc=(page,n)=>page.locator('#surface button[aria-label="'+n+'"]')
async function run(browser,backend){
  const page=await browser.newPage({viewport:{width:520,height:500},deviceScaleFactor:1,reducedMotion:'reduce'})
  page.setDefaultTimeout(3500)
  const errors=[]
  page.on('pageerror',e=>errors.push(e.message))
  await page.route('**/*',route=>{
    const {origin,pathname}=new URL(route.request().url())
    if(origin!=='http://127.0.0.1')return route.abort()
    if(pathname==='/')return route.fulfill({path:path.join(site,'index.html')})
    if(pathname==='/host.js'&&(oldHost||hostOverride))return route.fulfill({path:oldHost||hostOverride})
    if(!/^\/[\w-]+\.(js|wasm|wgsl|ttf)$/.test(pathname))return route.abort()
    return route.fulfill({path:path.join(site,pathname)})
  })
  await page.addInitScript(backend=>{
    if(backend==='Canvas 2D'&&navigator.gpu)navigator.gpu.requestAdapter=async()=>null
    window.liveWrites=[]
    window.failPaint=false
    const p=CanvasRenderingContext2D.prototype,fill=p.fillText
    p.fillText=function(...args){
      if(window.failPaint)throw Error('live-status paint refusal')
      return fill.apply(this,args)
    }
    new MutationObserver(records=>{
      for(const m of records){
        if(m.target.id==='blood-ui-live-polite'||m.target.parentElement?.id==='blood-ui-live-polite'){
          for(const n of m.addedNodes)if(n.textContent)liveWrites.push(n.textContent)
          if(m.type==='characterData'&&m.target.textContent)liveWrites.push(m.target.textContent)
        }
        for(const n of m.addedNodes)if(n.id==='blood-ui-live-polite'&&n.textContent)liveWrites.push(n.textContent)
      }
    }).observe(document,{subtree:true,childList:true,characterData:true})
  },backend)
  try{
    await page.goto('http://127.0.0.1/'+(registered?'?font=1':''))
    if(oldHost){
      await page.evaluate(async()=>{try{await ready}catch{}})
      await page.waitForFunction(()=>document.querySelector('#error').textContent.includes('Invalid passive group relation'))
      assert.equal(await loc(page,'Process').count(),0)
      assert.equal(await page.evaluate(()=>states.length),0)
      assert.deepEqual(await page.evaluate(()=>liveWrites),[])
      assert.match(await page.locator('#error').textContent(),/Invalid passive group relation/)
      console.log('PASS legacy host refuses live record',backend)
      return true
    }
    await page.evaluate(async()=>{await ready})
    await page.waitForFunction(b=>document.querySelector('#status').textContent==='Blood / Wasm / '+b,backend)
    assert.equal(await page.locator('#blood-ui-live-polite').getAttribute('aria-live'),'polite')
    if(registered)assert(await page.evaluate(()=>[...document.fonts].some(f=>f.status==='loaded'&&f.family.includes('BloodFace'))))
    if(!registered&&!legacyWasm){
      const wire=await page.evaluate(async()=>{
        const {openWindow}=await import('./window.js'),{EV}=await import('./abi.js')
        const {semantics}=await import('./host.js')
        const bytes=await(await fetch('./surface.wasm')).arrayBuffer()
        const ui=await openWindow(bytes,520,460,true,0)
        const sync=semantics(document.createElement('div'),document.createElement('div'),()=>{},()=>{})
        try{
          const f=ui.step(1000,EV.tick), rows=f.groupOwners, marked=rows.filter(r=>r.choice===10)
          if(marked.length!==3||rows.length!==3)throw Error('expected three live owners and no structural group')
          const p=sync.prepare(f)
          if(p.liveValues.size!==3||p.triggers.size!==1)throw Error('mixed selector/live owner plan missing')
          const [a,worker,b]=marked,trigger=f.controls.find(c=>c.name==='Choose')
          const make=r=>({...r})
          const invalid=[
            [...rows,make(a)], [make({...a,id:0n}),worker,b],
            [make({...a,role:2}),worker,b], [make({...a,value:'forged unrelated'}),worker,b],
            [a,worker,make({...b,rect:[0,0,0,0]})], [a,worker,make({...b,list:2})],
            [a,worker,make({...b,choice:11})], [make({...a,parent:a.id}),worker,b],
            [...rows,make({...trigger,choice:10,list:0,ownedNav:0,posInSet:0,setSize:0})]
          ]
          let refused=0
          for(const groupOwners of invalid){try{sync.prepare({...f,groupOwners})}catch{refused++}}
          if(refused!==invalid.length)throw Error('malformed owners accepted '+refused)
          return {refused,total:invalid.length,legacyTriggers:p.triggers.size,live:p.liveValues.size}
        }finally{sync.destroy();ui.close()}
      })
      console.log('PASS actual wire strict owner controls',backend,JSON.stringify(wire))
    }
    const snapshot=()=>page.evaluate(()=>({messages:[...liveWrites],focus:document.activeElement?.ariaLabel??null,state:states.at(-1),
      description:document.querySelector('button[aria-label="Process"]').getAttribute('aria-description'),
      ordinary:document.querySelector('button[aria-label="Change detail"]').getAttribute('aria-description')}))
    // Accepted frame observation plus host's existing same-tick timer.
    const settle=()=>page.evaluate(()=>new Promise(r=>setTimeout(r,150)))
    await settle()
    const results=[{action:'initial',...(await snapshot())}]
    let tick=0
    const click=async name=>{
      const b=await loc(page,name).boundingBox()
      assert(b&&b.width>0&&b.height>0)
      await page.mouse.click(b.x+b.width/2,b.y+b.height/2)
      await page.waitForFunction(n=>Math.floor(states.at(-1)/100)===n,++tick)
      await settle()
      const s=await snapshot()
      assert.equal(s.focus,name,'announcement must not replace action focus')
      results.push({action:name,...s})
    }
    assert.equal(results[0].description,'Ready')
    if(!legacyWasm)assert(await loc(page,'Worker').isDisabled())
    await click('Process')
    assert.equal(results.at(-1).description,'Working')
    if(!legacyWasm)assert.equal(await loc(page,'Worker').getAttribute('aria-description'),'Busy')
    await click('Process') // same accepted description
    await click('Unrelated frame')
    await click('Change detail') // never marked
    assert.equal(results.at(-1).ordinary,'New detail')
    await click('Remove entry') // independent marked label value
    assert.equal(results.at(-1).state%10,1)
    await click('Hide notice') // disappearance is not a new message
    await click('Show notice') // newly admitted existing state is not a new message
    await click('Clear')
    assert.equal(results.at(-1).description,null)
    await click('Update both') // two distinct changes in one frame coalesce
    await click('Unrelated frame')
    const normal=results.slice()
    await click('Clear')
    const before=await snapshot()
    const b=await loc(page,'Process').boundingBox()
    await page.mouse.move(b.x+b.width/2,b.y+b.height/2)
    await page.mouse.down()
    await page.evaluate(()=>{window.failPaint=true})
    await page.mouse.up()
    await page.waitForFunction(()=>document.querySelector('#error').textContent.includes('live-status paint refusal'))
    await settle()
    const rejected=await snapshot()
    assert.equal(rejected.state,before.state)
    assert.equal(rejected.description,before.description)
    assert.deepEqual(rejected.messages,before.messages,'rejected frame announced')
    await page.evaluate(h=>{window.failPaint=false;document.querySelector('#surface').style.height=h},legacyWasm?'401px':'461px')
    await page.waitForFunction(n=>Math.floor(states.at(-1)/100)===n,++tick)
    await settle()
    const recovered=await snapshot()
    assert.equal(recovered.description,'Working')
    assert.equal(recovered.focus,'Process')
    if(!legacyWasm){
    const choose=loc(page,'Choose')
    assert.equal(await choose.getAttribute('role'),'combobox')
    assert.equal(await choose.getAttribute('aria-expanded'),'false')
    const point=await choose.boundingBox()
    assert(point&&point.width>0&&point.height>0)
    await page.mouse.click(point.x+point.width/2,point.y+point.height/2)
    await page.waitForFunction(()=>document.activeElement?.ariaLabel==='Choice')
    const popup=await choose.getAttribute('aria-controls')
    assert(popup)
    assert.equal(await page.locator('[id="'+popup+'"]').getAttribute('role'),'listbox')
    const choice=loc(page,'Choice')
    assert.equal(await choice.getAttribute('role'),'option')
    const option=await choice.boundingBox()
    await page.mouse.click(option.x+option.width/2,option.y+option.height/2)
    await page.waitForFunction(()=>document.activeElement?.ariaLabel==='Choose')
    assert.equal(await choose.getAttribute('aria-expanded'),'false')
    await settle()
    assert.deepEqual((await snapshot()).messages,recovered.messages,'legacy relation changes must be silent')
    }
    await page.evaluate(async()=>{(await ready)();ready=boot();await ready})
    await page.waitForFunction(()=>states.at(-1)===0)
    await settle()
    const restarted=await snapshot()
    assert.equal(restarted.description,'Ready')
    assert.deepEqual(restarted.messages,recovered.messages,'initial restart announced')
    assert.deepEqual(errors,[])
    console.log(JSON.stringify({backend,normal,before,rejected,recovered,restarted}))
    assert.deepEqual(results[0].messages,[])
    // Keep the strict test independent of the value/focus controls.
    const expected=[[],['Working\nBusy'],['Working\nBusy'],['Working\nBusy'],['Working\nBusy'],
      ['Working\nBusy','Entry removed'],['Working\nBusy','Entry removed'],['Working\nBusy','Entry removed'],['Working\nBusy','Entry removed'],
      ['Working\nBusy','Entry removed','Working\nBusy\nEntry removed'],['Working\nBusy','Entry removed','Working\nBusy\nEntry removed']]
    const afterRecovery=[...expected.at(-1),'Working\nBusy']
    const matches=normal.every((s,i)=>JSON.stringify(s.messages)===JSON.stringify(expected[i])) &&
      JSON.stringify(before.messages)===JSON.stringify(expected.at(-1)) &&
      JSON.stringify(recovered.messages)===JSON.stringify(afterRecovery)
    console.log('PASS accepted state, unchanged control focus and ordinary description',backend)
    return matches
  }finally{await page.close()}
}
async function main(){
  const browser=await chromium.launch({executablePath:process.env.CHROME,headless:true,args:['--disable-background-networking','--no-first-run','--enable-gpu','--use-angle=metal']})
  const results=[]
  try{for(const backend of ['Canvas 2D','WebGPU'])results.push(await run(browser,backend))}finally{await browser.close()}
  console.log('Strict live mutation sequence',results.filter(Boolean).length,'/',results.length)
  if(legacyWasm)assert(results.every(x=>!x),'old Wasm unexpectedly acquired live messages without marks on wire')
  if(strict)assert(results.every(Boolean),'marked polite value changes missing or duplicate')
}
main().catch(e=>{console.error(e);process.exitCode=1})
