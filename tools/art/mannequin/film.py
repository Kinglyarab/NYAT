from show import *
import subprocess, shutil, os
room=Image.open('/home/claude/nyat/assets/art/room_sanctuary.png').convert('RGBA'); print(room.size)
bg=Image.new('RGBA',room.size,(26,18,44,255)); bg.alpha_composite(room)
WW,HH=420,300; cx0=room.width//2-WW//2; cy0=int(room.height*.40); 
bg=bg.crop((cx0,cy0,cx0+WW,cy0+HH)).resize((WW*3,HH*3),0).convert('RGB')
D={}
for i,l in enumerate(looks):
    for k in range(12): D[i,k]=Image.fromarray(dress(k,**l)).resize((CWN*2,CHN*2),0)
shutil.rmtree('fr',ignore_errors=True); os.makedirs('fr')
FPS=30; per=4                                  # drawn frame held 4/30 s
N=per*4*4; sp=11.5/per                          # world master px per film frame
starts=[(70,150),(165,125),(120,215),(235,190)]      # world px
fi=0
for leg in range(2):
    for t in range(N+20):
        im=bg.copy(); sh=Image.new('L',im.size,0)
        from PIL import ImageDraw
        d=ImageDraw.Draw(sh); todo=[]
        for i,(x,y) in enumerate(starts):
            w=min(t,N); s=w*sp*2/3; full=N*sp*2/3
            u=s if leg==0 else full-s
            px,py=(x+u)*3,(y+u/2)*3
            walking=t<N; k=(1+(t//per)%4) if walking else 0
            if leg==0: sprite=D[i,k]
            else: sprite=D[i,6+k].transpose(0)
            d.ellipse((px-40,py-20,px+40,py+18),fill=90); todo.append((py,px,sprite,leg))
        im.paste((20,10,24),(0,0),sh)
        for py,px,s,lg in sorted(todo,key=lambda q:q[0]):
            ax=AX if lg==0 else CWN-AX
            im.paste(s,(int(px)-ax*2,int(py)-AY*2),s)
        im.save('fr/%04d.jpg'%fi,quality=95); fi+=1
subprocess.run('ffmpeg -y -loglevel error -stream_loop 1 -framerate 30 -i fr/%04d.jpg -c:v libx264 -crf 16 -pix_fmt yuv420p walk_test.mp4',shell=True,check=True); print(fi)
