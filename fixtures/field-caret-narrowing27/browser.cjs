const assert=require('node:assert/strict'),path=require('node:path')
const {chromium}=require(process.env.PLAYWRIGHT_MODULE||'playwright-core')
const root=path.resolve(process.argv[2]),oldOnly=process.argv.includes('--old-only')
const wide=316,narrow=258
const firstText=('Cedar valley meadow and river. ').repeat(5).slice(0,144)
const secondText=('Amber stone and willow grove. ').repeat(5).slice(0,139)
const settle=p=>p.evaluate(()=>new Promise(r=>requestAnimationFrame(()=>requestAnimationFrame(r))))
const state=e=>{
  const s=getComputedStyle(e),cn=document.createElement('canvas').getContext('2d')
  cn.font=s.font
  const x=cn.measureText(e.value.slice(0,e.selectionEnd)).width
  return {value:e.value,selection:[e.selectionStart,e.selectionEnd,e.selectionDirection],
    focused:document.activeElement===e,scroll:e.scrollLeft,width:e.clientWidth,max:e.scrollWidth-e.clientWidth,
    x,visible:x>=e.scrollLeft-1&&x<=e.scrollLeft+e.clientWidth+1,rect:e.getBoundingClientRect().width,
    composing:!!e.isComposing?.()}
}
async function mask(page,input){
  const edges=await input.evaluate(e=>{const s=getComputedStyle(e);return [Math.ceil(parseFloat(s.paddingLeft)),Math.ceil(parseFloat(s.paddingRight))]})
  const png=await input.screenshot({caret:'hide'})
  return page.evaluate(async({data,edges})=>{
    const i=new Image();i.src='data:image/png;base64,'+data;await i.decode()
    const c=document.createElement('canvas');c.width=i.width;c.height=i.height
    const ctx=c.getContext('2d');ctx.drawImage(i,0,0)
    const w=c.width-edges[0]-edges[1],y=5,h=c.height-10,p=ctx.getImageData(edges[0],y,w,h).data
    const mask=[];for(let i=0;i<p.length;i+=4)if(p[i]>128&&p[i+1]>128&&p[i+2]>128)mask.push(i/4)
    return {w,mask}
  },{data:png.toString('base64'),edges})
}
function inkDelta(a,b){
  assert.equal(a.w,b.w)
  const aa=new Set(a.mask)
  const delta=dx=>{
    const bb=new Set(b.mask.filter(x=>x%b.w+dx>=0&&x%b.w+dx<b.w).map(x=>x+dx))
    return [...aa].filter(x=>!bb.has(x)).length+[...bb].filter(x=>!aa.has(x)).length
  }
  return Math.min(delta(-1),delta(0),delta(1))
}
async function replay(browser,backend,lane){
  const page=await browser.newPage({viewport:{width:480,height:280},deviceScaleFactor:1,reducedMotion:'reduce'})
  page.setDefaultTimeout(6000)
  const errors=[];page.on('pageerror',e=>errors.push(e.message))
  const fixed=lane==='candidate'
  try{
    await page.route('**/*',r=>{
      const u=new URL(r.request().url()),f=u.pathname==='/'?'index.html':u.pathname.slice(1)
      if(u.origin!=='http://127.0.0.1'||!/^[-\w]+\.(html|js|wasm|wgsl|ttf)$/.test(f))return r.abort()
      return r.fulfill({path:path.join(root,lane,f)})
    })
    await page.addInitScript(backend=>{
      if(backend==='Canvas 2D')Object.defineProperty(navigator,'gpu',{value:undefined})
      window.edits=[]
      const instantiate=WebAssembly.instantiate
      WebAssembly.instantiate=async(...args)=>{
        const r=await instantiate.apply(WebAssembly,args),e=(r.instance??r).exports
        if(!e?.read_surface_state)return r
        const exports={...e,edit_surface:(...a)=>{
          const result=e.edit_surface(...a);edits.push({cmd:a[4],accepted:!!result});return result
        },step_surface:(...a)=>{
          const n=e.step_surface(...a)
          if(n){
            window.surfaceABI=new DataView(e.memory.buffer,Number(a[6]),4).getUint32(0,true)
            window.model=e.read_surface_state(a[0])
          }
          return n
        }}
        window.passive=typeof e.read_surface_passive_leaves==='function'
        window.presentation=typeof e.read_surface_field_presentations==='function'
        return r.instance?{...r,instance:{exports}}:{exports}
      }
    },backend)
    await page.goto('http://127.0.0.1/')
    await page.evaluate(()=>ready)
    await page.waitForFunction(b=>document.querySelector('#status').textContent==='Blood / Wasm / '+b,backend)
    assert.deepEqual(await page.evaluate(()=>[surfaceABI,passive,presentation]),[2,true,false])
    const first=page.getByRole('textbox',{name:'First entry'}),second=page.getByRole('textbox',{name:'Second entry'}),ref=page.locator('#reference')
    await first.evaluate(e=>window.firstOwner=e);await second.evaluate(e=>window.secondOwner=e)
    const resize=async w=>{
      await page.evaluate(w=>document.querySelector('#surface').style.width=w+'px',w)
      await page.waitForFunction(w=>[...document.querySelectorAll('#access input')].every(e=>e.getBoundingClientRect().width===w-16),w)
      await settle(page)
    }
    const outer=()=>page.evaluate(()=>[scrollX,scrollY,document.body.scrollLeft,document.body.scrollTop,
      document.querySelector('#surface').scrollLeft,document.querySelector('#surface').scrollTop])
    const read=e=>e.evaluate(state)
    const place=async(e,keys)=>{await e.focus();for(const k of keys)await e.press(k);await settle(page)}
    const overwrite=async(e,value)=>{await place(e,['Meta+a']);await page.keyboard.insertText(value);await settle(page);assert.equal(await e.inputValue(),value)}
    const noEdit=()=>page.evaluate(()=>{edits=[];return model})
    const checkNoEdit=async previous=>{
      assert.equal(await page.evaluate(()=>model),previous)
      assert.deepEqual(await page.evaluate(()=>edits.filter(e=>e.accepted)),[])
    }
    const reference=async e=>e.evaluate(e=>{
      const r=document.querySelector('#reference'),s=getComputedStyle(e)
      for(const k of ['fontFamily','fontSize','fontWeight','fontStyle','lineHeight','paddingTop','paddingRight','paddingBottom','paddingLeft','borderTopWidth','borderRightWidth','borderBottomWidth','borderLeftWidth','borderStyle','borderRadius','boxSizing','letterSpacing','textAlign','direction','color','caretColor','textIndent','outline','appearance'])r.style[k]=s[k]
      r.style.width=e.getBoundingClientRect().width+'px';r.style.height=e.getBoundingClientRect().height+'px'
      r.value=e.value;r.autocomplete='off';r.spellcheck=false
    })
    await overwrite(first,firstText);await overwrite(second,secondText)
    await page.waitForFunction(()=>model===144139)
    // Match both complete width transitions. A raw browser shrink may
    // itself leave the caret hidden; a deliberate native caret reveal at the
    // same selection supplies the independent, actual visible-ink reference.
    async function contrast(e,tag,keys,revealKeys,needCorrection){
      await resize(wide);await place(e,keys)
      const before=await read(e),other=e===first?second:first
      const otherBefore=await read(other),outside=await outer(),m=await noEdit()
      assert(before.visible&&before.focused)
      if(tag==='fit-to-overflow')assert.equal(before.max,0);else assert(before.max>0)
      await resize(narrow)
      const after=await read(e),actual=await mask(page,e)
      assert.equal(after.value,before.value);assert.deepEqual(after.selection,before.selection)
      assert(after.focused&&after.width<before.width);assert.deepEqual(await outer(),outside)
      const otherAfter=await read(other)
      assert.equal(otherAfter.value,otherBefore.value);assert.deepEqual(otherAfter.selection,otherBefore.selection)
      assert.equal(otherAfter.scroll,otherBefore.scroll)
      await checkNoEdit(m)
      assert(await first.evaluate(e=>e===firstOwner));assert(await second.evaluate(e=>e===secondOwner))
      await resize(wide);await reference(e);await place(ref,keys)
      const nativeBefore=await read(ref)
      assert.equal(nativeBefore.width,before.width);assert.deepEqual(nativeBefore.selection.slice(0,2),before.selection.slice(0,2))
      await ref.evaluate((r,w)=>{r.style.width=w+'px'},after.rect);await settle(page)
      const raw=await read(ref)
      await place(ref,revealKeys)
      const navigated=await read(ref)
      assert(navigated.visible&&navigated.width===after.width,JSON.stringify({tag,navigated,after}))
      assert.deepEqual(navigated.selection.slice(0,2),after.selection.slice(0,2))
      // Native navigation may scroll all the way to End for a middle
      // caret. Keep that observation, then independently set the native
      // aperture to the smallest measured horizontal correction.
      if(tag==='middle-edge'){
        const target=Math.max(0,Math.min(raw.max,Math.floor(raw.x-raw.width)))
        await ref.evaluate((e,x)=>{e.scrollLeft=x},target);await settle(page)
      }
      const native=await read(ref),oracle=await mask(page,ref)
      assert(native.visible&&native.width===after.width)
      assert.deepEqual(native.selection.slice(0,2),after.selection.slice(0,2))
      const delta=inkDelta(actual,oracle)
      console.log(JSON.stringify({backend,lane,tag,before,after,nativeBefore,raw,navigated,native,delta}))
      if(needCorrection){
        if(fixed){assert(after.visible);assert(Math.abs(after.scroll-native.scroll)<=1);assert(delta<=Math.max(12,Math.ceil(oracle.mask.length*.12)))}
        else {assert(!after.visible,'parent shrink must leave this caret hidden');assert(delta>12)}
      }else {assert(after.visible);assert.equal(after.scroll,before.scroll);assert(delta<=Math.max(12,Math.ceil(oracle.mask.length*.12)))}
      if(tag==='middle-edge'&&fixed)assert(after.scroll<after.max-1)
    }
    await contrast(first,'end',['End'],['Home','End'],true)
    await contrast(first,'middle-edge',['End','ArrowLeft','ArrowLeft','ArrowLeft'],['ArrowLeft','ArrowRight'],true)
    await contrast(first,'middle-visible',['Home','ArrowRight','ArrowRight','ArrowRight','ArrowRight'],[],false)
    await contrast(first,'prefix',['Home'],[],false)
    await contrast(second,'second-owner',['End'],['Home','End'],true)
    // User deliberately scrolled away from the caret and range selection.
    // Neither should be rescued merely because the rectangle narrows.
    for(const range of [false,true]){
      await resize(wide);await place(first,range?['End','Shift+ArrowLeft']:['End'])
      await first.evaluate(e=>{e.scrollLeft=17});await settle(page)
      const before=await read(first),m=await noEdit()
      assert.equal(before.scroll,17)
      await resize(narrow)
      const after=await read(first);assert.equal(after.scroll,17)
      assert.deepEqual(after.selection,before.selection);assert.equal(after.value,before.value);await checkNoEdit(m)
      await page.mouse.move(4,4);await settle(page);assert.deepEqual(await read(first),after)
      console.log(JSON.stringify({backend,lane,tag:range?'range':'user-scroll',before,after}))
    }
    await resize(wide);await place(first,['End','Shift+ArrowLeft'])
    const selectionBefore=await read(first),selectedModel=await noEdit()
    assert(selectionBefore.visible&&selectionBefore.selection[0]!==selectionBefore.selection[1])
    await resize(narrow)
    const selectionAfter=await read(first)
    assert.equal(selectionAfter.scroll,selectionBefore.scroll)
    assert.deepEqual(selectionAfter.selection,selectionBefore.selection);await checkNoEdit(selectedModel)
    console.log(JSON.stringify({backend,lane,tag:'visible-range',before:selectionBefore,after:selectionAfter}))
    // A real Chromium preedit continues to own value/selection while the
    // surface shrinks. Do not turn it into a controlled edit or move focus.
    await resize(wide);await place(first,['End'])
    const cdp=await page.context().newCDPSession(page)
    await cdp.send('Input.imeSetComposition',{text:'試験',selectionStart:2,selectionEnd:2})
    await settle(page)
    const preedit=await read(first),m=await noEdit()
    assert(preedit.composing&&preedit.value.endsWith('試験'))
    await resize(narrow)
    const during=await read(first);assert(during.composing&&during.focused)
    assert.equal(during.value,preedit.value);assert.deepEqual(during.selection,preedit.selection);await checkNoEdit(m)
    await cdp.send('Input.imeSetComposition',{text:'',selectionStart:0,selectionEnd:0})
    await settle(page);assert.equal(await first.inputValue(),firstText)
    assert.equal(await page.evaluate(()=>model),m)
    assert.deepEqual(await page.evaluate(()=>edits.filter(e=>e.accepted&&e.cmd!==0)),[])
    // Existing accepted-edit visibility remains true in both old and new.
    await place(first,['End']);await noEdit()
    await page.keyboard.insertText('W');await settle(page)
    const edited=await read(first);assert(edited.visible)
    assert.equal(edited.value,firstText+'W')
    assert.equal(await page.evaluate(()=>edits.filter(e=>e.accepted&&e.cmd===1).length),1)
    await overwrite(first,'oak');await resize(wide);await place(first,['End']);await resize(narrow)
    assert.equal((await read(first)).scroll,0)
    await page.locator('#outside').focus()
    await resize(wide);const blurred=await read(first);await resize(narrow)
    assert.equal((await read(first)).focused,false);assert.equal((await read(first)).scroll,blurred.scroll)
    console.log(JSON.stringify({backend,lane,tag:'composition-edit-short-blur',preedit,during,edited,blurred}))
    // Previously fitting text is a separate branch: only the new
    // rectangle overflows. The same visible end must survive.
    await overwrite(first,firstText.slice(0,42))
    await contrast(first,'fit-to-overflow',['End'],['Home','End'],true)
    const mode=page.getByRole('button',{name:'Mode'})
    await mode.focus();await mode.press('Enter')
    await page.waitForFunction(()=>document.querySelector('#access input').readOnly)
    await resize(136);await place(first,['End'])
    const lockedBefore=await read(first),lockedModel=await noEdit()
    assert(lockedBefore.focused&&lockedBefore.max>0&&lockedBefore.visible)
    await resize(86)
    const lockedAfter=await read(first)
    assert.equal(lockedAfter.scroll,lockedBefore.scroll)
    assert.deepEqual(lockedAfter.selection,lockedBefore.selection);await checkNoEdit(lockedModel)
    console.log(JSON.stringify({backend,lane,tag:'readonly-narrow',before:lockedBefore,after:lockedAfter}))
    assert.deepEqual(errors,[])
  }finally{await page.close()}
}
async function main(){
  const browser=await chromium.launch({executablePath:process.env.CHROME,headless:true,args:['--disable-background-networking','--no-first-run','--enable-gpu','--use-angle=metal']})
  try{
    console.error('Chromium '+browser.version())
    for(const backend of ['Canvas 2D','WebGPU'])for(const lane of oldOnly?['parent']:['parent','candidate'])await replay(browser,backend,lane)
  }finally{await browser.close()}
}
main().catch(e=>{console.error(e);process.exitCode=1})
