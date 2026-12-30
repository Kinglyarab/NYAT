from PIL import Image
import numpy as np, os
from collections import deque
from scipy import ndimage as nd
L={1:(41,60,72),2:(42,62,72),3:(46,62,73),4:(49,42,72),5:(51,40,73),6:(52,40,73),7:(52,40,74),8:(51,40,74),9:(50,48,73),10:(48,58,73),11:(43,60,70)}
os.makedirs('front_c',exist_ok=True)
N=12;Z=6
o=Image.new('RGBA',(6*50*Z,2*46*Z),(110,110,130,255))
for k in range(N):
    a=np.array(Image.open(f'front_loop/{k}.png').convert('RGBA'))
    if k in L:
        xm,y0,y1=L[k];out=a[...,3]==0;q=deque(zip(*np.nonzero(out)))
        while q:
            y,x=q.popleft()
            for dy,dx in((1,0),(-1,0),(0,1),(0,-1)):
                v,u=y+dy,x+dx
                if y0<=v<y1 and 0<=u<=xm and not out[v,u]:
                    r,g,b=map(int,a[v,u,:3])
                    if g>r or max(r,g,b)<=40: continue
                    out[v,u]=True;q.append((v,u))
        a[out]=0
        l,c=nd.label(a[...,3]>0)
        s=np.bincount(l.ravel());s[0]=0;a[l!=s.argmax()]=0
    f=Image.fromarray(a);f.save(f'front_c/{k}.png')
    o.alpha_composite(f.crop((36,36,86,82)).resize((50*Z,46*Z),0),((k%6)*50*Z,(k//6)*46*Z))
o.save('zoomc.png')
