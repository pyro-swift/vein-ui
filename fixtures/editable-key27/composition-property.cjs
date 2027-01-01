const assert=require('node:assert/strict')
const {chromium}=require(process.env.PLAYWRIGHT_MODULE||'playwright-core')
;(async()=>{
  const browser=await chromium.launch({executablePath:process.env.CHROME,headless:true,args:['--no-first-run','--disable-background-networking']})
  try {
    const page=await browser.newPage()
    await page.setContent('<input id="field">')
    const property=await page.evaluate(()=>{
      const el=document.querySelector('input'), names=['compositionstart','compositionupdate','compositionend']
      window.counts={property:{},listener:{}};const native={}
      for(const name of names){
        native[name]='on'+name in el
        counts.property[name]=counts.listener[name]=0
        el['on'+name]=()=>counts.property[name]++
        el.addEventListener(name,()=>counts.listener[name]++)
      }
      el.focus()
      return native
    })
    const cdp=await page.context().newCDPSession(page)
    await cdp.send('Input.imeSetComposition',{text:'あ',selectionStart:1,selectionEnd:1})
    await cdp.send('Input.imeSetComposition',{text:'あい',selectionStart:2,selectionEnd:2})
    await cdp.send('Input.insertText',{text:'あい'})
    const got=await page.evaluate(()=>({counts,value:document.querySelector('input').value}))
    console.log('Chrome',browser.version(),JSON.stringify({native:property,...got}))
    assert.equal(got.value,'あい')
    assert.deepEqual(got.counts.property,{compositionstart:0,compositionupdate:0,compositionend:0})
    assert.deepEqual(got.counts.listener,{compositionstart:1,compositionupdate:3,compositionend:1})
    await cdp.detach();await page.close()
  }finally{await browser.close()}
})().catch(e=>{console.error(e);process.exitCode=1})
