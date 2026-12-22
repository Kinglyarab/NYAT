#include <math.h>
// tris: n*3 verts xyz(screen x,y,depth) ; uv ; normal-lit value per vertex. out rgb, depth, light
void ras(int n,const int*idx,const float*P,const float*UV,const float*N,const unsigned char*tex,int tw,int th,int W,int H,float*rgb,float*dep,float*nor){
 for(int t=0;t<n;t++){int a=idx[3*t],b=idx[3*t+1],c=idx[3*t+2];
  float ax=P[3*a],ay=P[3*a+1],bx=P[3*b],by=P[3*b+1],cx=P[3*c],cy=P[3*c+1];
  float ar=(bx-ax)*(cy-ay)-(cx-ax)*(by-ay); if(fabsf(ar)<1e-9)continue;
  int x0=fmaxf(0,floorf(fminf(ax,fminf(bx,cx)))),x1=fminf(W-1,ceilf(fmaxf(ax,fmaxf(bx,cx)))),y0=fmaxf(0,floorf(fminf(ay,fminf(by,cy)))),y1=fminf(H-1,ceilf(fmaxf(ay,fmaxf(by,cy))));
  for(int y=y0;y<=y1;y++)for(int x=x0;x<=x1;x++){float px=x+.5f,py=y+.5f;
   float w0=((bx-px)*(cy-py)-(cx-px)*(by-py))/ar,w1=((cx-px)*(ay-py)-(ax-px)*(cy-py))/ar,w2=1-w0-w1; if(w0<-1e-4||w1<-1e-4||w2<-1e-4)continue;
   float d=w0*P[3*a+2]+w1*P[3*b+2]+w2*P[3*c+2]; int k=y*W+x; if(d<=dep[k])continue; dep[k]=d;
   float u=w0*UV[2*a]+w1*UV[2*b]+w2*UV[2*c],v=w0*UV[2*a+1]+w1*UV[2*b+1]+w2*UV[2*c+1]; u-=floorf(u);v-=floorf(v);
   int tx=(int)(u*tw)%tw,ty=(int)(v*th)%th; const unsigned char*q=tex+3*(ty*tw+tx); for(int i=0;i<3;i++){rgb[3*k+i]=q[i];nor[3*k+i]=w0*N[3*a+i]+w1*N[3*b+i]+w2*N[3*c+i];}
  }}}
