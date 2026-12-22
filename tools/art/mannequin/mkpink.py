from cut import *
def pink_of(rgba):
    a=rgba[...,:3].astype(int); L=a@[.3,.59,.11]; t=np.clip((L-40)/170,0,1)[...,None]
    return (np.array([120,0,120])*(1-t)+np.array([255,70,255])*t).astype(np.uint8)
def sheet(parts,path,cols=7,rowh=134):
    W=np.zeros((268,480,3),np.uint8); W[:]=(0,255,0)
    for (r,c),im in parts.items():
        m=im[...,3]>0; ys,xs=np.where(m); sub=im[ys.min():ys.max()+1,xs.min():xs.max()+1]; sm=sub[...,3]>0
        cw=480//cols; y0=(r+1)*rowh-8-sub.shape[0]; x0=int((c+.5)*480/cols)-sub.shape[1]//2
        W[y0:y0+sub.shape[0],x0:x0+sub.shape[1]][sm]=pink_of(sub)[sm]
    Image.fromarray(W).resize((1440,804),0).save(path)
if __name__=='__main__':
    import io,contextlib
    with contextlib.redirect_stdout(io.StringIO()):
        from bodies import M,F
    for n,B in (('m',M),('f',F)):
        # 6 per sheet = 6 haircuts, front over back; idle body
        sheet({(r,c):B[7*r] for r in (0,1) for c in range(7)},'pinkhair_%s.png'%n)
    for n in ('male','female'):
        x=np.array(Image.open(n+'_native.png')); m=x[...,3]>0; W=np.zeros(x.shape[:2]+(3,),np.uint8); W[:]=(0,255,0); W[m]=pink_of(x)[m]
        Image.fromarray(W).resize((1440,x.shape[0]*3),0).save('pink_%s.png'%n)
