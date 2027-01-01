const assert=require('node:assert/strict')
const path=require('node:path')
const {chromium}=require(process.env.PLAYWRIGHT_MODULE||'playwright-core')
const site=path.resolve(process.argv[2])
const requirePolicy=process.argv.includes('--require-policy')
const registered=process.argv.includes('--font')
async function main() {
  const browser=await chromium.launch({executablePath:process.env.CHROME,headless:true,
    args:['--disable-background-networking','--no-first-run','--enable-gpu','--use-angle=metal']})
  console.log(browser.version())
  const failures=[]
  try {
    for(const backend of ['Canvas 2D','WebGPU']) for(const mode of [0,1,2,3,4,5,6,8]) {
      const page=await browser.newPage({viewport:{width:600,height:540},deviceScaleFactor:1,reducedMotion:'reduce'})
      try {
        page.setDefaultTimeout(4000)
        const errors=[],fonts=[]
        page.on('pageerror',e=>errors.push(e.message))
        await page.route('**/*',route=>{
          const {origin,pathname}=new URL(route.request().url())
          if(origin!=='http://127.0.0.1')return route.abort()
          if(pathname==='/')return route.fulfill({path:path.join(site,'index.html')})
          if(pathname.endsWith('.ttf'))fonts.push(pathname)
          if(!/^\/[\w-]+\.(js|wasm|wgsl|ttf)$/.test(pathname))return route.abort()
          return route.fulfill({path:path.join(site,pathname)})
        })
        if(backend==='Canvas 2D')await page.addInitScript(()=>{if(navigator.gpu)navigator.gpu.requestAdapter=async()=>null})
        await page.goto('http://127.0.0.1/?mode='+mode+(registered?'&font=1':''),{waitUntil:'domcontentloaded'})
        await page.evaluate(async()=>{await ready})
        await page.waitForFunction(b=>document.querySelector('#status').textContent==='Blood / Wasm / '+b,backend)
        assert.deepEqual(fonts,registered?['/Figtree.ttf']:[])
        const loaded=await page.evaluate(()=>[...document.fonts].some(f=>f.status==='loaded'&&f.family.includes('BloodFace')))
        assert.equal(loaded,registered)
        const cdp=await page.context().newCDPSession(page)
        const snapshot=async()=>{
          const dom=await page.evaluate(()=>{
            const controls=[...document.querySelectorAll('#surface [aria-label]')].map(e=>({
              name:e.getAttribute('aria-label'),tag:e.tagName,role:e.getAttribute('role'),
              expanded:e.getAttribute('aria-expanded'),popup:e.getAttribute('aria-haspopup'),
              controls:e.getAttribute('aria-controls'),modal:e.getAttribute('aria-modal'),
              inert:e.inert,hidden:e.getAttribute('aria-hidden'),parentInert:!!e.closest('[inert]'),
              rect:e.getBoundingClientRect().toJSON()
            }))
            return {controls,baseInert:document.querySelector('#access').inert,
              baseHidden:document.querySelector('#access').getAttribute('aria-hidden'),
              active:document.activeElement?.ariaLabel??document.activeElement?.id}
          })
          const {nodes}=await cdp.send('Accessibility.getFullAXTree')
          const ax=nodes.filter(n=>['Configure','Other','Adjust settings','Dialog','Done','Done after panel','Nested','Inner input','Return','Nested settings'].includes(n.name?.value) || n.role?.value==='dialog')
            .map(n=>({role:n.role?.value,name:n.name?.value,ignored:n.ignored,
              properties:Object.fromEntries((n.properties||[]).filter(p=>['expanded','hasPopup','modal','focusable','focused','controls'].includes(p.name)).map(p=>[p.name,p.value?.value??p.value?.relatedNodes?.map(x=>x.idref)]))}))
          return {dom,ax}
        }
        const click=async(name)=>{
          const box=await page.locator('#surface [aria-label="'+name+'"]').boundingBox()
          assert.ok(box&&box.width>0&&box.height>0)
          await page.mouse.click(box.x+box.width/2,box.y+box.height/2)
        }
        const before=await snapshot()
        console.log(JSON.stringify({backend,mode,phase:"before",...before}))
        assert.equal(before.dom.baseInert,false)
        assert(before.ax.some(n=>n.role==='button'&&n.name==='Configure'&&!n.ignored))
        await click('Configure')
        await page.locator('#surface [aria-label="Done"]').waitFor({state:'attached'})
        await page.waitForFunction(()=>document.activeElement?.ariaLabel==='Done')
        const open=await snapshot()
        console.log(JSON.stringify({backend,mode,phase:"open",...open}))
        assert(open.ax.some(n=>n.role==='button'&&n.name==='Done'&&!n.ignored))
        if(requirePolicy){
          const modal=mode===1||mode===2||mode===5
          assert.equal(open.dom.baseInert,modal,'explicit dialog policy')
          assert.equal(open.dom.baseHidden,modal?'true':null)
          assert.equal(open.ax.some(n=>n.role==='button'&&n.name==='Configure'&&!n.ignored),!modal)
          assert.equal(open.ax.some(n=>n.role==='button'&&n.name==='Other'&&!n.ignored),!modal)
          if(modal&&mode<4){
            await page.keyboard.press('Tab')
            await page.waitForFunction(()=>document.activeElement?.ariaLabel==='Done')
          } else if(mode===0) {
            await page.keyboard.press('Shift+Tab')
            await page.waitForFunction(()=>document.activeElement?.ariaLabel==='Other')
            await page.keyboard.press('Tab')
            await page.waitForFunction(()=>document.activeElement?.ariaLabel==='Done')
          }
          console.log("PASS accepted modality and real keyboard",backend,mode)
        }

        if(mode>=4){
          await click('Nested')
          await page.waitForFunction(()=>document.activeElement?.ariaLabel==='Inner input')
          await page.keyboard.insertText('q')
          await page.waitForFunction(()=>document.activeElement?.value==='q')
          const inner=await snapshot()
          console.log(JSON.stringify({backend,mode,phase:"nested",...inner}))
          if(requirePolicy){
            assert.equal(inner.dom.baseInert,mode!==6)
            assert(inner.ax.some(n=>n.name==='Inner input'&&n.role==='textbox'&&n.properties.focused))
          }
          await click('Return')
          await page.waitForFunction(()=>document.activeElement?.ariaLabel==='Nested')
          const returned=await snapshot()
          console.log(JSON.stringify({backend,mode,phase:"returned",...returned}))
          if(requirePolicy)assert.equal(returned.dom.baseInert,mode===5)
          await click('Done')
          await page.waitForFunction(()=>document.activeElement?.ariaLabel==='Configure')
          assert.equal((await snapshot()).dom.baseInert,false)
          assert.deepEqual(errors,[])
          console.log("PASS nested input and independent modality",backend,mode)
          continue
        }
        const done=open.dom.controls.find(n=>n.name==='Done')
        const trigger=before.dom.controls.find(n=>n.name==='Configure')
        assert(done.rect.x>trigger.rect.right)
        // Click an empty portion of the declared 160×120 panel, well below
        // Done. The panel may be independently actionable in mode 3.
        await page.mouse.click(done.rect.x+16,done.rect.bottom+25)
        const closing=mode===3?'Done after panel':'Done'
        await page.locator('#surface [aria-label="'+closing+'"]').waitFor({state:'attached'})
        const afterPanel=await snapshot()
        console.log(JSON.stringify({backend,mode,phase:"afterPanel",...afterPanel}))
        await click(closing)
        await page.waitForFunction(()=>document.activeElement?.ariaLabel==='Configure')
        assert.equal(await page.locator('#surface [aria-label="Done"]').count(),0)
        const closed=await snapshot()
        console.log(JSON.stringify({backend,mode,phase:"closed",...closed}))
        assert.deepEqual(errors,[])
        assert.equal(closed.dom.baseInert,false)
        assert(closed.ax.some(n=>n.role==='button'&&n.name==='Configure'&&!n.ignored))
        console.log("PASS journey",backend,mode)
      } catch(e) { failures.push({backend,mode,error:e.message});console.error(e) } finally {await page.close()}
    }
    assert.deepEqual(failures,[])
    if(requirePolicy&&!registered){
      const page=await browser.newPage({viewport:{width:600,height:540},deviceScaleFactor:1,reducedMotion:'reduce'})
      try {
        page.setDefaultTimeout(4000)
        await page.addInitScript(()=>{
          if(navigator.gpu)navigator.gpu.requestAdapter=async()=>null
          const proto=CanvasRenderingContext2D.prototype,paint=proto.fillText
          window.failNextPaint=false
          proto.fillText=function(...args){
            if(window.failNextPaint){window.failNextPaint=false;throw Error('modal paint refusal')}
            return paint.call(this,...args)
          }
        })
        await page.route('**/*',route=>{
          const {origin,pathname}=new URL(route.request().url())
          if(origin!=='http://127.0.0.1')return route.abort()
          if(pathname==='/')return route.fulfill({path:path.join(site,'index.html')})
          if(!/^\/[\w-]+\.(js|wasm|wgsl)$/.test(pathname))return route.abort()
          return route.fulfill({path:path.join(site,pathname)})
        })
        await page.goto('http://127.0.0.1/?mode=1',{waitUntil:'domcontentloaded'})
        await page.evaluate(async()=>{await ready})
        await page.waitForFunction(()=>document.querySelector('#status').textContent==='Blood / Wasm / Canvas 2D')
        const r=await page.locator('#surface [aria-label="Configure"]').boundingBox()
        await page.mouse.move(r.x+r.width/2,r.y+r.height/2)
        await page.mouse.down()
        await page.evaluate(()=>{window.failNextPaint=true})
        await page.mouse.up()
        await page.waitForFunction(()=>!window.failNextPaint)
        const observed=await page.evaluate(()=>({error:document.querySelector('#error')?.textContent,
          inert:document.querySelector('#access').inert,dialog:!!document.querySelector('#surface [role="dialog"]'),
          done:!!document.querySelector('#surface [aria-label="Done"]')}))
        console.log("REJECTED",JSON.stringify(observed))
        assert.match(observed.error||'',/modal paint refusal/)
        assert.equal(observed.inert,false)
        assert.equal(observed.dialog,false)
        assert.equal(observed.done,false)
        console.log("PASS rejected modal presentation")
      } finally {await page.close()}
    }

  } finally {await browser.close()}
}
main().catch(e=>{console.error(e);process.exitCode=1})
