// The shared registered-face measurement/paint contract must refuse missing
// browser ink metrics rather than treating an unsupported bearing as zero.
import assert from 'node:assert/strict'
import {resolve} from 'node:path'
import {pathToFileURL} from 'node:url'
const {registeredTextExtent} = await import(pathToFileURL(resolve(process.argv[2], 'pkg/ui/web/js/render.js')))
const initial = {width:20, actualBoundingBoxLeft:-1, actualBoundingBoxRight:19, actualBoundingBoxAscent:12, actualBoundingBoxDescent:2, fontBoundingBoxAscent:13, fontBoundingBoxDescent:3}
const ctx = metrics => ({measureText: () => metrics})
assert.deepEqual(registeredTextExtent(ctx(initial),'x'),{width:20,left:0,right:0,baselineOffset:5})
assert.deepEqual(registeredTextExtent(ctx({...initial,width:20.25,actualBoundingBoxLeft:0.25,actualBoundingBoxRight:21}),'j'),{width:22,left:1,right:0.75,baselineOffset:5})
for(const key of ['width','actualBoundingBoxLeft','actualBoundingBoxRight','actualBoundingBoxAscent','actualBoundingBoxDescent','fontBoundingBoxAscent','fontBoundingBoxDescent']) {
  for(const invalid of [undefined, NaN, Infinity, -Infinity]) {
    assert.throws(() => registeredTextExtent(ctx({...initial,[key]:invalid}),'x'), /Invalid registered font ink extent/)
  }
}
assert.throws(() => registeredTextExtent(ctx({...initial,width:-1}),'x'), /Invalid registered font ink extent/)
assert.throws(() => registeredTextExtent(ctx({...initial,fontBoundingBoxAscent:0}),'x'), /Invalid registered font ink extent/)
assert.throws(() => registeredTextExtent(ctx({...initial,fontBoundingBoxDescent:-1}),'x'), /Invalid registered font ink extent/)
const signed=ctx({...initial,actualBoundingBoxAscent:-1,actualBoundingBoxDescent:0})
assert.equal(registeredTextExtent(signed,'x').baselineOffset,5)
assert.equal(signed.textBaseline,'alphabetic')
console.log('PASS registered ink rejects missing/nonfinite metrics, preserves negative bearings and allocated ink')
