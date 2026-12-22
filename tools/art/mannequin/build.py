from cut import *
B=np.array(Image.open('body_native.png')).astype(int); BM=B[...,3]>0
CW,RH=80,134
def cells(): return [(r,c) for r in range(2) for c in range(6)]
# assign every body pixel to a frame, so figures that cross a cell line stay whole
lab,n=nd.label(BM,np.ones((3,3))); cen=nd.center_of_mass(BM,lab,range(1,n+1))
fig=np.zeros(BM.shape,int)-1
for i,(y,x) in enumerate(cen): fig[lab==i+1]=int(y//RH)*6+min(5,int(np.searchsorted(np.array([ (cc)*79.0 for cc in range(1,6)]),x)))
print(sorted(set(fig[fig>=0])))
top={};bot={};cx={}
for k in range(12):
    ys,xs=np.where(fig==k); top[k]=ys.min(); bot[k]=ys.max(); hx=xs[ys<ys.min()+26]; cx[k]=int(round((hx.min()+hx.max())/2))
def frame_of(fg):
    d,ix=nd.distance_transform_edt(~BM,return_indices=True); return np.where(fg,fig[ix[0],ix[1]],-1)
def split(path,rule):
    a=native(path); g=green(a); fg=~g; l2,m=nd.label(fg,np.ones((3,3))); s=nd.sum(fg,l2,range(1,m+1)); fg=np.isin(l2,[i+1 for i,v in enumerate(s) if v>60])
    r,gg,b=a[...,0],a[...,1],a[...,2]; L=a@[.3,.59,.11]
    pink=fg&(np.minimum(r,b)>gg*1.75+14)&(abs(r-b)<np.maximum(r,b)*.38)
    F=frame_of(fg)
    tint=(np.minimum(r,b)>gg*1.18+5)&(abs(r-b)<np.maximum(r,b)*.5)
    if 'B' not in path:
        for _ in range(3): pink|=fg&tint&nd.binary_dilation(pink)
    else:
        for _ in range(2): pink|=fg&tint&nd.binary_dilation(pink)&(np.minimum(r,b)>gg*1.5+8)
    Y=np.mgrid[0:a.shape[0],0:1][0]; ty=np.array([top.get(k,0) for k in range(12)]+[0])[F]; ry=Y-ty
    dark=fg&~pink&(L<42)
    C=np.zeros(fg.shape,int); names=rule(C,fg&~pink&~dark,r,gg,b,L,ry)
    seed=C>0; d,ix=nd.distance_transform_edt(~seed,return_indices=True)
    near=C[ix[0],ix[1]]; C=np.where(seed,C,np.where((fg&~pink)&(d<5),near,0))
    u=fg&~BM; print(path,'pink outside body px/frame: %.1f'%((pink&~BM).sum()/12),'| max offset check',end=' ')
    # drift: best shift of pink onto the body
    best=[]
    for k in range(12):
        p=pink&(F==k); e=[]
        for dy in range(-3,4):
            for dx in range(-3,4): e.append(((np.roll(p,(dy,dx),(0,1))&~BM).sum(),abs(dy)+abs(dx),dy,dx))
        best.append(min(e)[2:])
    print(best)
    out={}
    for i,nm in names.items():
        m=(C==i); l3,q=nd.label(m,np.ones((3,3))); z=nd.sum(m,l3,range(1,q+1)); m=np.isin(l3,[j+1 for j,v in enumerate(z) if v>14]); x=a.copy(); sp=m&(x[...,1]>np.maximum(r,b)+0)&(x[...,1]>x[...,0]*1.3)&(x[...,1]>x[...,2]*1.3); x[sp,1]=np.maximum(r,b)[sp]
        if nm: out[nm]=(np.dstack([x,m*255]).astype('uint8'),F,best)
    return out
def rA(C,m,r,g,b,L,ry):
    brown=m&(r>b*1.35)&(r>g*1.12); cream=m&(L>120)&(r>b)&(ry<78); teal=m&(g>r*1.25)&(g>=b*.92); navy=m&(b>g*1.0)&(L<95)&~teal
    C[brown&~cream&(ry<31)]=1; C[(cream|teal)&(ry>18)]=2; C[brown&~cream&(ry>=31)&(ry<=69)]=2; C[m&~cream&(ry>69)&(r>b*1.2)]=3; C[navy&(ry>64)&(C!=2)]=4; C[m&(ry>27)&(ry<=64)&(C==0)]=2
    C[m&(ry>70)&(C==0)&~navy]=3
    return {1:'hair',2:'top_tunic',3:'shoes_boots',4:None}
def rB(C,m,r,g,b,L,ry):
    C[m&(ry<26)]=1; C[m&(ry>44)]=2; return {1:'hat_wizard',2:'bottom_trousers'}
def rC(C,m,r,g,b,L,ry):
    C[m&(ry<=74)]=1; C[m&(ry>74)]=2; return {1:'top_plate',2:'shoes_greaves'}
P={}
for f,r in (('advA.png',rA),('B.png',rB),('C.png',rC)): P.update(split(f,r))
CWN,CHN=104,144; AX,AY=52,134
def cell(img,F,k,shift=(0,0)):
    a=img.copy(); a[...,3]=np.where(F==k,a[...,3],0); a=np.roll(a,shift,(0,1))
    # x: head centre; y: row ground line
    gy=max(bot[j] for j in range(k//6*6,k//6*6+5)); o=np.zeros((CHN,CWN,4),np.uint8)
    pad=np.zeros((a.shape[0]+2*CHN,a.shape[1]+2*CWN,4),np.uint8); pad[CHN:-CHN,CWN:-CWN]=a
    y0=gy-AY+CHN; x0=cx[k]-AX+CWN; return pad[y0:y0+CHN,x0:x0+CWN]
FB=np.where(BM,fig,-1)
S={'body':[cell(B.astype('uint8'),FB,k) for k in range(12)]}
for n,(im,F,bs) in P.items(): S[n]=[cell(im,F,k,bs[k]) for k in range(12)]
np.savez('parts.npz',**{k:np.stack(v) for k,v in S.items()})
def dress(k,hair=None,hat=None,top=None,bottom=None,shoes=None):
    b=S['body'][k].copy(); q=lambda n:S[n][k].copy() if n else np.zeros_like(b)
    ha,ht,tp,bt,sh=map(q,(hair,hat,top,bottom,shoes)); A=lambda x:x[...,3]>0
    grow=lambda m,n:nd.binary_dilation(m,np.ones((1,3)),n)
    if shoes:                                     # boots swallow trouser legs and bare feet
        m=grow(A(sh),2); bt[m&~A(sh)&(np.arange(CHN)[:,None]>np.where(A(sh))[0].min()+3),3]=0
        b[nd.binary_dilation(A(sh),np.ones((3,3)),2)&~A(sh)&(np.arange(CHN)[:,None]>108),3]=0
    if hat:                                       # hats hide the hair under them
        for x in range(CWN):
            y=np.where(A(ht)[:,x])[0]
            if len(y): ha[:y.max(),x,3]=0; b[:y.min(),x,3]=0
        xs=np.where(A(ht).any(0))[0]; y=np.where(A(ht))[0]
    if hair:                                      # hair replaces the bald outline
        b[(nd.binary_dilation(A(ha),np.ones((3,3)),1))&~A(ha)&(np.arange(CHN)[:,None]<44+0*1)&(b[...,:3].sum(-1)<130),3]=0
    lum=b[...,:3].astype(int); grey=(abs(lum[...,0]-lum[...,2])<34)&(lum.sum(-1)>150)&A(b)      # tank top + shorts
    o=b
    for l in (bt,sh,tp,ha,ht): m=A(l); o[m]=l[m]
    # any underwear still peeking through a seam takes the colour of the nearest cloth
    cov=np.zeros(A(b).shape,bool)
    for l in (bt,sh,tp): cov|=A(l)
    yy=np.arange(CHN)[:,None]; pk=grey&~cov&~A(ha)&~A(ht)&(yy>50)
    d,ix=nd.distance_transform_edt(~cov,return_indices=True); m=pk&(d<4) if (top and bottom) else np.zeros_like(pk)
    o[m]=o[ix[0],ix[1]][m]*np.array([1,1,1,1],np.uint8)
    # bare skin between trouser leg and boot
    if bottom and shoes:
        cl=A(bt)|A(sh); gap=nd.binary_closing(cl,np.ones((7,1)))&~cl&~A(tp)&(yy>95)&A(o); d,ix=nd.distance_transform_edt(~A(bt),return_indices=True); g2=gap&(d<7); o[g2]=bt[ix[0],ix[1]][g2]
    return o
