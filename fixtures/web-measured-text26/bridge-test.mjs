// Run against the exact, staged Web host. No browser or native install needed.
import assert from 'node:assert/strict'
import { resolve } from 'node:path'
import { pathToFileURL } from 'node:url'
const host = resolve(process.argv[2], 'pkg/ui/web/js')
const { createTextBridge, validateTextImports, openWindow } = await import(pathToFileURL(resolve(host, 'window.js')))
const { textFont } = await import(pathToFileURL(resolve(host, 'render.js')))
const bridge = createTextBridge()
const { env } = bridge
const entries = Object.keys(env).map(name => ({ module: 'env', kind: 'function', name }))
validateTextImports([], env)
validateTextImports(entries, env)
for (const invalid of [entries.slice(0, 1), [entries[0], entries[0]], [{ ...entries[0], name: 'constructor' }, entries[1]], [{ ...entries[0], module: 'wasi' }, entries[1]], [{ ...entries[0], kind: 'memory' }, entries[1]]]) {
  assert.throws(() => validateTextImports(invalid, env), /Unexpected imports/)
}
// A real Wasm module whose only import is also its start function. An invalid
// pair must be rejected before even attempting instantiation/start.
const name = [...new TextEncoder().encode('blood_web_measure_text_v1')]
const invalidStart = new Uint8Array([
  0, 97, 115, 109, 1, 0, 0, 0, // Wasm v1
  1, 4, 1, 0x60, 0, 0, // () -> ()
  2, name.length + 8, 1, 3, 101, 110, 118, name.length, ...name, 0, 0, // env import
  8, 1, 0, // start at imported function index 0
])
assert(WebAssembly.validate(invalidStart))
let started = 0
await WebAssembly.instantiate(invalidStart, { env: { blood_web_measure_text_v1() { started++ } } })
assert.equal(started, 1) // positive control
const instantiate = WebAssembly.instantiate
let attempts = 0
try {
  WebAssembly.instantiate = (...args) => { attempts++; return instantiate(...args) }
  await assert.rejects(openWindow(invalidStart, 100, 100, false), /Unexpected imports/)
  assert.equal(attempts, 0)
} finally { WebAssembly.instantiate = instantiate }
assert.equal(Object.getPrototypeOf(env), null)
const measure = env.blood_web_measure_text_v1
const metrics = env.blood_web_font_metrics_v1
assert.throws(() => measure(0, 1, 13, 0n), /Invalid text measure span/)
const memory = new WebAssembly.Memory({ initial: 1 })
bridge.bind(memory)
let ctx, calls = 0, lastText
globalThis.document = { createElement(tag) {
  assert.equal(tag, 'canvas')
  return { getContext(kind) {
    assert.equal(kind, '2d')
    calls++
    ctx = { font: '', measureText(text) {
      lastText = text
      return { width: text === '\u200d' ? 0 : text.length * 2, fontBoundingBoxAscent: 13, fontBoundingBoxDescent: 4, actualBoundingBoxAscent: 9 }
    } }
    return ctx
  } }
} }
const put = (s, offset = 32) => new TextEncoder().encodeInto(s, new Uint8Array(memory.buffer, offset)).written
const message = '中文日本語 العربية café'
const len = put(message)
assert.equal(measure(32, len, 13.22, 2n), message.length * 2)
assert.equal(lastText, message)
assert.equal(ctx.font, textFont(2, Math.round(13.22 * 64) / 64))
assert.equal(metrics(13.22, 2n, 128, 4), 4n)
assert.deepEqual([...new Float32Array(memory.buffer, 128, 4)], [13, 4, 0, 9])
assert.equal(calls, 1)
assert.throws(() => measure(-1, 8, 13, 0n), /Invalid text measure span/)
assert.throws(() => measure(65532, 8, 13, 0n), /Invalid text measure span/)
assert.throws(() => measure(32, len, NaN, 0n), /Unsupported web font/)
assert.throws(() => measure(32, len, 13, 16n), /Unsupported web font/)
assert.throws(() => measure(32, len, 13, 512n), /Unsupported web font/)
assert.throws(() => metrics(13, 0n, 127, 4), /Invalid metrics span/)
assert.throws(() => metrics(13, 0n, 65528, 4), /Invalid text measure span/)
assert.throws(() => metrics(13, 0n, 128, 3), /Invalid metrics span/)
new Uint8Array(memory.buffer)[32] = 0xff
assert.throws(() => measure(32, 1, 13, 0n), /Invalid UTF-8/)
assert.throws(() => measure(32, put('\u200d'), 13, 0n), /Unsupported browser text advance/)
memory.grow(1)
const long = '界'.repeat(4096)
assert.equal(measure(65536, put(long, 65536), 14, 0n), long.length * 2)
assert.equal(lastText, long)
console.log('PASS exact import pair/legacy before start, UTF-8, metrics, bounds, memory growth, unsupported zero advance')
