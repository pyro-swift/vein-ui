const assert=require('node:assert/strict')
const fs=require('node:fs')
const http=require('node:http')
const path=require('node:path')
const crypto=require('node:crypto')
const {chromium}=require(process.env.PLAYWRIGHT_MODULE||'playwright-core')
const root=path.resolve(process.argv[2])
const lanes=(process.argv[3]||'parent,candidate,control,compat').split(',')
const types={js:'text/javascript',wasm:'application/wasm',html:'text/html',wgsl:'text/plain'}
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
  const url=origin+'/'+lane+'/index.html'
  try{
    await page.goto(url)
    await page.locator('#status').filter({hasText:backend}).waitFor({state:'attached'})
    const fields=page.locator('#surface input')
    await fields.first().waitFor()
    const enhanced=lane==='candidate'
    await page.evaluate(()=>{ window.original=[...document.querySelectorAll('#surface input')] })
    const press=async key=>{await page.keyboard.press(key);await settle()}
    async function expect(home,work,focus){
      const values=[home,work]
      const rows=await fields.evaluateAll(nodes=>nodes.map((e,i)=>{
        const read=key=>e.getAttribute('aria-'+key)
        const targets=(read('describedby')||'').split(' ').filter(Boolean)
        const text=targets.map(id=>{
          const node=document.getElementById(id)
          if(!node||node.tabIndex>=0||node.closest('input,button')||node.parentNode!==e.parentNode) throw Error('Invalid description target')
          return node.textContent
        })
        return {same:e===original[i],value:e.value,focused:e===document.activeElement,label:read('label'),
          required:read('required'),invalid:read('invalid'),describedby:read('describedby'),targets,text}
      }))
      assert.equal(rows.length,2)
      const targets=rows.flatMap(r=>r.targets)
      assert.equal(new Set(targets).size,targets.length)
      const tree=(await ax()).filter(n=>n.name?.value==='Address'&&['textbox','combobox'].includes(n.role?.value))
      assert.equal(tree.length,2)
      for(let i=0;i<2;i++){
        const row=rows[i],value=values[i]
        const hint=i?'Work address':'Home address'
        const status=value===''?(i?'Unknown work':'Unknown home'):value==='a'?(i?'Known region':'Check region'):value==='ab'?'Region found':null
        const expected=enhanced&&value!=='abc'?[hint,...(status?[status]:[])]:[]
        const required=enhanced&&i===0&&value!=='abc', invalid=enhanced&&value===''
        assert.ok(row.same)
        assert.equal(row.focused,focus===i)
        assert.equal(row.label,'Address')
        assert.equal(row.value,value)
        assert.equal(row.required,required?'true':null)
        assert.equal(row.invalid,invalid?'true':null)
        assert.deepEqual(row.text,expected)
        if(!expected.length)assert.equal(row.describedby,null)
        const axNode=tree[i]
        assert.equal(property(axNode,'required')===true,required)
        assert.equal(property(axNode,'invalid')==='true',invalid)
        assert.equal(axNode.description?.value||'',expected.join(' '))
      }
      if(focus===0&&home===''&&work==='')console.log(backend,width,lane,JSON.stringify(rows))
      return targets
    }
    await fields.first().focus();await settle()
    const before=await expect('','',0)
    await press('a');await expect('a','',0)
    await press('b');await expect('ab','',0)
    await press('c');await expect('abc','',0)
    if(enhanced)for(const id of before.slice(0,2))assert.equal(await page.locator('#'+id).count(),0)
    await press('Tab');await expect('abc','',1)
    await press('a');await expect('abc','a',1)
    assert.equal(await fields.last().getAttribute('role'),'combobox')
    assert.ok(await fields.last().getAttribute('aria-controls'))
    await press('b');await expect('abc','ab',1)
    assert.equal(await fields.last().getAttribute('aria-controls'),null)
    await press('c');await expect('abc','abc',1)
    await press('Shift+Tab');await expect('abc','abc',0)
    await press(process.platform==="darwin"?"Meta+a":"Control+a");await press("Backspace");await expect("","abc",0)
    assert.deepEqual(errors,[])
    console.log('PASS',backend,width,lane,'two original editors, independent status updates, removal, combo and Tab')
  }finally{await cdp.detach();await page.close()}
}
async function main(){
  await new Promise(r=>server.listen(0,'127.0.0.1',r))
  const b=await chromium.launch({executablePath:process.env.CHROME,headless:true,args:['--disable-background-networking','--no-first-run','--enable-gpu',...(process.platform==='darwin'?['--use-angle=metal']:[])]})
  try{
    console.log(b.version())
    for(const backend of ['Canvas 2D','WebGPU'])for(const lane of lanes){
      for(const width of lane==='candidate'?[358,700]:[358])await replay(b,backend,width,lane)
    }
  }finally{await b.close()}
}
main().catch(e=>{console.error(e);process.exitCode=1}).finally(()=>server.close())
