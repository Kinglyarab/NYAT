import numpy as np, subprocess, shutil, os
from PIL import Image, ImageDraw
Z=np.load('final_bodies.npz'); B=(Z['male'],Z['female']); CWN,AX,AY=104,52,134
room=Image.open('/home/claude/nyat/assets/art/room_sanctuary.png').convert('RGBA'); bg=Image.new('RGBA',room.size,(26,18,44,255)); bg.alpha_composite(room)
WW,HH=280,200; x0=room.width//2-WW//2+10; y0=int(room.height*.42); bg=bg.crop((x0,y0,x0+WW,y0+HH)).resize((WW*6,HH*6),0).convert('RGB')
D=[[Image.fromarray(c).resize((CWN*4,144*4),0) for c in b] for b in B]
shutil.rmtree('fr4',ignore_errors=True); os.makedirs('fr4'); per=4; N=per*4*3; sp=11.5/per*2/3; full=N*sp; seq=[]
st=[(60,105),(135,85)]
for t in range(N): seq.append((t*sp,1+(t//per)%4,0))
seq+=[(full,0,0)]*16+[(full,6,0)]*22+[(full,0,0)]*6
for t in range(N): seq.append((full-t*sp,8+(t//per)%4,1))
seq+=[(0,7,1)]*14
for i,(u,k,fl) in enumerate(seq):
    im=bg.copy(); d=ImageDraw.Draw(im,'RGBA'); g=lambda v:int(v//4*4); P=[(g((x+u)*6),g((y+u/2)*6)) for x,y in st]
    sh=Image.new('L',(WW*6//4,HH*6//4),0); q=ImageDraw.Draw(sh)
    for px,py in P: q.ellipse((px/4-19,py/4-15,px/4+19,py/4+3),fill=90)
    im.paste((20,10,24),(0,0),sh.resize(im.size,0))
    for j in (1,0):
        px,py=P[j]; s=D[j][k]; ax=AX
        if fl: s=s.transpose(0); ax=CWN-AX
        im.paste(s,(px-ax*4,py-AY*4),s)
    im.save('fr4/%04d.png'%i)
subprocess.run('ffmpeg -y -loglevel error -stream_loop 1 -framerate 30 -i fr4/%04d.png -c:v libx264 -crf 8 -preset slow -pix_fmt yuv420p pixel_look_walk.mp4',shell=True,check=True); Image.open('fr4/0021.png').save('pixel_still.png')
R=Image.open('/home/claude/nyat/docs/concepts/avatar/ref_front.png').convert('RGBA'); W=Image.new('RGB',(1500,900),(92,66,52)); x=60
for im in (R,Image.fromarray(B[0][0]),Image.fromarray(B[1][0])):
    im=im.crop(im.getbbox()); im=im.resize((im.width*8,im.height*8),0); W.paste(im,(x,880-im.height),im); x+=480
W.save('look_vs_approved.png')
