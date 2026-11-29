# Découpe la planche de sprites de Gaël en bandes à fond transparent.
from PIL import Image; import numpy as np
SRC=np.array(Image.open('art_src/atlas.png').convert('RGBA')).astype(np.float32)
RGB=SRC[...,:3]
FR=128  # taille d'une vignette de sortie

def bgmask(c):
    mx=c.max(2); mn=c.min(2)
    return (mn>200)&((mx-mn)<38)

def flood(bg):
    reach=np.zeros_like(bg)
    reach[0,:]=bg[0,:];reach[-1,:]=bg[-1,:];reach[:,0]=bg[:,0];reach[:,-1]=bg[:,-1]
    while True:
        n=reach.copy()
        n[1:]|=reach[:-1];n[:-1]|=reach[1:];n[:,1:]|=reach[:,:-1];n[:,:-1]|=reach[:,1:]
        n&=bg
        if (n==reach).all(): return reach
        reach=n

def cut(cx,cy,half):
    x0,y0=int(cx-half),int(cy-half)
    c=RGB[y0:y0+2*half,x0:x0+2*half].copy()
    bg=flood(bgmask(c))
    a=np.full(bg.shape,255.0); a[bg]=0
    # bord adouci : pixels clairs touchant le fond -> alpha selon leur clarté
    near=np.zeros_like(bg); near[1:]|=bg[:-1];near[:-1]|=bg[1:];near[:,1:]|=bg[:,:-1];near[:,:-1]|=bg[:,1:]
    edge=near&~bg
    light=c.min(2)
    a[edge]=np.clip((255-light[edge])*2.2,60,255)
    out=np.dstack([c,a]).astype(np.uint8)
    return Image.fromarray(out,'RGBA')

def strip(name,centers,half,rows=None):
    """centers: liste de lignes, chaque ligne liste de (cx,cy)"""
    rows_=centers
    sheet=Image.new('RGBA',(FR*len(rows_[0]),FR*len(rows_)))
    for j,row in enumerate(rows_):
        for i,(cx,cy) in enumerate(row):
            im=cut(cx,cy,half).resize((FR,FR),Image.LANCZOS)
            sheet.paste(im,(i*FR,j*FR))
    sheet.save(f'art_out/{name}.png'); return sheet

def mid(r): return (r[0]+r[1])/2
grid=lambda cols,rows:[[(mid(c),mid(r)) for c in cols] for r in rows]
strip('miner_blue',grid([(97,163),(195,261),(288,358),(383,455)],[(45,133),(141,231),(239,332),(341,439)]),49)
strip('beetle',grid([(582,674),(692,782),(798,890),(903,994)],[(49,126),(152,216),(249,314),(344,427)]),49)
strip('butterfly',grid([(1113,1203),(1215,1308),(1323,1416),(1427,1519)],[(49,119),(146,218),(246,318),(345,421)]),49)
strip('crystal',grid([(12,81),(95,167),(176,251),(260,333)],[(516,592)]),44)
strip('rock',grid([(370,445),(453,528),(535,609),(617,692)],[(518,594)]),42)
strip('dirt',grid([(724,809),(821,907),(917,992),(1004,1095)],[(516,598)]),47)
strip('support',grid([(1135,1223),(1234,1322),(1333,1424),(1435,1526)],[(520,596)]),48)
strip('dynamite',grid([(19,86),(104,170),(190,257),(275,342)],[(673,761)]),46)
strip('explosion',grid([(391,433),(465,528),(550,627),(635,724),(729,817),(823,901),(914,979),(1002,1061)],[(671,763)]),47)
strip('extraction',grid([(1108,1204),(1216,1311),(1323,1419),(1431,1525)],[(676,766)]),50)

# Bord : 2 px transparents (traits de cadre de la planche)
import glob
for f in glob.glob('art_out/*.png'):
    im=np.array(Image.open(f)); h,w=im.shape[:2]
    for y in range(0,h,FR):
        for x in range(0,w,FR):
            im[y:y+2,x:x+FR,3]=0; im[y+FR-2:y+FR,x:x+FR,3]=0
            im[y:y+FR,x:x+2,3]=0; im[y:y+FR,x+FR-2:x+FR,3]=0
    Image.fromarray(im).save(f)

# Mineurs : recoloration des parties bleues (casque, salopette) vers les couleurs des joueurs.
import colorsys
def recolor(src,dst,hue,sat_k,val_fn):
    im=np.array(Image.open(src)).astype(np.float32)/255
    r,g,b,a=im[...,0],im[...,1],im[...,2],im[...,3]
    mx=im[...,:3].max(2); mn=im[...,:3].min(2); d=mx-mn+1e-6
    h=np.where(mx==r,((g-b)/d)%6,np.where(mx==g,(b-r)/d+2,(r-g)/d+4))*60
    s=np.where(mx>0,d/(mx+1e-6),0); v=mx
    # masque doux autour du bleu (195°–250°), saturé
    w=np.clip((1-np.abs(h-215)/48)*2.5,0,1)*np.clip((s-0.12)/0.12,0,1)
    nh=np.full_like(h,hue)/360; ns=np.clip(s*sat_k,0,1); nv=val_fn(v)
    # HSV -> RGB vectorisé
    i=np.floor(nh*6)%6; f=nh*6-np.floor(nh*6)
    p=nv*(1-ns); q=nv*(1-f*ns); t=nv*(1-(1-f)*ns)
    sel=[(i==k) for k in range(6)]
    R=np.select(sel,[nv,q,p,p,t,nv]); G=np.select(sel,[t,nv,nv,q,p,p]); B=np.select(sel,[p,p,t,nv,nv,q])
    out=im.copy()
    for k,C in enumerate([R,G,B]): out[...,k]=im[...,k]*(1-w)+C*w
    Image.fromarray((np.clip(out,0,1)*255).astype(np.uint8)).save(dst)
recolor('art_out/miner_blue.png','art_out/miner_red.png',4,1.15,lambda v:np.clip(0.12+v*1.2,0,1))
recolor('art_out/miner_green.png' if False else 'art_out/miner_blue.png','art_out/miner_green.png',112,0.95,lambda v:np.clip(0.05+v*1.0,0,1))
recolor('art_out/miner_blue.png','art_out/miner_yellow.png',44,1.15,lambda v:np.clip(0.5+v*0.75,0,1))
