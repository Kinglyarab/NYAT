import io,contextlib
with contextlib.redirect_stdout(io.StringIO()):
    import build as bd
from pixelize import *
from cut import *
from PIL import Image, ImageDraw, ImageFont
import subprocess, shutil, os
# ours: test outfit through the pixel pass
for n in ('body','hair','top_tunic','bottom_trousers','shoes_boots'):
    bd.S[n]=pixelize([despill(f) for f in bd.S[n]],k=26,merge=4.5)[0]
ours=[np.roll(bd.dress(k,hair='hair',top='top_tunic',bottom='bottom_trousers',shoes='shoes_boots'),{1:-3,3:-3,2:1,4:1}.get(k%6,0),0) for k in range(12)]
a=native('direct.png'); fg=~green(a); l,n=nd.label(fg,np.ones((3,3))); s=nd.sum(fg,l,range(1,n+1)); big=[i+1 for i,v in enumerate(s) if v>900]
c=sorted((int(y//134),x,b) for (y,x),b in zip(nd.center_of_mass(fg,l,big),big)); print(len(c)); D=[]
for r,x,b in c:
    ys,xs=np.where(l==b); h=xs[ys<ys.min()+26]; cx=(h.min()+h.max())//2; f=np.zeros((144,104,4),np.uint8); gy=max(np.where(l==q[2])[0].max() for q in c if q[0]==r)
    Y=ys-gy+134; X=xs-cx+52; k=(Y>=0)&(X>=0)&(X<104)&(Y<144); f[Y[k],X[k],:3]=a[ys[k],xs[k]]; f[Y[k],X[k],3]=255; D.append(despill(f))
FT=lambda z:ImageFont.truetype('/usr/share/fonts/truetype/dejavu/DejaVuSans-Bold.ttf',z)
Q=4; W=1680; H=900
def frame(oi,di,cap):
    im=Image.new('RGB',(W,H),(92,66,52)); d=ImageDraw.Draw(im); d.line((W//2,0,W//2,H),fill=(60,40,34),width=6)
    for i,(t,f) in enumerate((('Straight from the concept',D[di]),('Pose guide + separate pieces',ours[oi]))):
        d.text((60+i*W//2,30),t,font=FT(38),fill=(245,215,122)); cx=W//4+i*W//2; d.ellipse((cx-95,772,cx+95,848),fill=(66,45,38))
        s=Image.fromarray(f).resize((104*5,144*5),0); im.paste(s,(cx-52*5,820-134*5),s)
    d.text((60,H-50),cap,font=FT(28),fill=(225,205,190)); return im
seq=[]
for cap,o,dd in (('Walking toward you',(1,2,3,4),(1,2,3,4)),('Walking away',(7,8,9,10),(8,9,10,11))):
    for r in range(4):
        for j in range(4): seq+=[(o[j],dd[j],cap)]*5
shutil.rmtree('fr5',ignore_errors=True); os.makedirs('fr5')
cache={}
for i,q in enumerate(seq):
    if q not in cache: cache[q]=frame(*q)
    cache[q].save('fr5/%04d.png'%i)
subprocess.run('ffmpeg -y -loglevel error -stream_loop 1 -framerate 30 -i fr5/%04d.png -c:v libx264 -crf 8 -pix_fmt yuv420p comparison_walk.mp4',shell=True,check=True)
Z=3; S=Image.new('RGB',(5*88*Z,4*128*Z+4*46),(92,66,52)); d=ImageDraw.Draw(S)
for r,(t,fr) in enumerate((('Straight from the concept: toward you',[D[i] for i in range(5)]),('Pose guide: toward you',ours[0:5]),('Straight from the concept: away',[D[i] for i in range(7,12)]),('Pose guide: away',ours[6:11]))):
    y=r*(128*Z+46); d.text((16,y+8),t,font=FT(26),fill=(245,215,122))
    for k,f in enumerate(fr):
        im=Image.fromarray(f).crop((8,12,96,140)).resize((88*Z,128*Z),0); S.paste(im,(k*88*Z,y+46),im)
S.save('comparison_frames.png')
