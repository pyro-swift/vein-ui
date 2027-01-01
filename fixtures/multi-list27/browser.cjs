const assert = require('node:assert/strict')
const fs = require('node:fs')
const crypto = require('node:crypto')
const http = require('node:http')
const path = require('node:path')
const {chromium}=require(process.env.PLAYWRIGHT_MODULE || 'playwright-core')
const root=path.resolve(process.argv[2])
const dir=path.join(root,'web')
const sums=fs.readFileSync(dir+'.sha256','utf8')
for(const file of fs.readdirSync(dir)){
    const digest=crypto.createHash('sha256').update(fs.readFileSync(path.join(dir,file))).digest('hex')
    assert.ok(sums.split('\n').includes(digest+'  '+file),file)
}
const types={js:'text/javascript',wasm:'application/wasm',html:'text/html',wgsl:'text/plain'}
const server=http.createServer((req,res)=>{
    const url=new URL(req.url,'http://localhost')
    const file=url.pathname.slice(1)||'index.html'
    if(!/^[a-zA-Z0-9_.-]+$/.test(file))return res.writeHead(404).end()
    fs.readFile(path.join(dir,file),(err,data)=>{
        if(err)return res.writeHead(404).end()
        res.writeHead(200,{'Content-Type':types[file.split('.').pop()]});res.end(data)
    })
})
async function replay(browser,backend,width){
    const page=await browser.newPage({viewport:{width,height:400},reducedMotion:'reduce'})
    const cdp=await page.context().newCDPSession(page)
    const errors=[]
    page.on('pageerror',e=>errors.push(e.message))
    page.setDefaultTimeout(5000)
    const origin='http://127.0.0.1:'+server.address().port
    await page.route(u=>u.origin!==origin,r=>r.abort())
    if(backend==='Canvas 2D')await page.addInitScript(()=>Object.defineProperty(navigator,'gpu',{value:undefined}))
    const ctl=name=>page.getByLabel(name,{exact:true})
    const at=async name=>assert.equal(await ctl(name).evaluate(el=>el===document.activeElement),true,name)
    const settle=()=>page.evaluate(()=>new Promise(r=>requestAnimationFrame(()=>requestAnimationFrame(r))))
    const hit=async name=>{const box=await ctl(name).boundingBox();assert.ok(box);await page.mouse.click(box.x+box.width/2,box.y+box.height/2);await settle()}
    const inspect=async (first,second,focus)=>{
        const rows=await Promise.all(['Amber','Blue'].map(async name=>ctl(name).evaluate(el=>({id:el.id,role:el.getAttribute('role'),checked:el.getAttribute('aria-checked'),selected:el.getAttribute('aria-selected')}))))
        assert.ok(rows.every(c=>c.role==='option' && c.id && c.selected===null))
        assert.deepEqual(rows.map(c=>c.checked),[String(first),String(second)])
        // The passive owner is a sibling of its options, referenced by aria-owns.
        const lists=await page.getByRole('listbox').evaluateAll(es=>es.map(e=>({id:e.id,owns:e.getAttribute('aria-owns'),multiple:e.getAttribute('aria-multiselectable'),label:e.getAttribute('aria-label'),focusable:e.tabIndex})))
        const multi=lists.find(l=>l.owns?.split(' ').includes(rows[0].id))
        assert.ok(multi);assert.equal(multi.multiple,'true');assert.equal(multi.focusable,-1)
        assert.deepEqual(multi.owns.split(' '),rows.map(c=>c.id))
        assert.equal(multi.label,null,'current host has no independent passive list name')
        const single=lists.find(l=>l.id!==multi.id)
        assert.ok(single);assert.equal(single.multiple,'false')
        const {nodes}=await cdp.send('Accessibility.getFullAXTree')
        const tree=nodes.filter(n=>!n.ignored)
        const prop=(n,key)=>n.properties?.find(p=>p.name===key)?.value.value
        const axList=tree.find(n=>n.role?.value==='listbox' && prop(n,'multiselectable')===true)
        assert.ok(axList);assert.equal(axList.name?.value??'','')
        for(const [name,wanted] of [['Amber',first],['Blue',second]]){
            const ax=tree.find(n=>n.role?.value==='option' && n.name?.value===name)
            assert.ok(ax)
            assert.equal(prop(ax,'checked'),String(wanted))
            assert.notEqual(prop(ax,'selected'),true,'checked choice must not be reported selected because of current focus')
            if(name===focus)assert.equal(prop(ax,'focused'),true)
        }
    }
    try{
        await page.goto(origin+'/')
        await page.locator('#status').filter({hasText:backend}).waitFor({state:'attached'})
        await ctl('Amber').waitFor()
        await ctl('Amber').focus();await settle();await at('Amber')
        await inspect(false,false,'Amber')
        await page.keyboard.press('Enter');await settle();await inspect(true,false,'Amber')
        await page.keyboard.press('ArrowDown');await settle();await at('Blue');await inspect(true,false,'Blue')
        await page.keyboard.press('Enter');await settle();await inspect(true,true,'Blue')
        await page.keyboard.press('ArrowUp');await settle();await at('Amber');await inspect(true,true,'Amber')
        await page.keyboard.press('Space');await settle();await inspect(false,true,'Amber')
        await hit('Rename colors');await inspect(false,true)
        await hit('Hide colors')
        await ctl('Amber').waitFor({state:'detached'})
        assert.equal(await page.getByRole('listbox').count(),1)
        assert.equal(await page.getByRole('option',{name:'Single choice',selected:true}).count(),1)
        assert.deepEqual(errors,[])
        console.log('PASS',backend,width,'two independent checked options, focus does not select, passive list label absent as expected')
    }finally{await cdp.detach();await page.close()}
}
async function main(){
    await new Promise(r=>server.listen(0,'127.0.0.1',r))
    const browser=await chromium.launch({executablePath:process.env.CHROME,headless:true,args:['--disable-background-networking','--no-first-run','--enable-gpu',...(process.platform==='darwin'?['--use-angle=metal']:[])]})
    try{
        console.log(browser.version())
        for(const backend of ['Canvas 2D','WebGPU'])for(const width of [358,700])await replay(browser,backend,width)
    }finally{await browser.close()}
}
main().catch(e=>{console.error(e);process.exitCode=1}).finally(()=>server.close())
