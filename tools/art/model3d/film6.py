import numpy as np, subprocess, shutil, os
from PIL import Image, ImageDraw, ImageFont
from glb import *
def stride(f):
    g=G(f); s=[]
    names=[n.name for n in g.g.nodes]; 
    for t in np.linspace(0,g.dur,24): P,_=g.pose(t); lo=P[P[:,1]<P[:,1].min()+.12]; s.append(np.ptp(lo[:,2])-.27)
    return max(s)*2*58.5*np.sin(.72),g.dur
sw,dw=stride('m3/basic_animations_walking_glb_url.glb'); srn,dr=stride('m3/basic_animations_running_glb_url.glb'); print('stride px',sw,dw,srn,dr)
Z=np.load('m3d_frames.npz'); O=np.load('ours.npy'); FT=lambda z:ImageFont.truetype('/usr/share/fonts/truetype/dejavu/DejaVuSans-Bold.ttf',z)
room=Image.open('/home/claude/nyat/assets/art/room_sanctuary.png').convert('RGBA'); bg=Image.new('RGBA',room.size,(26,18,44,255)); bg.alpha_composite(room)
WW,HH=300,210; x0=room.width//2-WW//2+10; y0=int(room.height*.40); bg=bg.crop((x0,y0,x0+WW,y0+HH)).resize((WW*6,HH*6),0).convert('RGB')
up=lambda f:Image.fromarray(f).resize((104*4,144*4),0); W=[up(f) for f in Z['walk']]; R=[up(f) for f in Z['run']]; D=[up(f) for f in O]
shutil.rmtree('fr6',ignore_errors=True); os.makedirs('fr6'); fi=0
def scene(items,secs):
    # items: (label, frames fn(t,back)->sprite, px per second, start x,y, foot y)
    global fi; N=int(secs*30)
    for back in (0,1):
        for t in range(N):
            im=bg.copy(); d=ImageDraw.Draw(im); T=t/30; todo=[]; sh=Image.new('L',(WW*6//4,HH*6//4),0); q=ImageDraw.Draw(sh)
            for lab,fn,v,sx,sy,ay in items:
                u=v*T if not back else v*(N/30-T); px=int(sx*6+u*4)//4*4; py=int(sy*6+u*2)//4*4; q.ellipse((px/4-19,py/4-14,px/4+19,py/4+4),fill=90); s=fn(T,back)
                if back: s=s.transpose(0)
                todo.append((py,px,s,ay,lab,back))
            im.paste((20,10,24),(0,0),sh.resize(im.size,0))
            for py,px,s,ay,lab,b in sorted(todo,key=lambda z:z[0]): im.paste(s,(px-(52 if not b else 51)*4,py-ay*4),s)
            d=ImageDraw.Draw(im)
            for py,px,s,ay,lab,b in todo:
                w=d.textlength(lab,font=FT(26)); y=py-122*4; d.rectangle((px-w/2-12,y-6,px+w/2+12,y+34),fill=(43,30,48)); d.text((px-w/2,y),lab,font=FT(26),fill=(245,215,122))
            im.save('fr6/%04d.jpg'%fi,quality=96); fi+=1
w3=lambda T,b:W[8*b+int(T/dw*8)%8]; r3=lambda T,b:R[8*b+int(T/dr*8)%8]; dr2=lambda T,b:D[6*b+1+int(T/(5/30))%4]
scene([('Drawn, 4 steps',dr2,46/(20/30),45,112,133),('From the 3D model',w3,sw/dw,150,100,131)],2.6)
scene([('3D model, running',r3,130,60,100,131)],1.3)
subprocess.run('ffmpeg -y -loglevel error -stream_loop 1 -framerate 30 -i fr6/%04d.jpg -c:v libx264 -crf 12 -pix_fmt yuv420p meshy_3d_vs_drawn.mp4',shell=True,check=True); print(fi)
S=Image.new('RGB',(1500,900),(92,66,52)); x=60; ref=np.array(Image.open('/home/claude/nyat/docs/concepts/avatar/ref_front.png').convert('RGBA'))
for i,(f,l) in enumerate(((ref,'Your concept'),(Z['walk'][4],'From the 3D model'),(O[0],'Drawn on my guide'))):
    im=Image.fromarray(f); im=im.crop(im.getbbox()); im=im.resize((im.width*7,im.height*7),0); S.paste(im,(90+i*490,880-im.height),im); ImageDraw.Draw(S).text((60+i*490,30),l,font=FT(32),fill=(245,215,122))
S.save('three_looks.png'); a=Image.new('RGB',(1800,630)); a.paste(Image.open('fr6/0030.jpg').resize((900,630)),(0,0)); a.paste(Image.open('fr6/0175.jpg').resize((900,630)),(900,0)); a.save('f6.png')
