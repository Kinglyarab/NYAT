# cut head/back items (one drawing per view) off the pink sheets; coordinates are the 104x144 body canvas
from cut import *
import io,contextlib
with contextlib.redirect_stdout(io.StringIO()):
    from bodies import M,F
from pixelize import *
SH={'hairM':(M,['hair_m1','hair_m2','hair_m3','hair_m4','hair_m5','hair_m6','hair_m7']),'hairF':(F,['hair_f1','hair_f2','hair_f3','hair_f4','hair_f5','hair_f6','hair_f7']),
 'rigid1':(M,['hair_m8','hair_f8','hat_wizard','hat_beanie','hat_cap','hat_bucket','glasses_round']),'rigid2':(M,['glasses_star','back_pack','back_wings','back_cape'])}
IT={}
for sh,(B,names) in SH.items():
    a=native(sh+'.png'); g=green(a); fg=~g; r,gg,b=a[...,0],a[...,1],a[...,2]; mn=np.minimum(r,b)
    pink=fg&(mn>gg*1.75+14)&(abs(r-b)<np.maximum(r,b)*.38)
    q=1.5 if sh in('rigid1','rigid2') else 1.4
    gx=np.arange(480)[None]//(480/7); gl=((gx==6) if sh=='rigid1' else (gx==0) if sh=='rigid2' else (gx<0))*np.ones((a.shape[0],1),bool)
    for _ in range(3): pink|=(~gl.astype(bool))&fg&(mn>gg*q+6)&(abs(r-b)<np.maximum(r,b)*.45)&nd.binary_dilation(pink)
    X=np.arange(480)[None]*np.ones((a.shape[0],1)); it=fg&~pink
    l,n=nd.label(it,np.ones((3,3))); cm=nd.center_of_mass(it,l,range(1,n+1)); sz=nd.sum(it,l,range(1,n+1))
    for c,nm in enumerate(names):
        out=[]
        for row in (0,1):
            body=B[7*row]; m=body[...,3]>0; ys,xs=np.where(m); y0=(row+1)*134-8-(ys.max()+1-ys.min()); x0=int((c+.5)*480/7)-(xs.max()+1-xs.min())//2
            ids=[i+1 for i,(y,x) in enumerate(cm) if sz[i]>(3 if 'glasses' in nm else 12) and int(x//(480/7))==c and int(min(y,267)//134)==row]
            mm=np.isin(l,ids); f=np.zeros((144,104,4),np.uint8); oy,ox=ys.min()-y0,xs.min()-x0
            # small registration check: the pink body must sit where we put it
            best=min(((np.abs(np.roll(pink,(-dy,-dx),(0,1))[y0:y0+ys.max()-ys.min()+1,x0:x0+xs.max()-xs.min()+1].astype(int)-m[ys.min():ys.max()+1,xs.min():xs.max()+1])[45:]).sum(),abs(dy)+abs(dx),dy,dx) for dy in range(-3,4) for dx in range(-3,4))
            yy,xx=np.where(mm); Y=yy+oy-best[2]; Xx=xx+ox-best[3]; k=(Y>=0)&(Y<144)&(Xx>=0)&(Xx<104); f[Y[k],Xx[k],:3]=a[yy[k],xx[k]]; f[Y[k],Xx[k],3]=255; out.append(f if 'glasses' in nm or 'bucket' in nm else despill(f))
        IT[nm]=pixelize(out,k=16 if 'hair' in nm else 20,merge=4.5,contrast=1.15,outline='glasses' not in nm)[0]
np.savez('rigid.npz',**{k:np.stack(v) for k,v in IT.items()})
FB=np.load('final_bodies.npz')
def wear(sex,view,**w):
    o=FB[sex][7*view].copy(); base=o.copy(); I=lambda n:IT[n][view].copy()
    back=w.get('back'); hair=w.get('hair'); hat=w.get('hat'); gl=w.get('glasses')
    if hair:
        h=I(hair); hm=h[...,3]>0
        if hat:
            t=I(hat); tm=t[...,3]>0
            for x in range(104):
                y=np.where(tm[:,x])[0]
                if len(y): h[:y.max(),x]=0
            cols=np.where(tm.any(0))[0]; low=np.where(tm)[0].max(); h[:low-6,:cols.min()]=0; h[:low-6,cols.max():]=0; hm=h[...,3]>0
        near=nd.binary_dilation(hm,np.ones((3,3)),2)&~hm&(np.arange(144)[:,None]<48); out=o[...,3]>0; edge=out&~nd.binary_erosion(out,border_value=0); o[near&edge]=0; o[hm]=h[hm]
    if gl: g=I(gl); m=g[...,3]>0; o[m]=g[m]
    if back: g=I(back); m=g[...,3]>0; o[m]=g[m]
    if hat:
        t=I(hat); m=t[...,3]>0
        for x in range(104):
            y=np.where(m[:,x])[0]
            if len(y): o[:y.min(),x]=0
        o[m]=t[m]
    return o
if __name__=='__main__':
    Q=3; W=Image.new('RGB',(9*96*Q,4*126*Q),(92,66,52)); cell=0
    def put(im,c,r): i=Image.fromarray(im).crop((4,8,100,134)).resize((96*Q,126*Q),0); W.paste(i,(c*96*Q,r*126*Q),i)
    for i in range(8): put(wear('male',0,hair='hair_m%d'%(i+1)),i,0); put(wear('female',0,hair='hair_f%d'%(i+1)),i,1)
    put(wear('male',1,hair='hair_m1'),8,0); put(wear('female',1,hair='hair_f5'),8,1)
    ex=[('male',dict(hair='hair_m1',hat='hat_wizard')),('female',dict(hair='hair_f4',hat='hat_beanie')),('male',dict(hair='hair_m2',hat='hat_cap')),('female',dict(hair='hair_f1',hat='hat_bucket')),('male',dict(hair='hair_m8',glasses='glasses_round')),('female',dict(hair='hair_f2',glasses='glasses_star')),('male',dict(hair='hair_m5',back='back_pack')),('female',dict(hair='hair_f6',back='back_wings')),('male',dict(hair='hair_m4',back='back_cape'))]
    for i,(s,w) in enumerate(ex): put(wear(s,0,**w),i,2); put(wear(s,1,**w),i,3)
    W.save('lineup.png')
