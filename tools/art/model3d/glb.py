import numpy as np, pygltflib, io, ctypes
from PIL import Image
L=ctypes.CDLL('./ras.so'); fp=lambda a:a.ctypes.data_as(ctypes.c_void_p)
class G:
    def __init__(s,f):
        g=s.g=pygltflib.GLTF2().load(f); s.b=g.binary_blob(); p=g.meshes[0].primitives[0]; s.V=s.acc(p.attributes.POSITION).astype(float); s.N=s.acc(p.attributes.NORMAL).astype(float); s.UV=s.acc(p.attributes.TEXCOORD_0).astype(np.float32)
        s.J=s.acc(p.attributes.JOINTS_0).astype(int); w=s.acc(p.attributes.WEIGHTS_0).astype(float); s.Wt=w/w.sum(1,keepdims=True); s.I=s.acc(p.indices).reshape(-1).astype(np.int32)
        sk=g.skins[0]; s.joints=sk.joints; s.IB=s.acc(sk.inverseBindMatrices).reshape(-1,4,4).transpose(0,2,1).astype(float)
        m=g.materials[p.material]; ti=m.pbrMetallicRoughness.baseColorTexture; im=g.images[g.textures[ti.index].source]; bv=g.bufferViews[im.bufferView]; s.tex=np.ascontiguousarray(np.array(Image.open(io.BytesIO(s.b[bv.byteOffset:bv.byteOffset+bv.byteLength])).convert('RGB')))
        s.par={}; [s.par.__setitem__(c,i) for i,n in enumerate(g.nodes) for c in (n.children or [])]
        a=g.animations[0]; s.ch=[(c.target.node,c.target.path,s.acc(a.samplers[c.sampler].input).ravel(),s.acc(a.samplers[c.sampler].output)) for c in a.channels]; s.dur=max(c[2][-1] for c in s.ch)
    def acc(s,i):
        a=s.g.accessors[i]; bv=s.g.bufferViews[a.bufferView]; dt={5120:np.int8,5121:np.uint8,5122:np.int16,5123:np.uint16,5125:np.uint32,5126:np.float32}[a.componentType]; n={'SCALAR':1,'VEC2':2,'VEC3':3,'VEC4':4,'MAT4':16}[a.type]
        o=(bv.byteOffset or 0)+(a.byteOffset or 0); st=bv.byteStride or 0; sz=np.dtype(dt).itemsize*n
        if st and st!=sz: return np.stack([np.frombuffer(s.b,dt,n,o+st*k) for k in range(a.count)])
        return np.frombuffer(s.b,dt,a.count*n,o).reshape(a.count,n)
    def pose(s,t):
        T=[]
        for n in s.g.nodes: T.append([np.array(n.translation or [0,0,0],float),np.array(n.rotation or [0,0,0,1],float),np.array(n.scale or [1,1,1],float),n.matrix])
        for nd_,path,ti,out in s.ch:
            j=np.clip(np.searchsorted(ti,t)-1,0,len(ti)-2); f=np.clip((t-ti[j])/(ti[j+1]-ti[j]),0,1); a,b=out[j].astype(float),out[j+1].astype(float)
            if path=='rotation' and (a@b)<0: b=-b
            v=a+(b-a)*f; T[nd_][{'translation':0,'rotation':1,'scale':2}[path]]=v/np.linalg.norm(v) if path=='rotation' else v
        M={}
        def world(i):
            if i in M: return M[i]
            t_,q,sc,mx=T[i]; x,y,z,w=q; R=np.array([[1-2*(y*y+z*z),2*(x*y-z*w),2*(x*z+y*w)],[2*(x*y+z*w),1-2*(x*x+z*z),2*(y*z-x*w)],[2*(x*z-y*w),2*(y*z+x*w),1-2*(x*x+y*y)]]); m=np.eye(4); m[:3,:3]=R*sc; m[:3,3]=t_
            M[i]=world(s.par[i])@m if i in s.par else m; return M[i]
        JM=np.stack([world(j)@s.IB[k] for k,j in enumerate(s.joints)]); B=(s.Wt[:,:,None,None]*JM[s.J]).sum(1)
        P=np.einsum('nij,nj->ni',B[:,:3,:3],s.V)+B[:,:3,3]; N=np.einsum('nij,nj->ni',B[:,:3,:3],s.N); return P,N/np.maximum(np.linalg.norm(N,axis=1,keepdims=True),1e-9)
def render(g,t,yaw,scale,elev=26,S=6,W=104,H=144,ax=52,ay=130,root=None):
    P,N=g.pose(t); P=P.copy(); P[:,[0,2]]-=root if root is not None else 0
    c,s=np.cos(yaw),np.sin(yaw); R=np.array([[c,0,s],[0,1,0],[-s,0,c]]); e=np.radians(elev); X=np.array([[1,0,0],[0,np.cos(e),-np.sin(e)],[0,np.sin(e),np.cos(e)]])
    Q=P@R.T@X.T; n=N@R.T@X.T; k=scale*S; sc=np.stack([Q[:,0]*k+ax*S,-Q[:,1]*k+ay*S,Q[:,2]*k],1).astype(np.float32); n=np.ascontiguousarray(n.astype(np.float32)); sc=np.ascontiguousarray(sc)
    w,h=W*S,H*S; rgb=np.zeros((h,w,3),np.float32); d=np.full((h,w),-1e9,np.float32); no=np.zeros((h,w,3),np.float32); uv=np.ascontiguousarray(g.UV)
    L.ras(len(g.I)//3,fp(g.I),fp(sc),fp(uv),fp(n),fp(g.tex),g.tex.shape[1],g.tex.shape[0],w,h,fp(rgb),fp(d),fp(no)); return rgb,d,no
