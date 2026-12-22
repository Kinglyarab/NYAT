# Pixel pass: every body and item goes through this once, all frames together, so shading
# falls into clear steps like the approved concept art and never flickers between frames.
import numpy as np
from scipy import ndimage as nd
from scipy.cluster.vq import kmeans2
def lab(c):
    c=c/255.; c=np.where(c>.04045,((c+.055)/1.055)**2.4,c/12.92)
    x=c@np.array([[.4124,.2126,.0193],[.3576,.7152,.1192],[.1805,.0722,.9505]])/np.array([.9505,1,1.089])
    f=np.where(x>.008856,np.cbrt(x),7.787*x+16/116); return np.stack([116*f[...,1]-16,500*(f[...,0]-f[...,1]),200*(f[...,1]-f[...,2])],-1)
INK=np.array([24,14,26])
def despill(f):
    f=f.copy(); m=f[...,3]>0; c=f[...,:3].astype(int); edge=m&~nd.binary_erosion(m,np.ones((3,3)),2,border_value=0)
    bad=edge&(c[...,1]>=c[...,0]-6)&(c[...,1]>c[...,2]+6); ok=m&~bad
    d,ix=nd.distance_transform_edt(~ok,return_indices=True); f[bad,:3]=f[ix[0],ix[1]][bad][:,:3]; dk=bad&((c@np.array([.3,.59,.11]))<85); f[dk,:3]=INK; return f
def pixelize(frames,k=22,contrast=1.22,merge=7.5,outline=True):
    F=[f.copy() for f in frames]; A=np.concatenate([f[f[...,3]>0][:,:3] for f in F]).astype(float)
    Lb=lab(A); u,cnt=np.unique((A//6).astype(int),axis=0,return_counts=True)
    rng=np.random.default_rng(1); pick=Lb[rng.choice(len(Lb),min(len(Lb),12000),False)]
    # seed by farthest points so small accents (eyes, buckles) keep their own colour
    seeds=[np.median(pick,0)]; d=((pick-seeds[0])**2).sum(1)
    for _ in range(k-1):
        i=np.argmax(d*(0.35+rng.random(len(d))*.65)) if len(seeds)%2 else rng.choice(len(d),p=d/d.sum()); seeds.append(pick[i]); d=np.minimum(d,((pick-pick[i])**2).sum(1))
    C,_=kmeans2(pick,np.array(seeds),iter=25,minit='matrix')
    idx=((Lb[:,None]-C[None])**2).sum(-1).argmin(1); pal=np.array([A[idx==i].mean(0) if (idx==i).any() else [0,0,0] for i in range(k)]); n=np.bincount(idx,minlength=k)
    # merge steps too close to see
    PL=lab(pal); mp=np.arange(k)
    for i in np.argsort(n):
        o=[j for j in range(k) if j!=i and mp[j]==j and n[j]>=n[i]]
        if not o: continue
        dd=np.sqrt(((PL[o]-PL[i])**2).sum(1))
        if dd.min()<merge: mp[i]=o[int(dd.argmin())]
    for i in range(k):
        while mp[mp[i]]!=mp[i]: mp[i]=mp[mp[i]]
    # push light and dark steps apart around the middle, warm lights, cool shadows
    P=pal.copy(); L=P@[.3,.59,.11]; mid=min(118,np.average(L,weights=np.maximum(n,1))); P=P+((L-mid)*(contrast-1))[:,None]; P[L<90]*=np.array([.97,.94,1.03]); P[L>165]*=np.array([1.02,1.0,.97]); P=np.clip(P,0,255)
    P[L<24 if mid<95 else L<34]=INK
    out=[]
    for f in F:
        m=f[...,3]>0
        if not m.any(): out.append(f); continue
        ix=np.full(m.shape,-1); ix[m]=mp[((lab(f[m][:,:3].astype(float))[:,None]-C[None])**2).sum(-1).argmin(1)]
        # lone specks inside a flat area join it (unless they stand out on purpose)
        for y,x in zip(*np.where(m)):
            nb=ix[max(0,y-1):y+2,max(0,x-1):x+2].ravel(); nb=nb[nb>=0]
            if (nb==ix[y,x]).sum()==1 and len(nb)>=7:
                v,c=np.unique(nb,return_counts=True); j=v[c.argmax()]
                if np.sqrt(((PL[j]-PL[ix[y,x]])**2).sum())<17: ix[y,x]=j
        o=f.copy(); o[m,:3]=P[ix[m]].astype(np.uint8)
        if outline:
            e=m&~nd.binary_erosion(m,border_value=0); dk=(f[...,:3].astype(float)@[.3,.59,.11])<78
            o[e&dk,:3]=INK
        out.append(o)
    return out,len(set(mp.tolist()))
