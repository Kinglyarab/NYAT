import io,contextlib
with contextlib.redirect_stdout(io.StringIO()):
    from bodies import M,F
from bodies import CWN,CHN,AX,AY
from pixelize import *
from PIL import Image, ImageDraw
def head_shift(B,k,base):
    m=B[base][...,3]>0; y=np.where(m)[0].min(); ref=B[base][y:y+26].astype(int); best=None
    for dy in range(-20,21):
        for dx in range(-6,7):
            s=np.roll(B[k],(dy,dx),(0,1))[y:y+26].astype(int); e=np.abs(s-ref).sum()+abs(dx)*5
            if best is None or e<best[0]: best=(e,dx,dy)
    return best[1:]
def finish(B):
    P,n=pixelize([despill(b) for b in B],k=27,merge=6.0); out=[]; off=[]
    for f in P:                                     # close the outline
        m=f[...,3]>0; L=f[...,:3].astype(float)@[.3,.59,.11]; light=m&(L>60)
        cross=nd.generate_binary_structure(2,1); add=nd.binary_dilation(light,cross)&~m; f=f.copy(); f[add,:3]=INK; f[add,3]=255; out.append(f)
    for v in (0,7):
        sh=[head_shift(P,v+k,v) for k in range(7)]
        off+=[(dx,dy) if k in(1,2,3,4) else ((dx,0) if k in(0,6) else (0,0)) for k,(dx,dy) in enumerate(sh)]
    # share the levelling between steps and passes so feet stay on the floor
    fin=[]
    for i,f in enumerate(out):
        dx,dy=off[i]; k=i%7; fin.append(np.roll(f,(dy+(1 if k in(1,2,3,4) else 0),dx),(0,1)))
    return fin,[(dx,dy+(1 if i%7 in(1,2,3,4) else 0)) for i,(dx,dy) in enumerate(off)]
if __name__=='__main__':
    import json
    R={}
    for n,B in (('male',M),('female',F)):
        f,o=finish(B); R[n]=np.stack(f); print(n,'offsets',o); json.dump(o,open(n+'_offsets.json','w'))
        hs=[head_shift(f,k,v) for v in(0,7) for k in (v+1,v+2,v+3,v+4)]; print('  head movement left over while walking:',hs)
    np.savez('final_bodies.npz',**R)
