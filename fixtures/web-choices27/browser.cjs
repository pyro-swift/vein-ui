const assert = require('node:assert/strict')
const fs = require('node:fs')
const http = require('node:http')
const path = require('node:path')
const { chromium } = require(process.env.PLAYWRIGHT_MODULE || 'playwright-core')
const root = path.resolve(process.argv[2])
const types = { js:'text/javascript', wasm:'application/wasm', html:'text/html', wgsl:'text/plain' }
const server = http.createServer((req, res) => {
  const name = new URL(req.url, 'http://localhost').pathname
  if (!/^\/(control|choices|legacy|compat|previous)\/(index\.html|surface\.wasm|ui\.wgsl|[a-z]+\.js)$/.test(name) ||
      !fs.existsSync(path.join(root, name))) return res.writeHead(404).end()
  res.setHeader('Content-Type', types[name.split('.').at(-1)])
  res.end(fs.readFileSync(path.join(root, name)))
})

async function run(browser, profile, lane, width) {
  const page = await browser.newPage({viewport:{width,height:600}})
  const errors = []
  page.on('pageerror', e => errors.push(e.message))
  page.setDefaultTimeout(4000)
  if (lane === 'Canvas 2D') await page.addInitScript(() => {
    if (navigator.gpu) navigator.gpu.requestAdapter = async () => null
  })
  try {
    await page.goto('http://127.0.0.1:' + server.address().port + '/' + profile + '/index.html')
    await page.waitForFunction(l => document.querySelector('#status').textContent.includes(l), lane)
    const field = page.locator('#access input').first()
    const plain = page.locator('#access input').nth(1)
    const blue = page.locator('[aria-label="Blue"]')
    const hide = page.locator('[aria-label="Hide"]')
    const amber = page.locator('[aria-label="Amber"]')
    const press = key => page.keyboard.press(key)
    const click = async el => {
      const r = await el.boundingBox()
      await page.mouse.click(r.x + r.width/2, r.y + r.height/2)
    }
    const arrow = (el, extra = {}) => el.evaluate((e, init) => {
      const event = new KeyboardEvent('keydown', {key:'ArrowDown',bubbles:true,cancelable:true,...init})
      e.dispatchEvent(event)
      return event.defaultPrevented
    },extra)
    await click(field)
    await page.keyboard.insertText('a')
    await amber.waitFor()
    assert.equal(await arrow(plain), false)
    if (profile !== 'choices') {
      assert.equal(await arrow(field), false)
      await press('ArrowDown')
      await press('Enter')
      assert.equal(await field.inputValue(), 'a')
      assert.equal(await blue.getAttribute('role'), null)
      assert.equal(await blue.getAttribute('aria-pressed'), 'false')
      assert.equal(await page.locator('[data-passive-list]').count(),0)
    } else {
      assert.equal(await field.getAttribute('role'), 'combobox')
      assert.equal(await amber.getAttribute('role'), 'option')
      assert.equal(await blue.getAttribute('aria-checked'), 'false')
      assert.equal(await blue.getAttribute('aria-pressed'), null)
      assert.equal(await blue.evaluate(e => document.querySelector('[aria-multiselectable=true]').getAttribute('aria-owns') === e.id), true)
      for (const mod of ['isComposing','shiftKey','metaKey','altKey','ctrlKey']) assert.equal(await arrow(field, {[mod]:true}), false)
      assert.equal(await arrow(field,{keyCode:229}),false)
      await press('ArrowDown')
      await page.waitForFunction(() => document.activeElement.getAttribute('aria-activedescendant') === document.querySelector('[aria-label=Amber]').id)
      assert.equal(await amber.getAttribute('aria-selected'), 'true')
      await press('ArrowUp')
      assert.equal(await field.getAttribute('aria-activedescendant'),null)
      await press('ArrowDown')
      await press('Enter')
      await amber.waitFor({state:'detached'})
      assert.equal(await field.inputValue(), 'Amber')
      assert.equal(await field.evaluate(e => e === document.activeElement),true)
      assert.equal(await arrow(field),false)
      assert.equal(await field.getAttribute('aria-controls'),null)
      assert.equal(await page.locator('[data-passive-list][aria-label="Query"]').count(),0)
      await press('Tab')
      assert.equal(await plain.evaluate(e => e === document.activeElement),true)
      assert.equal(await arrow(plain),false)
      await press('Tab')
      assert.equal(await blue.evaluate(e => e === document.activeElement),true)
      await press('Tab')
      assert.equal(await hide.evaluate(e => e === document.activeElement),true)
      const proxy = page.locator('[data-passive-list]')
      assert.equal(await proxy.evaluate(e => e.tagName === 'DIV' && !e.hasAttribute('tabindex')
        && getComputedStyle(e).pointerEvents === 'none'),true)
      await click(blue)
      await page.locator('[role=option][aria-checked=true]').waitFor()
      const session = await page.context().newCDPSession(page)
      const { nodes } = await session.send('Accessibility.getFullAXTree')
      const option = nodes.find(n => n.role.value === 'option' && n.name.value === 'Blue')
      assert.equal(option?.properties.find(p => p.name === 'checked')?.value.value, 'true')
      const parent = nodes.find(n => n.nodeId === option.parentId)
      assert.equal(parent.role.value, 'listbox')
      assert.equal(parent.properties.find(p => p.name === 'multiselectable')?.value.value, true)
      await session.detach()
      await click(blue)
      await page.locator('[role=option][aria-checked=false]').waitFor()
      await click(hide)
      await blue.waitFor({state:'detached'})
      assert.equal(await proxy.count(),0)
      assert.equal(await hide.getAttribute('role'), null)
      assert.equal(await hide.evaluate(e => e === document.activeElement),true)
    }
    if (profile === 'choices' && lane === 'Canvas 2D' && width === 358) await reuse(page)
    assert.deepEqual(errors, [])
    console.log(profile, lane, width, 'ok')
  } catch (err) {
    console.error(profile, lane, width, errors, await page.locator('#error,#status,#access').evaluateAll(ns => ns.map(n=>n.innerHTML)))
    throw err
  } finally {
    await page.close()
  }
}

// Same DOM objects across accepted role changes. This host-only test covers
// stale and malformed frames not emitted by the ordinary View witness.
async function reuse(page) {
  await page.evaluate(async () => {
    const { semantics } = await import('./host.js')
    const { ROLE, A11Y_FLAG, EV, CTRL_OVERLAY } = await import('./abi.js')
    const root = document.createElement('div')
    const overlay = document.createElement('div')
    document.body.append(root,overlay)
    const sent = []
    const sync = semantics(root, overlay, (...args) => sent.push(args), () => {})
    const field = { id:1n, role:ROLE.textField, flags:0, name:'Editor', value:'', rect:[0,0,100,24], choice:1, list:2 }
    const list = { id:2n, role:ROLE.button, flags:0, name:'List', rect:[0,24,100,24], choice:3, list:2 }
    const item = { id:3n, role:ROLE.button, flags:A11Y_FLAG.checked, name:'Row', rect:[0,24,100,24], choice:28, list:2 }
    const frame = (controls, focus=1n, modal=false) => sync({ring:true,focus,focusRev:0n,selection:[0,0],modal,controls},false)
    function check(ok, reason) { if (!ok) throw Error(reason) }
    const absent = (node, ...attrs) => attrs.every(a => !node.hasAttribute(a))
    try {
      frame([field,list,item])
      const [editor,box,row] = root.children
      editor.focus()
      const up = () => {
        sent.length = 0
        const event = new KeyboardEvent('keydown',{key:'ArrowUp',bubbles:true,cancelable:true})
        editor.dispatchEvent(event)
        return event.defaultPrevented
      }
      check(up() && sent.length === 1 && sent[0][0] === EV.key && sent[0][2] === 63232, 'Up routed once')
      frame([field,list,{...item,choice:4,flags:A11Y_FLAG.selected}])
      check(absent(editor,'aria-activedescendant') && absent(row,'aria-checked') && row.ariaSelected === 'true', 'checked to selected')
      frame([field,{...list,flags:A11Y_FLAG.disabled},item])
      check(!up(), 'disabled list')
      frame([{...field,flags:A11Y_FLAG.readOnly},list,item])
      check(!up(), 'read-only editor')
      frame([field,list,item],2n)
      editor.focus()
      check(!up(), 'DOM focus is not accepted focus')
      frame([field,{...list,choice:0,list:0},item])
      check(!up() && row === root.children[2] && box === root.children[1], 'inactive list')
      check(absent(editor,'role','aria-expanded','aria-controls','aria-activedescendant'), 'stale editor')
      check(absent(box,'role','id','aria-owns','aria-multiselectable'), 'stale list')
      check(absent(row,'role','id','aria-selected','aria-checked'), 'stale option')
      frame([field,{...list,role:ROLE.switch,choice:0,list:0},item])
      frame([field,list,item])
      check(absent(box,'aria-checked') && box.role === 'listbox', 'switch recycled as a list')
      frame([field,item])
      check(!up() && absent(editor,'aria-controls') && absent(row,'role'), 'no projected list owner')
      const passive = {...item,choice:4|8|32|64,parent:5n}
      frame([field,passive])
      const proxy = root.querySelector('[data-passive-list]')
      check(proxy && proxy.tagName === 'DIV' && !proxy.hasAttribute('tabindex'), 'passive owner')
      check(up(), 'same accepted field can navigate passive owner')
      frame([field,{...passive,choice:passive.choice|128,flags:A11Y_FLAG.disabled}])
      check(!up() && proxy.getAttribute('aria-disabled') === 'true', 'disabled passive owner')
      frame([field,passive])
      check(up() && !proxy.hasAttribute('aria-disabled'), 'enabled passive owner')
      frame([field,passive,{...passive,id:4n,parent:6n}])
      check(!up() && !root.querySelector('[data-passive-list]'), 'conflicting owners rejected')
      frame([field,passive])
      check(up(), 'ownership recovered')
      const recovered = root.querySelector('[data-passive-list]')
      const moved = {...passive,list:3}
      frame([{...field,list:3},moved])
      check(up() && recovered === root.querySelector('[data-passive-list]'), 'frame-local index change keeps identity')
      frame([field,passive])
      check(up(), 'restored frame-local index')
      frame([field,passive],3n)
      editor.focus()
      check(!up(), 'passive list cannot confer field focus')
      frame([field])
      check(!up() && !root.querySelector('[data-passive-list]') && absent(editor,'aria-controls'), 'last option removed')
      frame([field,{...passive,flags:CTRL_OVERLAY}])
      editor.focus()
      check(up() && overlay.querySelector('[data-passive-list]'), 'overlay owner uses overlay host')
      frame([field,{...passive,flags:CTRL_OVERLAY},{...passive,id:4n}])
      check(!up() && !overlay.querySelector('[data-passive-list]') && !root.querySelector('[data-passive-list]'), 'mixed host bands rejected')
      frame([field,{...passive,flags:CTRL_OVERLAY}],3n,true)
      check(!up() && overlay.querySelector('[data-passive-list]'), 'modal blocks base editor')
      frame([field],1n)
      check(!overlay.querySelector('[data-passive-list]'), 'overlay owner removed')
    } finally {
      sync.destroy()
      root.remove()
      overlay.remove()
    }
  })
}

async function main() {
  for (const target of ['control','previous']) assert.deepEqual(fs.readFileSync(path.join(root,target,'surface.wasm')),fs.readFileSync(path.join(root,'choices/surface.wasm')))
  assert.deepEqual(fs.readFileSync(path.join(root,'compat/surface.wasm')),fs.readFileSync(path.join(root,'legacy/surface.wasm')))
  await new Promise(resolve => server.listen(0,'127.0.0.1',resolve))
  const browser = await chromium.launch({executablePath:process.env.CHROME,headless:true,args:['--disable-background-networking','--no-first-run','--enable-gpu', ...(process.platform === 'darwin' ? ['--use-angle=metal'] : [])]})
  try {
    console.log(browser.version())
    for (const lane of ['Canvas 2D','WebGPU']) for (const width of [358,700]) {
      for (const profile of ['legacy','control','compat','previous','choices']) await run(browser,profile,lane,width)
    }
  } finally {
    await browser.close()
  }
}
main().catch(e=>{ console.error(e);process.exitCode=1 }).finally(()=>server.close())
