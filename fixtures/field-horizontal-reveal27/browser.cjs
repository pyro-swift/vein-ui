const assert=require('node:assert/strict'),path=require('node:path'),fs=require('node:fs')
const {chromium}=require(process.env.PLAYWRIGHT_MODULE||'playwright-core')
const root=path.resolve(process.argv[2]), evidence=process.env.EVIDENCE_DIR
const initial='Sapphire mountain valley',append='W',secondInitial='Amber river meadow'
const passiveLeaves=process.argv.includes('--passive-leaves')
const settle=page=>page.evaluate(()=>new Promise(r=>requestAnimationFrame(()=>requestAnimationFrame(r))))
async function snapshot(page,input,tag){
  const state=await input.evaluate(e=>{
    const s=getComputedStyle(e),r=e.getBoundingClientRect(),left=parseFloat(s.paddingLeft),right=parseFloat(s.paddingRight)
    const ctx=document.createElement('canvas').getContext('2d')
    ctx.font=s.font
    return {value:e.value,selection:[e.selectionStart,e.selectionEnd,e.selectionDirection],focused:document.activeElement===e,
      scroll:e.scrollLeft,max:e.scrollWidth-e.clientWidth,scrollWidth:e.scrollWidth,clientWidth:e.clientWidth,
      content:r.width-left-right-parseFloat(s.borderLeftWidth)-parseFloat(s.borderRightWidth),left,right,font:s.font,rect:[r.width,r.height],
      caretX:left+ctx.measureText(e.value.slice(0,e.selectionEnd)).width-e.scrollLeft}
  })
  const png=await input.screenshot({caret:'hide'})
  if(evidence)fs.writeFileSync(path.join(evidence,tag+'.png'),png)
  const ink=await page.evaluate(async({data,left,right})=>{
    const image=new Image();image.src='data:image/png;base64,'+data;await image.decode()
    const c=document.createElement('canvas');c.width=image.width;c.height=image.height
    const ctx=c.getContext('2d');ctx.drawImage(image,0,0)
    const x=Math.ceil(left),w=c.width-x-Math.ceil(right),y=5,h=c.height-10
    const pixels=ctx.getImageData(x,y,w,h).data,mask=[]
    for(let i=0;i<pixels.length;i+=4){
      if(pixels[i]>128&&pixels[i+1]>128&&pixels[i+2]>128)mask.push(i/4)
    }
    return {width:w,height:h,mask,columns:[...new Set(mask.map(p=>p%w))]}
  },{data:png.toString('base64'),left:state.left,right:state.right})
  return {state,ink}
}
function compare(a,b){
  const maskA=new Set(a.ink.mask),maskB=new Set(b.ink.mask)
  const delta=other=>[...maskA].filter(x=>!other.has(x)).length+[...other].filter(x=>!maskA.has(x)).length
  const shift=dx=>new Set([...maskB].filter(x=>x%b.ink.width+dx>=0&&x%b.ink.width+dx<b.ink.width).map(x=>x+dx))
  return {delta:delta(maskB),bestDelta:Math.min(delta(maskB),delta(shift(-1)),delta(shift(1))),
    engineInk:a.ink.mask.length,nativeInk:b.ink.mask.length,
    engineColumns:a.ink.columns,nativeColumns:b.ink.columns}
}
async function replay(browser,lane,backend){
  const page=await browser.newPage({viewport:{width:320,height:250},deviceScaleFactor:1,reducedMotion:'reduce'})
  page.setDefaultTimeout(6000)
  const errors=[];page.on('pageerror',e=>errors.push(e.message))
  const fixed=lane.endsWith('-fixed'),modern=lane.startsWith('current')
  try{
    await page.route('**/*',route=>{
      const {origin,pathname}=new URL(route.request().url())
      if(origin!=='http://127.0.0.1')return route.abort()
      const f=pathname==='/'?'index.html':pathname.slice(1)
      if(!/^[\w-]+\.(html|js|wasm|wgsl|ttf)$/.test(f))return route.abort()
      return route.fulfill({path:path.join(root,lane,f)})
    })
    await page.addInitScript(backend=>{
      if(backend==='Canvas 2D')Object.defineProperty(navigator,'gpu',{value:undefined})
      window.editTrace=[];window.editCalls=[]
      const state=(e,k)=>{if(e.dataset.id||e.id==='reference')editTrace.push({kind:k,name:e.ariaLabel,value:e.value,start:e.selectionStart,end:e.selectionEnd,scroll:e.scrollLeft,max:e.scrollWidth-e.clientWidth})}
      const d=Object.getOwnPropertyDescriptor(HTMLInputElement.prototype,'value')
      Object.defineProperty(HTMLInputElement.prototype,'value',{...d,set(v){state(this,'value-before');d.set.call(this,v);state(this,'value-after')}})
      const select=HTMLInputElement.prototype.setSelectionRange
      HTMLInputElement.prototype.setSelectionRange=function(...a){state(this,'selection-before');select.apply(this,a);state(this,'selection-after')}
      document.addEventListener('beforeinput',e=>{
        if(e.target instanceof HTMLInputElement){state(e.target,'beforeinput')}
      },true)
      document.addEventListener('beforeinput',e=>{if(e.target instanceof HTMLInputElement)state(e.target,'beforeinput-prevented='+e.defaultPrevented)})
      document.addEventListener('input',e=>{if(e.target instanceof HTMLInputElement)state(e.target,'input')},true)
      const instantiate=WebAssembly.instantiate
      WebAssembly.instantiate=async(...args)=>{
        const r=await instantiate.apply(WebAssembly,args),e=(r.instance??r).exports
        if(!e?.read_surface_state)return r
        window.surfaceExports={passive:typeof e.read_surface_passive_leaves==='function',presentation:typeof e.read_surface_field_presentations==='function'}
        const exports={...e,edit_surface:(...a)=>{
          const result=e.edit_surface(...a)
          window.editCalls.push({command:a[4],anchor:a[5],caret:a[6],accepted:!!result})
          return result
        },step_surface:(...a)=>{
          const n=e.step_surface(...a)
          if(n){
            window.surfaceABI=new DataView(e.memory.buffer,Number(a[6]),4).getUint32(0,true)
            window.accepted=e.read_surface_state(a[0])
          }
          return n
        }}
        return r.instance?{...r,instance:{exports}}:{exports}
      }
    },backend)
    await page.goto('http://127.0.0.1/'+(!modern?'?stock=1':''))
    await page.evaluate(()=>window.ready)
    await page.waitForFunction(b=>document.querySelector('#status').textContent==='Blood / Wasm / '+b,backend)
    if(passiveLeaves){
      const state=await page.evaluate(()=>({abi:window.surfaceABI,...window.surfaceExports}))
      assert.deepEqual(state,{abi:2,passive:true,presentation:false})
      console.log('PASS unchanged ABI 2 surface exports',lane,backend,JSON.stringify(state))
    }
    const field=page.getByRole('textbox',{name:'First entry'}),second=page.getByRole('textbox',{name:'Second entry'}),reference=page.locator('#reference')
    assert.equal(await field.inputValue(),initial)
    assert.equal(await second.inputValue(),secondInitial)
    const setupReference=async input=>input.evaluate(e=>{
      const ref=document.querySelector('#reference'),s=getComputedStyle(e),r=e.getBoundingClientRect()
      for(const k of ['fontFamily','fontSize','fontWeight','fontStyle','lineHeight','paddingTop','paddingRight','paddingBottom','paddingLeft','borderTopWidth','borderRightWidth','borderBottomWidth','borderLeftWidth','borderStyle','borderRadius','boxSizing','letterSpacing','textAlign','direction','color','caretColor','textIndent','outline','appearance'])ref.style[k]=s[k]
      ref.style.width=r.width+'px';ref.style.height=r.height+'px';ref.value=e.value;ref.autocomplete='off';ref.spellcheck=false
    })
    await field.evaluate(e=>window.owner=e)
    await setupReference(field)
    const prefix=lane+'-'+backend.replace(' ','')
    const layout=()=>page.evaluate(()=>{
      const surface=document.querySelector('#surface'),r=surface.getBoundingClientRect(),b=document.body
      return {rect:[r.x,r.y,r.width,r.height],scroll:[surface.scrollLeft,surface.scrollTop,window.scrollX,window.scrollY,b.scrollLeft,b.scrollTop]}
    })
    const scrollState=input=>input.evaluate(e=>({value:e.value,start:e.selectionStart,end:e.selectionEnd,scroll:e.scrollLeft,max:e.scrollWidth-e.clientWidth,focused:document.activeElement===e}))
    const waitModel=async(a,b,mode=0)=>page.waitForFunction(n=>accepted===n,mode*1000000+new TextEncoder().encode(a).length*1000+new TextEncoder().encode(b).length)
    const beginEdit=async()=>page.evaluate(()=>{editTrace=[];editCalls=[]})
    const oneEdit=async()=>{const edits=await page.evaluate(()=>editCalls.filter(e=>e.command===1&&e.accepted));assert.equal(edits.length,1);return edits[0]}
    const verifyInk=(engine,native)=>{
      const diff=compare(engine,native)
      assert(diff.bestDelta<=Math.max(12,Math.ceil(native.ink.mask.length*.12)),JSON.stringify(diff))
      return diff
    }
    async function overwrite(input,value){
      await input.focus();await input.press('Meta+a')
      await page.keyboard.insertText(value);await settle(page)
      assert.equal(await input.inputValue(),value)
    }
    async function place(input,keys){
      await input.focus()
      for(const key of keys)await input.press(key)
      await settle(page)
    }
    await field.focus();await field.press('End');await settle(page)
    const before=await snapshot(page,field,prefix+'-engine-before')
    assert.equal(before.state.content,50)
    assert(before.state.focused&&before.state.selection[0]===initial.length&&before.state.selection[1]===initial.length)
    const layoutBefore=await layout()
    await beginEdit()
    await page.keyboard.insertText(append);await settle(page)
    const after=await snapshot(page,field,prefix+'-engine-after')
    const trace=await page.evaluate(()=>editTrace)
    const editReceipt=await oneEdit()
    assert.deepEqual(await layout(),layoutBefore)
    assert.equal(after.state.value,initial+append)
    assert.deepEqual(after.state.selection.slice(0,2),[initial.length+1,initial.length+1])
    assert(after.state.focused)
    assert(await field.evaluate(e=>e===window.owner))
    await waitModel(initial+append,secondInitial)
    assert.equal(await second.inputValue(),secondInitial)
    await reference.focus();await reference.press('End');await settle(page)
    const refBefore=await snapshot(page,reference,prefix+'-native-before')
    await page.keyboard.insertText(append);await settle(page)
    const refAfter=await snapshot(page,reference,prefix+'-native-after')
    assert.equal(refAfter.state.value,after.state.value)
    assert.deepEqual(refAfter.state.selection.slice(0,2),after.state.selection.slice(0,2))
    assert(refAfter.state.focused)
    assert.equal(refAfter.state.content,50)
    assert(refAfter.state.max>refBefore.state.max)
    assert(refAfter.state.scroll>=refAfter.state.max-1)
    const visible=after.state.scroll>=after.state.max-1
    const receipt={lane,backend,before:before.state,after:after.state,refBefore:refBefore.state,refAfter:refAfter.state,
      beforeComparison:compare(before,refBefore),tailComparison:compare(after,refAfter),trace,editReceipt,visible}
    console.log(JSON.stringify(receipt))
    if(fixed){
      assert(visible)
      assert.notDeepEqual(after.ink.mask,before.ink.mask)
      verifyInk(after,refAfter)
    }else assert(!visible,'known stock/predecessor negative no longer discriminates')

    // Independent matched midpoint where the collapsed caret must be
    // revealed without jumping to the end, then a visible middle and prefix.
    let firstValue=initial+append,secondValue=secondInitial
    for(const [tag,keys,position,letter,nearEdge] of [
      ['middle-edge',['Home','End','ArrowLeft'],initial.length-1,'W',true],
      ['middle-visible',['Home','ArrowRight','ArrowRight','ArrowRight','ArrowRight'],4,'Q',false],
      ['prefix',['Home'],0,'B',false]
    ]){
      await overwrite(field,initial)
      await waitModel(initial,secondValue)
      const overwriteEnd=await scrollState(field)
      if(fixed)assert(overwriteEnd.scroll>=overwriteEnd.max-1)
      await setupReference(field)
      await place(field,keys)
      const before=await scrollState(field),outer=await layout()
      await beginEdit();await page.keyboard.insertText(letter);await settle(page)
      const a=await snapshot(page,field,prefix+'-'+tag+'-engine')
      const wanted=initial.slice(0,position)+letter+initial.slice(position)
      firstValue=wanted
      assert.equal(a.state.value,wanted)
      assert.deepEqual(a.state.selection.slice(0,2),[position+1,position+1])
      await oneEdit();await waitModel(firstValue,secondValue)
      assert.deepEqual(await layout(),outer)
      assert(await field.evaluate(e=>e===window.owner))
      await place(reference,keys)
      await page.keyboard.insertText(letter);await settle(page)
      const n=await snapshot(page,reference,prefix+'-'+tag+'-native')
      assert.equal(n.state.value,wanted)
      assert.deepEqual(n.state.selection.slice(0,2),a.state.selection.slice(0,2))
      if(fixed){
        assert(Math.abs(a.state.scroll-n.state.scroll)<=1,JSON.stringify({tag,a:a.state,n:n.state}))
        if(nearEdge){assert(a.state.scroll>before.scroll);assert(a.state.scroll<a.state.max-1)}
        else assert.equal(a.state.scroll,before.scroll)
        verifyInk(a,n)
      }else if(nearEdge)assert(a.state.scroll<n.state.scroll-1)
      console.log(JSON.stringify({lane,backend,tag,before,engine:a.state,native:n.state,ink:compare(a,n)}))
    }
    // User scroll at a collapsed end or selected range is not an edit.
    await place(field,['End'])
    for(const selected of [false,true]){
      if(selected)await field.press('Shift+ArrowLeft')
      await field.evaluate(e=>{e.scrollLeft=20})
      const a=await scrollState(field)
      await page.mouse.move(3,3);await settle(page)
      const b=await scrollState(field)
      assert.equal(a.scroll,20);assert.deepEqual(b,a)
      console.log(JSON.stringify({lane,backend,tag:'unchanged-user-scroll',selected,b}))
    }
    // Short overwrite clamps natively and leaves the independent owner intact.
    await overwrite(field,'oak');firstValue='oak';await waitModel(firstValue,secondValue)
    let short=await scrollState(field);assert.equal(short.scroll,0);assert.equal(short.max,0)
    assert(await field.evaluate(e=>e===window.owner))
    assert.equal(await second.inputValue(),secondValue)
    // Real second owner, distinct content and append glyph. The first is
    // already blurred and its selection, value and scroll must not be touched.
    await setupReference(second);await place(second,['End'])
    const firstBlurred=await scrollState(field)
    await beginEdit();await page.keyboard.insertText('M');await settle(page)
    secondValue+='M';await oneEdit();await waitModel(firstValue,secondValue)
    const hold=await snapshot(page,second,prefix+'-holdout-engine')
    assert.deepEqual(await scrollState(field),firstBlurred)
    await place(reference,['End']);await page.keyboard.insertText('M');await settle(page)
    const holdRef=await snapshot(page,reference,prefix+'-holdout-native')
    assert.equal(hold.state.value,secondValue);assert.equal(holdRef.state.value,secondValue)
    if(fixed){assert(hold.state.scroll>=hold.state.max-1);verifyInk(hold,holdRef)}
    else assert(hold.state.scroll<holdRef.state.scroll-1)
    console.log(JSON.stringify({lane,backend,tag:'holdout',engine:hold.state,native:holdRef.state,ink:compare(hold,holdRef)}))

    // Resize is the real surface resize path, not an editor style override.
    await overwrite(field,initial);firstValue=initial;await waitModel(firstValue,secondValue)
    await place(field,['End'])
    await page.evaluate(()=>document.querySelector('#surface').style.width='106px')
    await page.waitForFunction(()=>document.querySelector('#access input').getBoundingClientRect().width===90)
    assert(await field.evaluate(e=>e===window.owner&&document.activeElement===e))
    await setupReference(field);await place(field,['End'])
    await page.keyboard.insertText('W');await settle(page);firstValue+='W'
    const widened=await snapshot(page,field,prefix+'-resized-engine')
    await place(reference,['End']);await page.keyboard.insertText('W');await settle(page)
    const widenedRef=await snapshot(page,reference,prefix+'-resized-native')
    await waitModel(firstValue,secondValue)
    assert.equal(widened.state.content,70)
    if(fixed){assert(widened.state.scroll>=widened.state.max-1);verifyInk(widened,widenedRef)}
    console.log(JSON.stringify({lane,backend,tag:'resized-edit',engine:widened.state,native:widenedRef.state,ink:compare(widened,widenedRef)}))
    await page.evaluate(()=>document.querySelector('#surface').style.width='86px')
    await page.waitForFunction(()=>document.querySelector('#access input').getBoundingClientRect().width===70)
    // A real Chromium IME preedit on the supported composing profile.
    // The stock host predates composition event binding; it is not qualified here.
    if(modern){
      await place(field,['End'])
      const cdp=await page.context().newCDPSession(page)
      await cdp.send('Input.imeSetComposition',{text:'試験',selectionStart:2,selectionEnd:2})
      await settle(page)
      assert(await field.evaluate(e=>e.isComposing()))
      const preedit=await scrollState(field);assert(preedit.value.includes('試験'))
      await waitModel(firstValue,secondValue)
      await page.mouse.move(4,4);await settle(page)
      assert.deepEqual(await scrollState(field),preedit)
      await cdp.send('Input.imeSetComposition',{text:'',selectionStart:0,selectionEnd:0})
      await settle(page);await waitModel(firstValue,secondValue)
      assert.equal(await field.inputValue(),firstValue)
      console.log(JSON.stringify({lane,backend,tag:'real-ime-preedit',preedit,restored:await scrollState(field)}))
    }
    // Real public readonly field, then retire and restore that keyed owner.
    const mode=page.getByRole('button',{name:'Mode'})
    await mode.focus();await page.keyboard.press('Enter');await waitModel(firstValue,secondValue,1)
    assert.equal(await field.inputValue(),'Locked coastal grove')
    assert(await field.evaluate(e=>e.readOnly))
    await field.focus();await field.press('End');await settle(page)
    const locked=await scrollState(field)
    await beginEdit();await page.keyboard.insertText('X');await settle(page)
    assert.deepEqual(await scrollState(field),locked)
    assert.equal(await page.evaluate(()=>editCalls.filter(e=>e.command!==0&&e.accepted).length),0)
    await mode.focus();await page.keyboard.press('Enter');await waitModel(firstValue,secondValue,2)
    assert.equal(await field.count(),0);assert.equal(await second.inputValue(),secondValue)
    await mode.focus();await page.keyboard.press('Enter');await waitModel(firstValue,secondValue)
    assert.equal(await field.inputValue(),firstValue)
    assert(!(await field.evaluate(e=>document.activeElement===e)))
    assert.equal(await second.inputValue(),secondValue)
    console.log(JSON.stringify({lane,backend,tag:'readonly-retire-restore',locked,restored:await scrollState(field)}))
    assert.deepEqual(errors,[])
    return visible
  }finally{await page.close()}
}
async function main(){
  const browser=await chromium.launch({executablePath:process.env.CHROME,headless:true,args:['--disable-background-networking','--no-first-run','--enable-gpu','--use-angle=metal']})
  try{
    const results=[]
    for(const backend of ['Canvas 2D','WebGPU'])for(const lane of passiveLeaves?['current','current-fixed']:['baseline','current','baseline-fixed','current-fixed'])results.push(await replay(browser,lane,backend))
    console.log('Visibility observations',results)
  }finally{await browser.close()}
}
main().catch(e=>{console.error(e);process.exitCode=1})
