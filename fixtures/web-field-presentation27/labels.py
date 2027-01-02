from pathlib import Path
from PIL import Image
import sys
root=Path(sys.argv[1])
for backend in ('Canvas 2D','WebGPU'):
    for phase in range(9):
        paths=[root/f'{lane}-{backend}-{dpr}-{phase}.png' for lane,dpr in [('parent',1),('candidate',1),('candidate',2)]]
        # DPR2 is explicitly resampled by Playwright screenshot scale=css;
        # compare geometry, not pixel-identical antialiasing against DPR1.
        def pixels(path,x,y):
            im=Image.open(path).convert('RGB').crop((x,y,x+260,y+40))
            coords=[(i%260,i//260,r,g,b) for i,(r,g,b) in enumerate(im.getdata()) if r>128 and b>128 and g<40]
            assert coords
            bounds=(min(a[0] for a in coords),max(a[0] for a in coords),min(a[1] for a in coords),max(a[1] for a in coords))
            return coords,bounds
        for x,y in [(8,84)]+([] if phase==7 else [(28,192)]):
            parent,cb,dpr2=[pixels(path,x,y) for path in paths]
            assert parent==cb
            assert all(abs(a-b)<=2 for a,b in zip(cb[1],dpr2[1]))
        print(backend,phase,'adjacent label ink matches parent exactly at 1x; 2x bounds agree within 2 px')
