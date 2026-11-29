# Tuiles et variantes : magma (planche dédiée), cristaux (5 sortes), murs, fond, caisses.
from PIL import Image, ImageDraw, ImageFilter; import numpy as np, math, random
FR=128
exec(open('art_cut.py').read().split('# Bord')[0].split('def strip')[0].replace("SRC=","_SRC=").replace("RGB=SRC","RGB=_SRC") if False else "")
# --- magma : 16 vignettes 4x4 ---
M=Image.open('art_src/magma.png').convert('RGB'); W=M.width/4
sheet=Image.new('RGBA',(FR*16,FR))
for k in range(16):
    x=(k%4)*W; y=(k//4)*W; inset=9
    t=M.crop((int(x+inset),int(y+inset),int(x+W-inset),int(y+W-inset))).resize((FR,FR),Image.LANCZOS)
    sheet.paste(t,(k*FR,0))
sheet.save('art_out/magma.png')

# --- cristaux ---
def hsv_shift(im,hue,sat_k=1.0,val_add=0.0):
    a=np.array(im).astype(np.float32)/255
    r,g,b=a[...,0],a[...,1],a[...,2]
    mx=a[...,:3].max(2); mn=a[...,:3].min(2); d=mx-mn+1e-6
    h=np.where(mx==r,((g-b)/d)%6,np.where(mx==g,(b-r)/d+2,(r-g)/d+4))*60
    s=np.where(mx>0,d/(mx+1e-6),0)
    w=np.clip((1-np.abs(h-200)/60)*2,0,1)*np.clip(s/0.08,0,1)
    nh=hue/360; ns=np.clip(s*sat_k,0,1); nv=np.clip(mx+val_add*(1-mx),0,1)
    i=np.floor(np.full_like(h,nh)*6)%6; f=nh*6-math.floor(nh*6)
    p=nv*(1-ns); q=nv*(1-f*ns); t=nv*(1-(1-f)*ns)
    sel=[(i==k) for k in range(6)]
    R=np.select(sel,[nv,q,p,p,t,nv]); G=np.select(sel,[t,nv,nv,q,p,p]); B=np.select(sel,[p,p,t,nv,nv,q])
    out=a.copy()
    for k,C in enumerate([R,G,B]): out[...,k]=a[...,k]*(1-w)+C*w
    return Image.fromarray((np.clip(out,0,1)*255).astype(np.uint8),'RGBA')
C=Image.open('art_out/crystal.png')
def frame(im,k): return im.crop((k*FR,0,k*FR+FR,FR))
def compose(parts):
    """parts: liste (image, échelle_x, échelle_y, cx, bas) en fractions de FR"""
    c=Image.new('RGBA',(FR,FR))
    for im,sx,sy,cx,bottom in parts:
        j=im.resize((max(1,int(FR*sx)),max(1,int(FR*sy))),Image.LANCZOS)
        c.alpha_composite(j,(int(cx*FR-j.width/2),int(bottom*FR-j.height)))
    return c
KINDS=[ # nom, teinte, forme
 ('sapphire',None,lambda f:compose([(f,1,1,.5,1)])),
 ('emerald',135,lambda f:compose([(f,1.05,.78,.5,.95)])),
 ('amethyst',280,lambda f:compose([(f,.72,1.05,.5,1.0)])),
 ('ruby',356,lambda f:compose([(f,.62,.72,.32,.92),(f,.62,.72,.68,.92)])),
 ('sun',46,lambda f:compose([(f,.55,.6,.27,.95),(f,.55,.6,.73,.95),(f,.6,.66,.5,.72)])),
]
for name,hue,shape in KINDS:
    s=Image.new('RGBA',(FR*4,FR))
    for k in range(4):
        f=frame(C,k)
        if hue is not None: f=hsv_shift(f,hue,1.1 if name!='sun' else 1.2,0.15 if name=='sun' else 0)
        s.paste(shape(f),(k*FR,0))
    s.save(f'art_out/crystal_{name}.png')

# --- bruit périodique (tuiles raccordables) ---
def pnoise(n,seed,octaves=((2,1.0),(4,.5),(8,.25),(16,.12))):
    rng=np.random.default_rng(seed); y,x=np.mgrid[0:n,0:n]/n*2*math.pi; v=np.zeros((n,n))
    for f,amp in octaves:
        for _ in range(3):
            a,b=rng.integers(-f,f+1,2); ph=rng.random()*6.28
            v+=amp*np.sin(a*x+b*y+ph)
    v=(v-v.min())/(v.max()-v.min()); return v

# --- fond de grotte (case vide) ---
n=pnoise(FR,7)
base=np.array([38,24,30]); hi=np.array([62,40,46])
bg=base[None,None,:]*(1-n[...,None])+hi[None,None,:]*n[...,None]
Image.fromarray(np.dstack([bg,np.full((FR,FR),255)]).astype(np.uint8)).save('art_out/cave_bg.png')

# --- mur : blocs de pierre bleu-gris, contour sombre ---
def wall(cracked):
    im=Image.new('RGBA',(FR,FR),(34,36,46,255)); d=ImageDraw.Draw(im)
    rng=random.Random(3)
    rows=[(0,64,[(-32,32),(32,96),(96,160)]),(64,128,[(0,64),(64,128)])]
    nz=pnoise(FR,11)
    for y0,y1,blocks in rows:
        for x0,x1 in blocks:
            c=(108,116,132) if not cracked else (118,112,110)
            d.rounded_rectangle((x0+3,y0+3,x1-3,y1-3),radius=12,fill=c,outline=(28,30,40),width=3)
            d.rounded_rectangle((x0+8,y0+7,x1-10,y0+16),radius=5,fill=tuple(min(255,v+38) for v in c))
            d.rounded_rectangle((x0+6,y1-14,x1-6,y1-6),radius=5,fill=tuple(v-30 for v in c))
    a=np.array(im).astype(float); a[...,:3]*= (0.88+0.24*nz)[...,None]
    im=Image.fromarray(np.clip(a,0,255).astype(np.uint8))
    if cracked:
        d=ImageDraw.Draw(im)
        pts=[(20,8),(44,40),(36,62),(70,78),(84,104),(110,122)]
        d.line(pts,fill=(20,16,18),width=6,joint='curve'); d.line([(44,40),(70,30),(92,40)],fill=(20,16,18),width=4)
        d.line([(70,78),(50,100)],fill=(20,16,18),width=4)
        d.line([(p[0]+2,p[1]+2) for p in pts],fill=(170,150,140),width=2)
    return im
wall(False).save('art_out/wall.png'); wall(True).save('art_out/wall_cracked.png')

# --- caisses à ramasser ---
def crate(icon):
    im=Image.new('RGBA',(FR,FR)); d=ImageDraw.Draw(im)
    d.rounded_rectangle((14,22,114,118),radius=10,fill=(150,92,44),outline=(60,34,14),width=5)
    for yy in (52,84): d.line((18,yy,110,yy),fill=(108,64,28),width=4)
    d.rounded_rectangle((20,26,108,34),radius=4,fill=(196,134,74))
    ic=icon.resize((78,78),Image.LANCZOS); im.alpha_composite(ic,(25,26))
    return im
crate(frame(Image.open('art_out/support.png'),0)).save('art_out/crate_support.png')
crate(frame(Image.open('art_out/dynamite.png'),0)).save('art_out/crate_dynamite.png')

# --- logo (planche générale, en bas à droite) ---
A=np.array(Image.open('art_src/atlas.png').convert('RGBA')).astype(np.float32)
c=A[795:1008,1135:1532,:3].copy()
mx=c.max(2); mn=c.min(2); bg=(mn>185)&((mx-mn)<40)
reach=np.zeros_like(bg); reach[0,:]=bg[0,:];reach[-1,:]=bg[-1,:];reach[:,0]=bg[:,0];reach[:,-1]=bg[:,-1]
while True:
    n=reach.copy(); n[1:]|=reach[:-1];n[:-1]|=reach[1:];n[:,1:]|=reach[:,:-1];n[:,:-1]|=reach[:,1:]; n&=bg
    if (n==reach).all(): break
    reach=n
a=np.full(bg.shape,255.0); a[reach]=0
near=np.zeros_like(reach); near[1:]|=reach[:-1];near[:-1]|=reach[1:];near[:,1:]|=reach[:,:-1];near[:,:-1]|=reach[:,1:]
edge=near&~reach; a[edge]=np.clip((255-mn[edge])*2.2,60,255)
Image.fromarray(np.dstack([c,a]).astype(np.uint8)).resize((794,426),Image.LANCZOS).save('art_out/logo.png')
