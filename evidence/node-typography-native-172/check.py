import re
from pathlib import Path
from PIL import Image
here = Path(__file__).resolve().parent
for tag, s, fs in [('1-1',1,1.0),('2-1.25',2,1.25)]:
    im=Image.open(here/f'ink-{tag}.png').convert('RGBA')
    assert im.size==(400*s,480*s)
    assert im.getpixel((0,0))==(0,0,0,255)
    runs=[]
    stdout=(here/f'native-{tag}.stdout').read_text()
    assert f'width={400*s} height={480*s} backing={float(s)} font_scale={fs} physical_display=0' in stdout
    for line in stdout.splitlines():
        if not line.startswith('RUN '):continue
        r={k:float(v) for k,v in re.findall(r'(\w+)=([-\d.]+)',line)}
        i=int(r['i'])
        assert i==len(runs) and r['size']==[12,13,22,28,22,22,22,22][i]*fs
        assert r['face']==[0,0,0,0,0,0,4,3][i] and r['align']==[0,0,0,0,1,2,0,0][i]
        assert r['bytes']==(12 if i==7 else 7)
        x,y,w,h=(r[k]*s for k in ('x','y','w','h'))
        coords=[(a,b) for b in range(max(0,int(y-4*s)),min(im.height,int(y+h+4*s)))
                for a in range(im.width) if min(im.getpixel((a,b))[:3])>80]
        assert coords
        l=min(a for a,b in coords);rr=max(a for a,b in coords)+1
        t=min(b for a,b in coords);bb=max(b for a,b in coords)+1
        expected=x+(w-r['advance']*s)*r['align']/2
        assert l>=x and rr<=x+w and t>=y and bb<=y+h
        # Glyph bearings may differ from advance. Do not require identical bounding boxes.
        assert abs(l-expected)<=4*s and abs(rr-expected-r['advance']*s)<=4*s
        runs.append((l,t,rr,bb,len(coords)))
        print(f'{tag} row={i} box={l},{t},{rr},{bb} ink={rr-l}x{bb-t} pixels={len(coords)}')
    assert len(runs)==8
    widths=[x[2]-x[0] for x in runs]
    assert widths[0]<widths[1]<widths[2]<widths[3]
    assert widths[2]==widths[4]==widths[5]
    assert runs[2][0]<runs[4][0]<runs[5][0]
    # Latin visual presence is scoped. Row seven was manually inspected: missing-glyph boxes.
    print(f'{tag} LATIN_GEOMETRY_PASS CJK_GLYPH_NEGATIVE physical_display=0')
