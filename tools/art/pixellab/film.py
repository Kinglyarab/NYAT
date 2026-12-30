from PIL import Image, ImageDraw, ImageFont
import numpy as np, subprocess, json
A='/home/claude/nyat/assets/art/'
def load(d,last):
    fr=[Image.open(last).convert('RGBA')]+[Image.open(f'{d}/{k}.png').convert('RGBA') for k in range(1,12)]
    out=[]
    for f in fr:
        t=f.getbbox()[1]; g=Image.new('RGBA',f.size,(0,0,0,0)); g.paste(f,(0,12-t)); out.append(g)
    return out
F=load('front_c','front_loop/12.png'); B=load('back_loop','back_loop/12.png')
stF=Image.open('ref_front_128.png').convert('RGBA'); stB=Image.open('ref_back_128.png').convert('RGBA')
for n,s in(('front',F),('back',B)):
    print(n,[f.getbbox()[3] for f in s])
FEET=115
room=Image.open(A+'room_sanctuary.png').convert('RGBA'); bg=Image.open(A+'bg_dusk.png').convert('RGBA')
m=json.load(open(A+'meta.json'))['rooms']['sanctuary']; ox,oy=m['origin']; print(m['size'],m['origin'])
cell=lambda x,y:(ox+(x-y)*32,oy+(x+y)*16)
W,H=360,250
c=cell(m['size'][0]/2,m['size'][1]/2+.5); L=int(c[0]-W/2);T=int(c[1]-H/2-20)
scene=Image.new('RGBA',(W,H)); scene.alpha_composite(bg.crop((140,75,140+W,75+H)))
scene.alpha_composite(room.crop((L,T,L+W,T+H)))
ch=Image.open(A+'prop_chair.png').convert('RGBA')
scene.alpha_composite(ch,(int(c[0]-L+48),int(c[1]-T-78)))
S3=scene.resize((W*3,H*3),0)
fps=24; TOP=560; VW=W*3; VH=H*3+TOP
font=ImageFont.truetype('/usr/share/fonts/truetype/dejavu/DejaVuSans-Bold.ttf',26)
top=Image.new('RGBA',(VW,TOP),(70,50,62,255)); d=ImageDraw.Draw(top)
for i,t in enumerate(('Your original art','Walking toward you','Walking away')): d.text((180+i*360,528),t,font=font,fill=(240,226,200),anchor='mm')
def big(im,f,i):
    z=f.crop((24,8,104,122)).resize((80*4,114*4),0); im.alpha_composite(z,(20+i*360,40))
CY=.8; SP=60.   # seconds per cycle, world px/s along x
dist=100; leg=dist/SP; hold=.5; tot=2*(leg+hold)
p=subprocess.Popen(['ffmpeg','-y','-loglevel','error','-f','rawvideo','-pix_fmt','rgb24','-s',f'{VW}x{VH}','-r',str(fps),'-i','-','-c:v','libx264','-crf','14','-pix_fmt','yuv420p','-movflags','+faststart','adventurer_walk_test.mp4'],stdin=subprocess.PIPE)
n=int(tot*2*fps)
for q in range(n):
    t=q/fps; k=int(t/CY*12)%12
    im=Image.new('RGBA',(VW,VH)); tp=top.copy(); big(tp,stF,0); big(tp,F[k],1); big(tp,B[k],2); im.paste(tp,(0,0)); im.paste(S3,(0,TOP))
    u=t%tot
    if u<leg: x=u*SP; s=F[int(u/CY*12)%12]
    elif u<leg+hold: x=dist; s=stF
    elif u<2*leg+hold: x=dist-(u-leg-hold)*SP; s=B[int((u-leg-hold)/CY*12)%12]
    else: x=0; s=stB
    px=(c[0]-L-dist/2+x)*3-10; py=(c[1]-T-dist/4+x/2)*3+20
    sh=Image.new('RGBA',(VW,H*3)); ImageDraw.Draw(sh).ellipse((px-38,py-14,px+38,py+14),fill=(20,10,30,95))
    im.alpha_composite(sh,(0,TOP))
    im.alpha_composite(s.resize((256,256),0),(int(px-128),int(TOP+py-FEET*2)))
    p.stdin.write(im.convert('RGB').tobytes())
    if q in(20,int((leg+hold+.6)*fps)): im.convert('RGB').save(f'chk{q}.png'); print('chk',q)
p.stdin.close();p.wait()
