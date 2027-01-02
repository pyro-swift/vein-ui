// Independent negatives against the candidate's actual decoder.
const assert=require('node:assert/strict')
const path=require('node:path')
const {pathToFileURL}=require('node:url')

;(async()=>{
  const {bindFieldPresentations:bind}=await import(pathToFileURL(path.resolve(process.argv[2],'candidate/window.js')))
  const controls=()=>[{id:7n,role:4,rect:[10,20,260,40]},{id:8n,role:4,rect:[30,50,260,40]}]
  // Role is sourced from the candidate ABI, not a duplicated handwritten constant.
  const {ROLE}=await import(pathToFileURL(path.resolve(process.argv[2],'candidate/abi.js')))
  const makeControls=()=>controls().map(c=>({...c,role:ROLE.textField}))
  const fonts={font:(face,size)=>{if(face!==16)throw Error('unknown face');return `400 ${size}px TestFace`}}
  function wire() {
    const buffer=new ArrayBuffer(96),d=new DataView(buffer)
    for(let i=0;i<2;i++){
      const p=i*48;d.setBigUint64(p,BigInt(7+i),true);d.setBigUint64(p+8,3n,true)
      d.setUint32(p+16,7,true);d.setUint32(p+20,16,true)
      d.setFloat32(p+24,13,true);d.setFloat32(p+28,10,true);d.setFloat32(p+32,4,true)
      d.setFloat32(p+36,10,true);d.setFloat32(p+40,4,true)
    }
    return d
  }
  const valid=makeControls()
  assert.equal(bind(wire().buffer,0,2,7,valid,fonts).size,2)
  assert.deepEqual(valid[0].presentation,{generation:3n,font:'400 13px TestFace',pad:[10,4,10,4],align:'left'})
  const other={id:20n,role:ROLE.button,rect:[0,0,10,10]}
  assert.doesNotThrow(()=>bind(wire().buffer,0,2,7,[...makeControls(),other,{...other}],fonts))
  assert.throws(()=>bind(wire().buffer,0,2,7,[...makeControls(),{...other,id:7n}],fonts))
  const bad=[
    ['missing',d=>{},1], ['duplicate',d=>d.setBigUint64(48,7n,true)],
    ['unknown',d=>d.setBigUint64(48,9n,true)], ['stale serial',d=>d.setUint32(64,6,true)],
    ['retired generation',d=>d.setBigUint64(56,2n,true)],['zero generation',d=>d.setBigUint64(56,0n,true)],
    ['nonfinite size',d=>d.setFloat32(72,NaN,true)],['nonfinite inset',d=>d.setFloat32(76,Infinity,true)],
    ['negative inset',d=>d.setFloat32(76,-1,true)],['excess inset',d=>d.setFloat32(76,260,true)],
    ['unsupported face',d=>d.setUint32(68,7,true)],['unregistered face',d=>d.setUint32(68,17,true)],
    ['unsupported alignment',d=>d.setUint32(92,3,true)]
  ]
  for(const [name,mutate,count=2] of bad){
    const d=wire(),cs=makeControls();mutate(d)
    assert.throws(()=>bind(d.buffer,0,count,7,cs,fonts,new Map([[8n,3n]])),name)
    assert(cs.every(c=>!c.presentation),name+' applied a partial frame')
  }
  console.log('field presentation decoder: 2 positive, '+(bad.length+1)+' fail-closed negatives')
})().catch(e=>{console.error(e);process.exitCode=1})
