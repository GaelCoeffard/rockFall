# Planches supplémentaires de Gaël : golem (4 directions x 4), gemmes (4 couleurs x 4), fond 16 x 16 cases.
from PIL import Image; import numpy as np
FR=128
def sheet(src, cols, rows, out_rows, pad=0.06):
    im=np.array(Image.open(src).convert('RGBA'))
    im[...,3]=np.where(im[...,3]<24,0,im[...,3])
    H,W=im.shape[:2]; cw=W/cols; ch=H/rows
    # boîte commune à toutes les vignettes (alignement des animations)
    x0=y0=10**9; x1=y1=0
    for j in range(rows):
        for i in range(cols):
            a=im[int(j*ch):int((j+1)*ch),int(i*cw):int((i+1)*cw),3]
            ys,xs=np.nonzero(a>40)
            x0=min(x0,xs.min()); x1=max(x1,xs.max()); y0=min(y0,ys.min()); y1=max(y1,ys.max())
    side=max(x1-x0,y1-y0)*(1+pad); cx=(x0+x1)/2; cy=(y0+y1)/2
    outs={}
    for j in range(rows):
        frames=Image.new('RGBA',(FR*cols,FR))
        for i in range(cols):
            ox=i*cw+cx-side/2; oy=j*ch+cy-side/2
            f=Image.fromarray(im).crop((int(ox),int(oy),int(ox+side),int(oy+side))).resize((FR,FR),Image.LANCZOS)
            frames.paste(f,(i*FR,0))
        outs[j]=frames
    return outs
g=sheet('art_src/golem.png',4,4,None)
golem=Image.new('RGBA',(FR*4,FR*4))
for j in range(4): golem.paste(g[j],(0,j*FR))
golem.save('art_out/golem.png')
gm=sheet('art_src/gemmes.png',4,4,None)
for j,name in enumerate(['ruby','emerald','sun','amethyst']):
    gm[j].save(f'art_out/crystal_{name}.png')
# fond : gardé tel quel (16 x 16 cases), raccordable
Image.open('art_src/fond.png').convert('RGB').save('art_out/cave_bg_16.png')
