const assert=require('node:assert/strict')
const fs=require('node:fs')
const http=require('node:http')
const path=require('node:path')
const crypto=require('node:crypto')
const {chromium}=require(process.env.PLAYWRIGHT_MODULE||'playwright-core')
const root=path.resolve(process.argv[2])
const lanes=(process.argv[3]||'parent,candidate,control,compat').split(',')
const types={js:'text/javascript',wasm:'application/wasm',html:'text/html',wgsl:'text/plain',ttf:'font/ttf'}
for(const lane of lanes){
  const dir=path.join(root,lane), manifest=fs.readFileSync(dir+'.sha256','utf8')
  for(const name of fs.readdirSync(dir)){
    const hash=crypto.createHash('sha256').update(fs.readFileSync(path.join(dir,name))).digest('hex')
    assert.ok(manifest.split('\n').includes(hash+'  '+name),lane+'/'+name)
  }
}
const server=http.createServer((req,res)=>{
  const [,lane,file]=new URL(req.url,'http://localhost').pathname.split('/')
  if(!lanes.includes(lane)||!/^[a-zA-Z0-9_.-]+$/.test(file||''))return res.writeHead(404).end()
  fs.readFile(path.join(root,lane,file),(err,data)=>{
    if(err)return res.writeHead(404).end()
    res.writeHead(200,{'Content-Type':types[file.split('.').pop()]});res.end(data)
  })
})
async function replay(b,backend,width,lane){
  const page=await b.newPage({viewport:{width,height:600},reducedMotion:'reduce'})
  page.setDefaultTimeout(5000)
  const cdp=await page.context().newCDPSession(page), errors=[]
  page.on('pageerror',e=>errors.push(e.message))
  const origin='http://127.0.0.1:'+server.address().port
  await page.route(u=>u.origin!==origin,r=>r.abort())
  await page.addInitScript(backend=>{
    if(backend==='Canvas 2D')Object.defineProperty(navigator,'gpu',{value:undefined})
  },backend)
  const settle=()=>page.evaluate(()=>new Promise(r=>requestAnimationFrame(()=>requestAnimationFrame(r))))
  const ax=async()=> (await cdp.send('Accessibility.getFullAXTree')).nodes.filter(n=>!n.ignored)
  const property=(node,key)=>node.properties?.find(p=>p.name===key)?.value.value
  const url=origin+'/'+lane+'/index.html'+(lane==='font'?'?font=1':'')
  try {
    await page.goto(url)
    await page.locator('#status').filter({hasText:backend}).waitFor({state:'attached'})
    const field=page.locator('input[aria-label=Department]'), plain=page.locator('input[aria-label=Notes]')
    const press=async key=>{await page.keyboard.press(key);await settle()}
    await field.focus();await settle()
    let original=await field.elementHandle()
    const enhanced=['candidate','ordinary','font'].includes(lane)
    const inspect=async(open,invalid,value,same=true)=>{
      const row=await field.evaluate((el,orig)=>({
        same:el===orig,name:el.getAttribute('aria-label'),role:el.getAttribute('role'),
        expanded:el.getAttribute('aria-expanded'),autocomplete:el.getAttribute('aria-autocomplete'),
        controls:el.getAttribute('aria-controls'),active:el.getAttribute('aria-activedescendant'),
        required:el.getAttribute('aria-required'),invalid:el.getAttribute('aria-invalid'),
        description:(el.getAttribute('aria-describedby')||'').split(' ').map(id=>document.getElementById(id)?.textContent).join(' '),
        value:el.value,focus:document.activeElement===el,selection:[el.selectionStart,el.selectionEnd]
      }),original)
      assert.equal(row.same,same);assert.equal(row.focus,true)
      assert.equal(row.role,enhanced||open?'combobox':null)
      assert.equal(row.expanded,open?'true':enhanced?'false':null)
      assert.equal(row.autocomplete,enhanced?'list':null)
      assert.equal(row.value,value)
      assert.equal(row.name,'Department');assert.equal(row.required,'true')
      assert.equal(row.invalid,invalid?'true':null)
      assert.equal(row.description,invalid?'Choose a department No matches':'Choose a department')
      assert.equal(!!row.controls,open);if(!open)assert.equal(row.active,null)
      if(row.controls)assert.ok(await page.locator('#'+row.controls).count()===1)
      if(row.active)assert.ok(await page.locator('#'+row.active).count()===1)
      const tree=await ax()
      const node=tree.find(n=>n.name?.value==='Department'&&['textbox','combobox'].includes(n.role?.value))
      assert.ok(node);assert.equal(node.role.value,enhanced||open?'combobox':'textbox')
      assert.equal(property(node,'expanded'),open?true:enhanced?false:undefined)
      assert.equal(property(node,'autocomplete'),enhanced?'list':undefined)
      assert.equal(node.description?.value,row.description)
      assert.equal(property(node,'invalid')==='true',invalid)
      assert.equal(await plain.getAttribute('role'),null)
      assert.equal(await plain.getAttribute('aria-expanded'),null)
      assert.equal(await plain.getAttribute('aria-autocomplete'),null)
      assert.equal(await page.getByRole('combobox',{name:'Choose region'}).getAttribute('aria-autocomplete'),null)
      console.log(backend,width,lane,JSON.stringify(row))
      return row
    }
    await inspect(false,false,'')
    await press('a');let opened=await inspect(true,false,'a')
    await press('ArrowLeft');assert.deepEqual((await inspect(true,false,'a')).selection,[0,0])
    await press('ArrowRight');assert.deepEqual((await inspect(true,false,'a')).selection,[1,1])
    await press('Escape');await inspect(false,false,'a')
    assert.equal(await page.locator('#'+opened.controls).count(),0)
    await press('x');await inspect(false,true,'ax')
    await press('Backspace');await inspect(true,false,'a')
    const pick=page.getByRole('option',{name:'Accounting'})
    await pick.focus();await press('Enter');await inspect(false,false,'Accounting')
    await page.getByLabel('Replace editor').focus();await press('Enter')
    await inspect(false,false,'',false)
    // Browser composition, not physical IME hardware. Preserve the editor
    // object and combobox semantics during preedit and commit.
    original=await field.elementHandle()
    await cdp.send('Input.imeSetComposition',{text:'あ',selectionStart:1,selectionEnd:1})
    await settle()
    assert.equal(await field.evaluate((el,orig)=>el===orig&&document.activeElement===el,original),true)
    assert.equal(await field.getAttribute('aria-autocomplete'),enhanced?'list':null)
    await cdp.send('Input.insertText',{text:'あ'})
    await settle()
    await inspect(false,false,'あ')
    assert.deepEqual(errors,[])
    console.log('PASS',backend,width,lane)
  }finally{await cdp.detach();await page.close()}
}
async function main(){
  await new Promise(r=>server.listen(0,'127.0.0.1',r))
  const b=await chromium.launch({executablePath:process.env.CHROME,headless:true,args:['--disable-background-networking','--no-first-run','--enable-gpu',...(process.platform==='darwin'?['--use-angle=metal']:[])]})
  try{
    console.log(b.version())
    for(const backend of ['Canvas 2D','WebGPU'])for(const lane of lanes){
      for(const width of ['candidate','ordinary','font'].includes(lane)?[358,700]:[358])await replay(b,backend,width,lane)
    }
  }finally{await b.close()}
}
main().catch(e=>{console.error(e);process.exitCode=1}).finally(()=>server.close())
