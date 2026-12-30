import sys,subprocess,os
from PIL import Image
job,name,n=sys.argv[1],sys.argv[2],int(sys.argv[3])
os.makedirs(name,exist_ok=True)
fr=[]
for k in range(n):
    p=f'{name}/{k}.png'
    subprocess.run(['curl','-sSfL','-o',p,f'https://api.pixellab.ai/mcp/images/{job}/download?index={k}&inline=true'],check=True)
    fr.append(Image.open(p).convert('RGBA'))
import numpy as np
for k,f in enumerate(fr):
    a=np.array(f); print(k,f.size,f.getbbox(),len(f.getcolors(99999)), 'head cx',round(np.nonzero(a[:f.getbbox()[1]+30,:,3])[1].mean(),1))
W=80
o=Image.new('RGBA',(W*n,120),(110,110,130,255))
for k,f in enumerate(fr): o.alpha_composite(f.crop((24,4,104,124)),(k*W,0))
o.resize((o.width*2,240),0).save(f'{name}.png')
