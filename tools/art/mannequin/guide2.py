import numpy as np
from PIL import Image
from math import sin,cos,radians as rad
W,H=480,268
COL={'body':(200,200,210),'head':(235,190,150),'L':(70,130,255),'R':(255,140,40),'nose':(255,40,40)}
def pose(name):
    P=dict(hl=0,kl=4,hr=0,kr=4,al=0,el=10,ar=0,er=10,sit=False)
    if name=='cA': P.update(hl=27,kl=4,hr=-24,kr=22,al=-26,el=12,ar=24,er=22)
    if name=='pA': P.update(hl=-2,kl=4,hr=20,kr=58,al=-4,el=12,ar=6,er=14)
    if name=='cB': P.update(hr=27,kr=4,hl=-24,kl=22,ar=-26,er=12,al=24,el=22)
    if name=='pB': P.update(hr=-2,kr=4,hl=20,kl=58,ar=-4,er=12,al=6,el=14)
    if name=='sit': P.update(hl=78,kl=80,hr=78,kr=80,al=22,el=38,ar=22,er=38)
    if name=='fish': P.update(hl=9,kl=6,hr=-9,kr=6,al=34,el=52,ar=22,er=66)
    return P
FEM=False
def balls(name):
    P=pose(name); out=[]; f=.88 if FEM else 1.0; sw=11.2 if FEM else 12.5
    def seg(a,b,r0,r1,c,n=26):
        a,b=np.array(a,float),np.array(b,float)
        for t in np.linspace(0,1,n): out.append((*(a+(b-a)*t),r0+(r1-r0)*t,c))
    hip=44
    for side,s in (('L',1),('R',-1)):
        h,k=P['h'+side.lower()],P['k'+side.lower()]
        p0=(0,6*s,hip); p1=(21*sin(rad(h)),6.5*s,hip-21*cos(rad(h)))
        q=h-k; p2=(p1[0]+18*sin(rad(q)),6.5*s,p1[2]-18*cos(rad(q)))
        seg(p0,p1,6.6 if FEM else 6.4,5.2*f,side); seg(p1,p2,5*f,3.8*f,side)
        t=rad(q*0.55); seg(p2,(p2[0]+8*cos(t),p2[1]+.8*s,p2[2]+8*sin(t)-1.2),3.6,3.0,side,12)
        a,e=P['a'+side.lower()],P['e'+side.lower()]
        s0=(0,sw*s,67); s1=(16*sin(rad(a)),(13.8 if FEM else 15)*s,67-16*cos(rad(a))); q=a+e
        s2=(s1[0]+13*sin(rad(q)),15*s,s1[2]-13*cos(rad(q)))
        seg(s0,s1,4.6*f,3.9*f,side); seg(s1,s2,3.7*f,3.2*f,side); out.append((s2[0]+2*sin(rad(q)),s2[1],s2[2]-3,4.2,side))
    if name=='fish':                      # both hands meet on the rod grip, in front of the belly
        out=[o for o in out if not (o[4] in 'LR' and o[2]>48-0 and False)]
    for y in np.linspace(-7,7,9):
        if FEM: seg((0,y*1.08,45),(0,y*.72,56),6.2,5.2,'body',10); seg((0,y*.72,56),(0,y*1.08,66),5.2,5.8,'body',10)
        else: seg((0,y,46),(0,y*1.25,66),6.2,6.4,'body',14)
    seg((0,0,68),(1,0,78),4,4,'head',8)
    out.append((1,0,89.5,14.3,'head')); out.append((14.5,0,85,2.2,'nose'))
    lo=min(z-r for x,y,z,r,c in out)
    return [(x,y,z-lo,r,c) for x,y,z,r,c in out]
def draw(img,name,view,cx,gy):
    back=view=='back'
    zb=np.full(img.shape[:2],-1e9); Y,X=np.mgrid[0:img.shape[0],0:img.shape[1]]
    # heading: right + toward camera (front) or right + away (back)
    fr,ft=.7071,(-.7071 if back else .7071)
    lr,lt=(-ft*-1, -fr) if False else (ft,-fr)      # character's left = heading turned 90 deg ccw seen from above
    for x,y,z,r,c in balls(name):
        sx=cx+x*fr+y*lr; tw=x*ft+y*lt; sy=gy-z*.985+tw*.42
        d2=((X-sx)**2+(Y-sy)**2)/r**2; m=d2<1
        dep=tw+np.sqrt(np.clip(1-d2,0,1))*r+z*.3; m&=dep>zb
        nx,ny=(X-sx)/r,(Y-sy)/r; sh=np.clip(.78-.28*nx-.3*ny,.45,1.1)
        img[m]=np.clip(np.array(COL[c])*sh[m][:,None],0,255); zb[m]=dep[m]
FR=['idle','cA','pA','cB','pB','sit','fish']
def sheet(path):
    a=np.zeros((H,W,3)); a[:]=(0,255,0)
    for r,v in enumerate(('front','back')):
        for i,f in enumerate(FR): draw(a,f,v,34+68*i,(r+1)*134-16)
    Image.fromarray(a.astype('uint8')).resize((1440,804),0).save(path)
if __name__=='__main__':
    sheet('guide_m.png'); FEM=True; sheet('guide_f.png')
