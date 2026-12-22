from glb import *
import io,contextlib
from pixelize import *
S=6
def shot(g,t,view,scale,root,ay=131,elev=9):
    yaw=.6 if view==0 else np.pi-.72
    r,d,n=render(g,t,yaw,scale,elev=elev,S=S,ay=ay,root=root); H,W=d.shape; m=d>-1e8
    l=np.array([-.1,.5,.86]); l/=np.linalg.norm(l); li=(n@l); skin=(r[...,0]>r[...,1]*1.18)&(r[...,1]>r[...,2]*1.02)&(r[...,0]>170); band=np.where(li>.42,1.03,np.where(li>.05,.86,.68)); band=np.where(skin,np.maximum(band,.86),band); c=np.clip(r*band[...,None],0,255); cool=(li<=.02)&m; c[cool]=c[cool]*[.93,.97,1.12]
    B=lambda a:a.reshape(H//S,S,W//S,S,*a.shape[2:]).swapaxes(1,2).reshape(H//S,W//S,S*S,*a.shape[2:])
    mb,cb,db=B(m),B(c),B(np.where(m,d,np.nan)); cov=mb.mean(-1)>.45; out=np.zeros((H//S,W//S,4),np.uint8); dep=np.full(cov.shape,np.nan)
    for y,x in zip(*np.where(cov)):
        q=cb[y,x][mb[y,x]]; L=q@[.3,.59,.11]; med=np.median(L); k=q[np.abs(L-med)<=22]; k=k if len(k) else q
        # thin dark or bright features (eyes, buckles, seams) win their pixel if they fill a third of it
        dk=q[L<med-45]; br=q[L>med+55]
        if len(dk)>len(q)*.36: k=dk
        elif len(br)>len(q)*.36: k=br
        out[y,x,:3]=np.median(k,0); out[y,x,3]=255; dep[y,x]=np.nanmedian(db[y,x])
    # inner ink lines where one part passes in front of another (arm over body, leg over leg)
    for dy,dx in((0,1),(0,-1),(1,0),(-1,0)):
        sh=np.roll(dep,(dy,dx),(0,1)); far=cov&np.isfinite(sh)&(sh-dep>4.2*S); out[far,:3]=(out[far,:3]*.32+INK*.6).astype(np.uint8)
    # outer ink outline, one pixel, outside the shape
    o=nd.binary_dilation(cov,nd.generate_binary_structure(2,1))&~cov; out[o,:3]=INK; out[o,3]=255; return out
def cycle(f,n,scale=None):
    g=G(f); ts=[g.dur*i/n for i in range(n)]; roots=[]
    ref=np.array([np.median(g.pose(t)[0][:, [0,2]],0) for t in ts]).mean(0); fr=[]
    for v in (0,1): fr+=[shot(g,t,v,scale,np.median(g.pose(t)[0][:, [0,2]],0)*0+ref) for t in ts]
    return fr
if __name__=='__main__':
    sc=60.5
    wk=cycle('m3/basic_animations_walking_glb_url.glb',8,sc); rn=cycle('m3/basic_animations_running_glb_url.glb',8,sc)
    P=pixelize(wk+rn,k=30,merge=4.5)[0]; print('height',[int(np.ptp(np.where(f[...,3]>0)[0]))+1 for f in P[:8]],'head y',[int(np.where(f[...,3]>0)[0].min()) for f in P[:16]])
    np.savez('m3d_frames.npz',walk=np.stack(P[:16]),run=np.stack(P[16:]))
    Z=3; W=Image.new('RGB',(8*88*Z,4*132*Z),(92,66,52))
    for i,f in enumerate(P): im=Image.fromarray(f).crop((8,8,96,140)).resize((88*Z,132*Z),0); W.paste(im,(i%8*88*Z,i//8*132*Z),im)
    W.save('m3d_sheet.png')
