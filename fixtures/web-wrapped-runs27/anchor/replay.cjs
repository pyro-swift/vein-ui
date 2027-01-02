const assert=require('node:assert/strict')
const path=require('node:path')

module.exports=async function replay(page,root,lane,backend,readInk) {
  const go=page.getByRole('button',{name:'Go',exact:true})
  const box=await go.boundingBox()
  assert.deepEqual(box,{x:0,y:0,width:80,height:24})
  const heights=[]
  for(const [i,text] of ['First\nSecond','W'.repeat(25)].entries()) {
    await page.mouse.move(40,12)
    await page.mouse.down()
    // Let the pressed frame paint the old body before tracking the release.
    await page.evaluate(()=>new Promise(r=>requestAnimationFrame(()=>requestAnimationFrame(r))))
    await page.evaluate(()=>{window.trace=[]})
    await page.mouse.up()
    await page.waitForFunction(phase=>Math.floor(window.accepted/1000000)===phase,i+1)
    const height=await page.evaluate(()=>window.accepted%1000000/1024)
    heights.push(height)
    assert.deepEqual(await go.boundingBox(),box)
    const ink=await readInk(page,{path:path.join(root,lane+'-'+backend+'-'+i+'.png')})
    const bands=Object.entries(ink['#ff00ff']??{}).map(([y,x])=>[+y,...x])
    assert(bands.length&&bands.every(([y,l,r])=>y>=32&&y<32+height&&l>=8&&r<=232))
    const rows=await page.evaluate(()=>trace.filter(r=>r.color==='#ff00ff'))
    const lines=[...new Map(rows.map(r=>[JSON.stringify(r),r])).values()].sort((a,b)=>a.top-b.top)
    const spans=lines.map(r=>r.text)
    assert(lines.every(r=>r.font.includes('BloodFace')))
    const pixels=lines.map(row=>bands.filter(([y])=>y>=row.top-1&&y<row.bottom+1))
    const rights=pixels.map(line=>Math.max(...line.map(b=>b[2])))
    console.log(lane,backend,JSON.stringify({height,spans,rights,requested:lines.map(r=>r.right)}))
    if(lane==='parent'){
      assert.deepEqual(spans,[text])
      assert(bands.at(-1)[0]-bands[0][0]<14)
      if(i)assert(lines[0].right>232&&rights[0]>=230&&rights[0]<=232)
    }else{
      assert.deepEqual(spans,i?['W'.repeat(16),'W'.repeat(9)]:['First','Second'])
      assert(lines[0].bottom<lines[1].top)
      // A paint call alone cannot prove that the clip retained the last glyph.
      for(const [k,line] of lines.entries()){
        assert(line.left>=7.99&&line.right<=232.01)
        assert(pixels[k].length>=6&&Math.abs(rights[k]-line.right)<=2)
      }
    }
  }
  return heights
}
