import numpy as np
from PIL import Image
from scipy import ndimage as nd
def native(path,w=480):
    im=Image.open(path).convert('RGB'); a=np.array(im).astype(int); s=im.width/w; h=int(im.height/s)
    Y=np.clip(((np.arange(h)+.5)*s).astype(int),1,im.height-2); X=np.clip(((np.arange(w)+.5)*s).astype(int),1,im.width-2)
    st=np.stack([a[Y+dy][:,X+dx] for dy in(-1,0,1) for dx in(-1,0,1)]); 
    return np.median(st,axis=0).astype(int)
def green(a): # screen and its shadow
    r,g,b=a[...,0],a[...,1],a[...,2]; return (g>r*1.45+12)&(g>b*1.45+12)&(g>70)
