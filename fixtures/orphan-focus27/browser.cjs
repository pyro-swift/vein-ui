const assert=require('node:assert/strict')
const path=require('node:path')
const {chromium}=require(process.env.PLAYWRIGHT_MODULE||'playwright-core')
const root=path.resolve(process.argv[2])
const backends=['Canvas 2D','WebGPU']

async function replay(browser,backend,profile,which) {
    const site=path.join(root,profile)
    const p=await browser.newPage({viewport:{width:400,height:240},deviceScaleFactor:1,reducedMotion:'reduce'})
    p.setDefaultTimeout(5000)
    try {
        await p.route('**/*',route=>{
            const u=new URL(route.request().url())
            if(u.origin!=='http://127.0.0.1')return route.abort()
            if(u.pathname==='/')return route.fulfill({path:path.join(site,'index.html')})
            if(!/^\/[\w-]+\.(js|wasm|wgsl)$/.test(u.pathname))return route.abort()
            return route.fulfill({path:path.join(site,u.pathname)})
        })
        await p.addInitScript(backend=>{if(backend==='Canvas 2D'&&navigator.gpu)navigator.gpu.requestAdapter=async()=>null},backend)
        await p.goto('http://127.0.0.1/')
        await p.evaluate(async()=>{await ready})
        assert.equal(await p.locator('#status').textContent(),'Blood / Wasm / '+backend)
        const state=()=>p.evaluate(()=>states.at(-1))
        const ctl=label=>p.getByLabel(label,{exact:true})
        const at=async focus=>p.waitForFunction(k=>(states.at(-1)&15)===k,focus)
        const focus=async (label,id)=>{await ctl(label).focus();await at(id)}
        const click=async label=>{
            const r=await ctl(label).boundingBox()
            assert.ok(r)
            await p.mouse.click(r.x+r.width/2,r.y+r.height/2)
        }
        const resize=async (w,exists)=>{
            await p.setViewportSize({width:w,height:240})
            await p.waitForFunction(exists=>['Open','Action','Descendant'].every(n=>
                !!document.querySelector('[aria-label="'+n+'"]')===exists),exists)
        }
        const [label,code]=which
        const candidate=profile==='candidate'
        await focus(label,code)
        await resize(200,false)
        const hidden=await state()
        assert.ok(await ctl('Keep').count())
        if(code===3) assert.equal(hidden&15,3)
        else if(candidate) assert.equal(hidden&15,0)
        await resize(400,true)
        const restored=await state()
        if(code===3) assert.equal(restored&15,3)
        else if(candidate) assert.equal(restored&15,0)
        await p.keyboard.press('Enter')
        if(code===3) await p.waitForFunction(()=>(states.at(-1)>>12&15)===1)
        const entered=await state()
        if(candidate&&code!==3) {
            assert.equal((entered>>4)&255,0)
            await focus(label,code)
            await p.keyboard.press('Enter')
            const shift=code===1?4:8
            await p.waitForFunction(shift=>(states.at(-1)>>shift&15)===1,shift)
        }
        console.log(profile,backend,label,'hidden',hidden,'restored',restored,'Enter',entered,'final',await state())
        if(code===1) {
            // Genuine browser events through the owned popup host.
            await focus('Descendant',2)
            await p.keyboard.press('Escape')
            await p.waitForFunction(()=>!document.querySelector('[aria-label=Action]'))
            await at(4)
            assert.equal((await state())>>16,1)
            await click('Open')
            await at(1)
            assert.ok(await ctl('Action').count())
        }
    } finally {await p.close()}
}
async function main(){
    const b=await chromium.launch({executablePath:process.env.CHROME,headless:true,args:['--disable-background-networking','--no-first-run','--enable-gpu','--use-angle=metal']})
    try{
        console.log(b.version())
        for(const backend of backends)for(const profile of ['parent','candidate'])
            for(const which of [['Action',1],['Descendant',2],['Keep',3]])await replay(b,backend,profile,which)
    } finally{await b.close()}
}
main().catch(e=>{console.error(e);process.exitCode=1})
