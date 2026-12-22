from cut import *
from PIL import ImageDraw, ImageFont
import subprocess, shutil, os
CWN,CHN,AX,AY=104,144,52,134
def load(n):
    a=native(n+'.png'); fg=~green(a); lab,m=nd.label(fg,np.ones((3,3))); s=nd.sum(fg,lab,range(1,m+1)); big=[i+1 for i,v in enumerate(s) if v>600]; print(n,len(big),'figures')
    keep=np.isin(lab,big); mx=np.maximum(a[...,0],a[...,2]); sp=keep&(a[...,1]>mx); a[sp,1]=mx[sp]
    rgba=np.dstack([a,keep*255]).astype('uint8'); Image.fromarray(rgba).save(n+'_native.png')
    cen=[(int(c[0]//134),c[1],b) for c,b in zip(nd.center_of_mass(keep,lab,big),big)]; cen.sort(); out=[]
    rows=[np.where(np.isin(lab,[b for r,x,b in cen if r==R][:5]))[0].max() for R in (0,1)]
    pad=np.zeros((a.shape[0]+2*CHN,a.shape[1]+2*CWN,4),np.uint8); pad[CHN:-CHN,CWN:-CWN]=rgba
    L=np.zeros(pad.shape[:2],int); L[CHN:-CHN,CWN:-CWN]=lab
    for r,x,b in cen:
        ys,xs=np.where(lab==b); hx=xs[ys<ys.min()+26]; cx=int(round((hx.min()+hx.max())/2)); y0=rows[r]-AY+CHN; x0=cx-AX+CWN
        c=pad[y0:y0+CHN,x0:x0+CWN].copy(); c[L[y0:y0+CHN,x0:x0+CWN]!=b]=0; out.append(c)
    return out
M,F=load('male'),load('female')
for k in range(14):
    a,b=M[k][...,3]>0,F[k][...,3]>0; hd=lambda m:np.where(m)[0].min(); ft=lambda m:np.where(m)[0].max()
    lo=np.arange(CHN)[:,None]>AY-30; print(k,'head dy',hd(a)-hd(b),'foot dy',ft(a)-ft(b),'lower-leg overlap %.2f'%((a&b&lo).sum()/(a|b)[lo[:,0]].sum()),end=' | ')
print()
H=np.load('parts.npz')['hair']
def haired(B,k):
    o=B[k].copy(); j=[0,1,2,3,4,5,0,6,7,8,9,10,11,6][k]; h=H[j]; m=h[...,3]>0
    # line the hair's head up with this body's head
    dy=np.where(o[...,3]>0)[0].min()-np.where(H[j][...,3]>0)[0].min()-3
    h=np.roll(h,dy+0,0); m=h[...,3]>0
    edge=nd.binary_dilation(m,np.ones((3,3)))&~m&(np.arange(CHN)[:,None]<np.where(m)[0].min()+18)&(o[...,:3].sum(-1)<200); o[edge,3]=0; o[m]=h[m]; return o
if __name__=='__main__':
    Z=3; W=Image.new('RGB',(7*84*Z,4*128*Z),(92,66,52))
    for r,(B,o) in enumerate(((M,0),(M,7),(F,0),(F,7))):
        for k in range(7):
            im=Image.fromarray(B[o+k]).crop((10,16,94,144)).resize((84*Z,128*Z),0); W.paste(im,(k*84*Z,r*128*Z),im)
    W.save('both_bodies.png')
    W=Image.new('RGB',(4*84*5,128*5),(92,66,52))
    for i,(B,k) in enumerate(((M,0),(M,7),(F,0),(F,7))):
        im=Image.fromarray(haired(B,k)).crop((10,16,94,144)).resize((84*5,128*5),0); W.paste(im,(i*84*5,0),im)
    W.save('hair_check.png')
