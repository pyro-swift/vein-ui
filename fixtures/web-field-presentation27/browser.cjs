const assert=require('node:assert/strict'),path=require('node:path'),fs=require('node:fs')
const {chromium}=require(process.env.PLAYWRIGHT_MODULE||'playwright-core')
const root=path.resolve(process.argv[2])
async function replay(browser,backend,lane,dpr){
  const corrected=lane==='candidate'
  const page=await browser.newPage({viewport:{width:360,height:360},deviceScaleFactor:dpr,reducedMotion:'reduce'})
  page.setDefaultTimeout(6500)
  const errors=[];page.on('pageerror',e=>errors.push(e.message));page.on('console',m=>{if(m.type()==='error')console.log('console error',m.text())})
  try{
    await page.route('**/*',route=>{
      const {origin,pathname}=new URL(route.request().url())
      if(origin!=='http://127.0.0.1')return route.abort()
      const f=pathname==='/'?'index.html':pathname.slice(1)
      if(f==='mismatch.wasm')return route.fulfill({path:path.join(root,corrected?'parent':'candidate','surface.wasm')})
      if(!/^[\w-]+\.(html|js|wasm|wgsl|ttf)$/.test(f))return route.abort()
      return route.fulfill({path:path.join(root,lane,f)})
    })
    await page.addInitScript(backend=>{
      if(backend==='Canvas 2D')Object.defineProperty(navigator,'gpu',{value:undefined})
      window.trace=[]
      const p=CanvasRenderingContext2D.prototype, fill=p.fillText
      p.fillText=function(text,x,y,...rest){
        if(this.fillStyle==='#ff00ff')trace.push({text,font:this.font,x,y,width:this.measureText(text).width})
        return fill.call(this,text,x,y,...rest)
      }
    },backend)
    if(corrected)await page.addInitScript(()=>{
      // Test-only generation fault: emulate a new accepted owner with a
      // reused ID. All regular fixture journeys leave the wire untouched.
      window.ownerBump=0n;window.bumpId=0n
      const original=WebAssembly.instantiate
      WebAssembly.instantiate=async(...args)=>{
        const instance=await original(...args),e=instance.exports
        if(!e.read_surface_field_presentations)return instance
        return {exports:{...e,read_surface_field_presentations(...args){
          const n=e.read_surface_field_presentations(...args)
          if(ownerBump&&n<=args[2])for(let i=0;i<n;i++){
            const d=new DataView(e.memory.buffer,Number(args[1])+48*i,48)
            if(d.getBigUint64(0,true)===bumpId)d.setBigUint64(8,d.getBigUint64(8,true)+ownerBump,true)
          }
          return n
        }}}
      }
    })
    await page.goto('http://127.0.0.1/');await page.evaluate(()=>window.ready)
    await page.locator('#status').filter({hasText:backend}).waitFor()
    assert.deepEqual(await page.evaluate(()=>[devicePixelRatio,document.querySelector('#back').width,document.querySelector('#back').clientWidth]),[dpr,360*dpr,360])
    const next=page.getByRole('button',{name:'Next',exact:true})
    const fields=page.locator('#surface input');assert.equal(await fields.count(),2)
    const initial=await fields.evaluateAll(es=>{window.original=es;return es.map(e=>({id:e.dataset.id,name:e.ariaLabel,value:e.value,rect:e.getBoundingClientRect().toJSON()}))})
    console.log(backend,'original',JSON.stringify(initial))
    const near=await page.evaluate(()=>{
      const loaded=[...document.fonts].filter(f=>f.status==='loaded'&&f.family.includes('BloodFace')).map(f=>f.family)
      const c=document.createElement('canvas').getContext('2d')
      const widths=s=>loaded.map(face=>{c.font='400 13px "'+face+'"';return c.measureText(s).width})
      const sample='Sample 123', w=widths(sample), patterns=loaded.map(face=>{
        c.clearRect(0,0,300,150);c.font='400 13px "'+face+'"';c.fillText(sample,4,20)
        return [...c.getImageData(0,0,120,28).data].filter((_,i)=>i%4===3)
      })
      if(Math.abs(w[0]-w[1])>=2||JSON.stringify(patterns[0])===JSON.stringify(patterns[1]))throw Error('wrong-face negative did not discriminate')
      return {loaded,candidates:['Sample 123','First Second','Overview','Text input','WWWW','iiiiiiii','abc','0 O 1 l I'].map(s=>({s,w:widths(s)}))}
    })
    console.log(backend,'font negative witnesses',JSON.stringify(near))
    if(backend==='Canvas 2D'&&dpr===1){
      const result=await page.evaluate(async corrected=>{
        const {openWindow,loadTextFonts}=await import('./window.js')
        const fonts=await loadTextFonts([{face:16,url:'Figtree.ttf',weight:400,range:[300,900]}])
        try{
          const old=await (await fetch('./mismatch.wasm')).arrayBuffer()
          const wrong=await openWindow(old,360,320,true,fonts)
          let rejection=''
          try {wrong.step(0)} catch(e){rejection=e.message} finally {wrong.close()}
          if(!rejection.includes('Unsupported ui_web ABI version'))throw Error('wrong pair accepted '+rejection)
          const bytes=await (await fetch('./surface.wasm')).arrayBuffer()
          let generations=[]
          for(let n=0;n<2;n++){
            const ui=await openWindow(bytes,360,320,true,fonts)
            try{
              const a=ui.step(0),b=ui.step(1)
              if(a.abi!==(corrected?3:2)||b.abi!==a.abi)throw Error('paired admission')
              if(corrected){
                const p=a.controls.filter(c=>c.presentation)
                if(p.length!==2||!p.every(c=>b.controls.find(d=>d.id===c.id)?.presentation?.generation===c.presentation.generation))throw Error('generation instability')
                generations.push(p.map(c=>String(c.presentation.generation)))
              }
            }finally{ui.close()}
          }
          // Drive retirement and reappearance through the real public binder.
          // Inject stale records in a test-only wrapper of the Wasm export;
          // production parsing and the next accepted frame remain unchanged.
          const {EV,A11Y_ACT,EDIT_OP,HEADER}=await import('./abi.js')
          let stale=[]
          if(corrected){
            const instantiate=WebAssembly.instantiate
            let mode='',reads=0
            WebAssembly.instantiate=async(...args)=>{
              const instance=await instantiate(...args),e=instance.exports
              return {exports:{...e,step_surface(...args){
                const result=e.step_surface(...args)
                if(mode==='header'){
                  const view=new DataView(e.memory.buffer,Number(args[6]),128)
                  view.setUint32(HEADER.fieldSerial,view.getUint32(HEADER.fieldSerial,true)-1,true)
                }
                return result
              },read_surface_field_presentations(...args){
                reads++
                const result=e.read_surface_field_presentations(...args)
                if(mode==='short'&&result)return result-1
                if(mode==='record'&&result){
                  const view=new DataView(e.memory.buffer,Number(args[1]),48)
                  view.setUint32(16,view.getUint32(16,true)-1,true)
                }
                return result
              }}}
            }
            let ui
            try{
              ui=await openWindow(bytes,360,320,true,fonts)
              let f=ui.step(0)
              for(const modeName of ['header','record','short']){
                mode=modeName;const before=reads
                try{ui.step(1);throw Error('invalid frame accepted')}catch(e){
                  if(!e.message.includes(modeName==='header'?'Stale or missing':modeName==='short'?'Incomplete semantic owner plane':'Invalid field presentation'))throw e
                  stale.push(e.message)
                }
                if(modeName==='header'&&reads!==before)throw Error('stale header pulled records')
                mode='';f=ui.step(2)
                if(f.controls.filter(c=>c.presentation).length!==2)throw Error('valid recovery failed')
              }
              const old=f.controls.find(c=>c.name==='Padded entry')
              for(let phase=1;phase<=8;phase++){
                const next=f.controls.find(c=>c.name==='Next')
                f=ui.step(3+phase,EV.a11yAction,A11Y_ACT.press,Number(next.id&0xffffffffn),Number(next.id>>32n))
                if(phase===7){
                  if(f.controls.some(c=>c.id===old.id))throw Error('retired field presented')
                  if(ui.edit(10,old.id,EDIT_OP.type,0,0,'x',0n))throw Error('retired edit accepted')
                }
              }
              const fresh=f.controls.find(c=>c.id===old.id)
              if(!fresh||fresh.presentation.generation<=old.presentation.generation)throw Error('owner generation reused')
              stale.push('retired '+old.presentation.generation+' -> '+fresh.presentation.generation)
            }finally{ui?.close();WebAssembly.instantiate=instantiate}
          }
          return {rejection,generations,stale}
        }finally{fonts.close()}
      },corrected)
      console.log(lane,'pair and surface recreation',JSON.stringify(result))
    }
    const settle=()=>page.evaluate(()=>new Promise(r=>requestAnimationFrame(()=>requestAnimationFrame(r))))
    let baseline
    for(let phase=0;phase<=8;phase++){
      if(phase){
        await page.evaluate(()=>{trace=[]})
        if(phase===2){
          const input=fields.first()
          await input.focus();await input.press('Home')
          for(let j=0;j<4;j++)await input.press('Shift+ArrowRight')
          assert.deepEqual(await input.evaluate(e=>[e.selectionStart,e.selectionEnd]),[0,4])
          await input.press('Escape')
        }else {await page.mouse.click(44,20)}
      }
      await page.waitForFunction(phase=>window.accepted===phase*1000000+10010,phase)
      await settle()
      const rows=await fields.evaluateAll(es=>es.map((e,i)=>{
        const cs=getComputedStyle(e),r=e.getBoundingClientRect()
        return {id:e.dataset.id,name:e.ariaLabel,value:e.value,same:e===window.original[i],rect:r.toJSON(),
          family:cs.fontFamily,size:cs.fontSize,line:cs.lineHeight,pad:[cs.paddingLeft,cs.paddingRight,cs.paddingTop,cs.paddingBottom],inner:[r.x+parseFloat(cs.paddingLeft),r.y+parseFloat(cs.paddingTop),r.width-parseFloat(cs.paddingLeft)-parseFloat(cs.paddingRight),r.height-parseFloat(cs.paddingTop)-parseFloat(cs.paddingBottom)]}
      }))
      assert.equal(rows.length,phase===7?1:2)
      for(let i=0;i<rows.length;i++){
        assert((i===1&&phase===8?!rows[i].same:rows[i].same)&&rows[i].id===initial[i].id&&rows[i].name===initial[i].name&&rows[i].value==='Sample 123')
        assert.deepEqual(rows[i].rect,initial[i].rect)
        const registered=phase>0&&phase<5||phase===6
        const size=registered&&phase!==1?'22px':'13px'
        const pad=phase===4?['32px','36px','3px','7px']:phase===6?['0px','0px','0px','0px']:['10px','10px','4px','4px']
        if(corrected){
          assert.equal(rows[i].size,size)
          assert.equal(rows[i].family.includes(near.loaded[0]),registered)
          assert(!rows[i].family.includes(near.loaded[1]))
          assert.deepEqual(rows[i].pad,pad)
        }else{
          assert.equal(rows[i].family,'system-ui');assert.equal(rows[i].size,'13px');assert.deepEqual(rows[i].pad,['10px','10px','0px','0px'])
        }
      }
      if(phase===2){
        assert.deepEqual(await fields.first().evaluate(e=>[document.activeElement===e,e.selectionStart,e.selectionEnd]),[true,0,4])
        await next.focus();await settle()
      }
      // Capture only the actual hosted surface. Use CSS-scale screenshots for
      // comparable logical ink bounds at DPR1 and DPR2.
      const screenshot=await page.locator('#surface').screenshot({scale:'css',path:path.join(root,lane+'-'+backend+'-'+dpr+'-'+phase+'.png')})
      const pixels=await page.evaluate(async({data,rows})=>{
        const img=new Image();img.src=data;await img.decode()
        const canvas=document.createElement('canvas');canvas.width=img.width;canvas.height=img.height
        const ctx=canvas.getContext('2d');ctx.drawImage(img,0,0)
        return rows.map(({rect:r})=>{
          const ink=[]; const data=ctx.getImageData(r.x,r.y,r.width,r.height).data
          for(let j=0;j<data.length;j+=4){
            const [a,b,c]=data.subarray(j,j+3)
            if(a>150&&b>150&&c>150&&Math.abs(a-b)<20&&Math.abs(b-c)<20)ink.push([j/4%r.width,Math.floor(j/4/r.width),a,b,c])
          }
          return {rows:[Math.min(...ink.map(x=>x[1])),Math.max(...ink.map(x=>x[1]))],left:Math.min(...ink.map(x=>x[0])),right:Math.max(...ink.map(x=>x[0])),count:ink.length,ink}
        })
      },{data:'data:image/png;base64,'+screenshot.toString('base64'),rows})
      assert(pixels.every(p=>p.count>20))
      if(!phase)baseline=pixels
      else if(!corrected)assert.deepEqual(pixels,baseline.slice(0,pixels.length),'legacy field ink stays unchanged')
      else if(phase===5||phase>=7)assert.deepEqual(pixels,baseline.slice(0,pixels.length),'stock restoration')
      else if(phase===1)assert.notDeepEqual(pixels,baseline,'registered face must alter actual ink')
      else if(phase===2)assert(pixels.every((p,i)=>p.right-p.left>baseline[i].right-baseline[i].left+20),'22pt must enlarge actual ink')
      else if(phase===4)assert(pixels.every(p=>p.left>=32&&p.left<=35),'asymmetric inset must shift ink')
      else if(phase===6)assert(pixels.every(p=>p.left<=3),'zero inset must remove padding')
      const trace=await page.evaluate(()=>window.trace)
      const label=[...new Map(trace.map(t=>[JSON.stringify(t),t])).values()].slice(-rows.length)
      assert(label.length===rows.length&&label.every(t=>t.text==='Sample 123'))
      assert(label.every(t=>t.font.includes('BloodFace')===(phase>0&&phase<5||phase===6)))
      console.log(lane,backend,dpr,phase,JSON.stringify({rows,pixels:pixels.map(({ink,...p})=>p),label}))
      // Edit and restore one field after registering the font and after changing insets.
      if(phase===1||phase===4){
        const k=phase===1?0:1,input=fields.nth(k)
        await input.focus();await input.press('End');await settle()
        const active=await input.evaluate(e=>({focus:document.activeElement===e,font:getComputedStyle(e).font,pad:getComputedStyle(e).padding,start:e.selectionStart,end:e.selectionEnd}))
        assert(active.focus&&active.font.includes(corrected&&phase===4?'22px':'13px')&&active.font.includes(corrected?near.loaded[0]:'system-ui')&&active.start===10&&active.end===10)
        await page.locator('#surface').screenshot({path:path.join(root,lane+'-'+backend+'-'+dpr+'-active-'+phase+'.png')})
        console.log(lane,backend,dpr,'focused',phase,JSON.stringify(active))
        await input.press('x')
        const base=phase*1000000+10010
        await page.waitForFunction(value=>accepted===value,base+(k===0?1000:1))
        assert.equal(await input.inputValue(),'Sample 123x')
        await input.press('Backspace')
        await page.waitForFunction(value=>accepted===value,base)
        assert.equal(await input.inputValue(),'Sample 123')
        console.log(lane,backend,dpr,'edit roundtrip',phase,k,'ok')
        if(phase===4){
          const cdp=await page.context().newCDPSession(page)
          await input.press('End')
          const baseValue=await input.inputValue()
          await cdp.send('Input.imeSetComposition',{text:'試',selectionStart:1,selectionEnd:1})
          await cdp.send('Input.imeSetComposition',{text:'',selectionStart:0,selectionEnd:0})
          await settle()
          assert.equal(await input.inputValue(),baseValue,'IME cancel')
          await cdp.send('Input.imeSetComposition',{text:'試',selectionStart:1,selectionEnd:1})
          await cdp.send('Input.insertText',{text:'試'})
          await page.waitForFunction(v=>accepted===v,base+3)
          assert.equal(await input.inputValue(),baseValue+'試')
          await input.press('Backspace')
          await page.waitForFunction(v=>accepted===v,base)
          assert.equal(await input.inputValue(),baseValue)
          console.log(lane,backend,dpr,'synthetic CDP composition cancel/commit ok')
          const long='W'.repeat(36)
          await input.press('End')
          await page.keyboard.insertText(long)
          await page.waitForFunction(v=>accepted===v,base+long.length)
          assert.equal(await input.inputValue(),baseValue+long)
          await settle()
          await input.press('Home');await input.press('End');await settle()
          const caret=await input.evaluate(e=>({scroll:e.scrollLeft,start:e.selectionStart,end:e.selectionEnd,width:e.scrollWidth,client:e.clientWidth}))
          console.log(lane,backend,dpr,'long caret',JSON.stringify(caret))
          assert(caret.scroll>0&&caret.start===46&&caret.end===46,'caret must scroll at trailing edge')
          await input.press('ControlOrMeta+a')
          await page.keyboard.insertText(baseValue)
          await page.waitForFunction(v=>accepted===v,base)
          assert.equal(await input.inputValue(),baseValue)
          console.log(lane,backend,dpr,'long value caret and restoration ok')
        }
        await settle()
      }
    }
    if(corrected){
      // Fault injection after the authentic replay: a re-created padded
      // owner cannot disturb a stable composing plain input, or keep its
      // own old editor/composition callbacks.
      const compose=async index=>{
        const input=fields.nth(index)
        await input.focus()
        await input.evaluate(e=>{
          e.dispatchEvent(new CompositionEvent('compositionstart',{data:''}))
          e.value='Sample 123試'
          e.setSelectionRange(e.value.length,e.value.length)
        })
        assert(await input.evaluate(e=>e.isComposing()))
      }
      await page.evaluate(()=>{window.beforeGen=[...document.querySelectorAll('#surface input')]})
      await compose(0)
      await page.evaluate(()=>{bumpId=BigInt('0x'+beforeGen[1].dataset.id);ownerBump=10000n})
      await page.setViewportSize({width:361,height:360})
      await page.waitForFunction(()=>document.querySelectorAll('#surface input')[1]!==beforeGen[1])
      const first=await fields.first().evaluate(e=>({same:e===beforeGen[0],active:e===document.activeElement,composing:e.isComposing(),value:e.value}))
      assert.deepEqual(first,{same:true,active:true,composing:true,value:'Sample 123試'})
      await fields.first().evaluate(e=>{e.value='Sample 123';e.dispatchEvent(new CompositionEvent('compositionend',{data:''}))})
      await compose(1)
      await page.evaluate(()=>{window.retiring=document.querySelectorAll('#surface input')[1];ownerBump=20000n})
      await page.setViewportSize({width:362,height:360})
      await page.waitForFunction(()=>document.querySelectorAll('#surface input')[1]!==retiring)
      assert.deepEqual(await fields.last().evaluate(e=>[e.isComposing(),e.value,e.dataset.id]),[false,'Sample 123',initial[1].id])
      await page.evaluate(()=>{retiring.value='stale';retiring.dispatchEvent(new CompositionEvent('compositionend',{data:'stale'}))})
      await settle()
      assert.equal(await fields.last().inputValue(),'Sample 123')
      assert.equal(await page.evaluate(()=>accepted),8010010)
      console.log(lane,backend,dpr,'same-ID owner change and stable composition controls ok')
    }
    assert.deepEqual(errors,[])
  }finally{await page.close()}
}
(async()=>{const b=await chromium.launch({executablePath:process.env.CHROME,headless:true,args:['--disable-background-networking','--no-first-run','--enable-gpu','--use-angle=metal']});try{console.log('Chrome',b.version());for(const backend of ['Canvas 2D','WebGPU'])for(const [lane,dpr] of [['parent',1],['candidate',1],['candidate',2]])await replay(b,backend,lane,dpr)}finally{await b.close()}})().catch(e=>{console.error(e);process.exitCode=1})
