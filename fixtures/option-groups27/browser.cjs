const assert=require('node:assert/strict')
const fs=require('node:fs')
const http=require('node:http')
const path=require('node:path')
const crypto=require('node:crypto')
const {chromium}=require(process.env.PLAYWRIGHT_MODULE||'playwright-core')
const root=path.resolve(process.argv[2])
const lanes=(process.argv[3]||'locked,current').split(',')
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
  const tree=async()=> (await cdp.send('Accessibility.getFullAXTree')).nodes.filter(n=>!n.ignored)
  const find=(nodes,role,name)=>nodes.find(n=>n.role?.value===role&&n.name?.value===name)
  const property=(node,key)=>node.properties?.find(p=>p.name===key)?.value.value
  const press=async key=>{await page.keyboard.press(key);await settle()}
  const hit=async el=>{const r=await el.boundingBox();assert.ok(r);await page.mouse.click(r.x+r.width/2,r.y+r.height/2);await settle()}
  const ctl=name=>page.getByLabel(name,{exact:true})
  const combo=name=>page.getByRole('combobox',{name,exact:true})
  const option=name=>page.getByRole('option',{name,exact:true})
  const at=async el=>{assert.equal(await el.evaluate(e=>document.activeElement===e),true)}
  try {
    await page.goto(origin+'/'+lane+'/index.html')
    await page.locator('#status').filter({hasText:backend}).waitFor({state:'attached'})
    await combo('Choose color').waitFor()
    const base=await tree()
    assert.equal(find(base,'group','Display mode'),undefined)
    const plain=find(base,'button','Plain choice')
    assert.ok(plain);assert.equal(property(plain,'pressed'),'true')
    await hit(combo('Choose color'))
    await option('Red').waitFor();await at(option('Red'))
    const flat=await tree()
    const list=find(flat,'listbox','Colors'),red=find(flat,'option','Red'),blue=find(flat,'option','Blue')
    assert.ok(list&&red&&blue)
    assert.equal(red.parentId,list.nodeId);assert.equal(blue.parentId,list.nodeId)
    assert.ok(find(flat,'combobox','Choose color'))
    await press('ArrowDown');await at(option('Blue'))
    await press('Enter');await combo('Color: Blue').waitFor();await at(combo('Color: Blue'))
    await hit(combo('Color: Blue'));await option('Blue').waitFor()
    const selected=find(await tree(),'option','Blue')
    assert.equal(property(selected,'selected'),true)
    await press('Escape');await at(combo('Color: Blue'))
    await hit(ctl('Use groups'));await ctl('Use flat').waitFor()
    await hit(combo('Color: Blue'))
    await ctl('Red').waitFor();await at(ctl('Red'))
    const grouped=await tree()
    for(const label of ['Warm','Cool']) assert.equal(find(grouped,'group',label),undefined)
    for(const label of ['Red','Blue']) assert.ok(find(grouped,'button',label))
    assert.equal(find(grouped,'listbox','Colors'),undefined)
    assert.equal(find(grouped,'combobox','Color: Blue'),undefined)
    assert.equal(find(grouped,'option','Blue'),undefined)
    await press('ArrowDown');await at(ctl('Blue'))
    await press('ArrowUp');await at(ctl('Red'))
    await press('Enter');await combo('Color: Red').waitFor();await at(combo('Color: Red'))
    await hit(combo('Color: Red'));await ctl('Red').waitFor()
    await press('Escape');await at(combo('Color: Red'))
    assert.deepEqual(errors,[])
    console.log('PASS',backend,width,lane,'flat options preserve popup/selection; grouped options retain action but lose listbox/group/option; ordinary selectable group omitted')
  }finally{await cdp.detach();await page.close()}
}
async function main(){
  await new Promise(r=>server.listen(0,'127.0.0.1',r))
  const b=await chromium.launch({executablePath:process.env.CHROME,headless:true,args:['--disable-background-networking','--no-first-run','--enable-gpu',...(process.platform==='darwin'?['--use-angle=metal']:[])]})
  try{
    console.log(b.version())
    for(const backend of ['Canvas 2D','WebGPU'])for(const lane of lanes){
      for(const width of [358,700])await replay(b,backend,width,lane)
    }
  }finally{await b.close()}
}
main().catch(e=>{console.error(e);process.exitCode=1}).finally(()=>server.close())
