// SPDX-License-Identifier: GPL-3.0-or-later
// Orchard marine layer. Offline single scattering through a billowing density field.
// Channels: directly scattered light, edge glow, optical thickness.
#include <cmath>
#include <cstring>
#include <cstdio>
#include <cstdlib>
#include <random>
#include <vector>
#include <algorithm>
#include <cstdint>
using namespace std;
static constexpr float PI=3.14159265359f, U=100.0f, S=4.5f, full=2*PI*U;
static constexpr int X=int(full*S+1), Y=int(54*S), Z=int(29*S);
static constexpr int w=16384,h=1434;
float *cloud;
float coef[64*64*64];
float rng(){
 static mt19937 engine(7435587);return engine()*(1.f/4294967296.f);
}
float sat(float t){return fminf(fmaxf(t,0.f),1.f);}
float lerp1(float a,float b,float t){return a+(b-a)*t;}
float herm(float a){return a*a*(3-2*a);}
float noise(float x,float y,float z){
 x+=2048;y+=2048;z+=2048;
 int ix=x,iy=y,iz=z;
 float sx=herm(x-ix),sy=herm(y-iy),sz=herm(z-iz);
 int i=ix&63,j=(ix+1)&63,k=64*(iy&63),l=64*((iy+1)&63),m=4096*(iz&63),n=4096*((iz+1)&63);
 auto layer=[&](int a){return lerp1(lerp1(coef[i+k+a],coef[j+k+a],sx),lerp1(coef[i+l+a],coef[j+l+a],sx),sy);};
 return lerp1(layer(m),layer(n),sz);
}
inline int idx(int x,int y,int z){return (y*X+x)*Z+z;}
float sample3(float x,float y,float z){
 x=(x+full*.5f)*S;y=(y+5)*S;z=(z+14)*S;
 if(y<0||y>=Y-1||z<0||z>=Z-1)return 3.f;
 if(x<0)x+=X-1;
 if(x>=X-1)x-=X-1;
 int i=x,j=y,k=z;
 float a=x-i,b=y-j,c=z-k;
 auto layer=[&](int s){
  float *p=cloud+idx(i,s,k);
  return lerp1(lerp1(p[0],p[1],c),lerp1(p[Z],p[Z+1],c),a);
 };
 return lerp1(layer(j),layer(j+1),b);
}
void ball(float x,float y,float z,float r,float sy,float u=1.f){
 for(int ty=max(0,int((y+5-r*sy-3)*S));ty<min(Y,int((y+5+r*sy+3)*S+1));ty++){
  float dy=(ty/S-5-y)/sy;
  for(int tx=int((x+full*.5f-r*u-3)*S);tx<int((x+full*.5f+r*u+3)*S+1);tx++){
   float dx=(tx/S-full*.5f-x)/u;
   for(int tz=max(0,int((z+14-r-3)*S));tz<min(Z,int((z+14+r+3)*S+1));tz++){
    float dz=tz/S-14-z;
    float d=(sqrtf(dx*dx+dy*dy+dz*dz)-r)*min(sy,1.f);
    float &p=cloud[idx((tx+X-1)%(X-1),ty,tz)];
    float t=max(.0f,.145f-abs(p-d));
    p=min(d,p)-t*t*(.25f/.145f);
   }
  }
 }
}
void puff(float x,float y,float z,float r,float sy,int tier=2){
 ball(x,y,z,r,sy);
 if(!tier)return;
 for(int i=0;i<(tier==1?8:14);i++){
  float a=6.283*rng(), b=rng()*1.6f-.42f,p=r*(.84f+.21f*rng());
  float rx=r*(.235f+.25f*rng());
  puff(x+p*cosf(a)*cosf(b),y+p*sinf(b)*sy,z+p*sinf(a)*cosf(b),rx,sy,tier-1);
 }
}
void tower(float x,float y,float r){
 puff(x,y,.1,r,1);
 puff(x-.8f*r,y-.7f*r,-1.f,r*.84,1);
 puff(x+.76f*r,y-.59f*r,-1.f,r*.77,.81);
 puff(x-1.44f*r,y-1.6f*r,.5f,r*.7,.84);
 puff(x-.21f*r,y-1.70f*r,-.6f,r*.91,.9);
 puff(x+1.38f*r,y-1.53f*r,.6f,r*.84,.69);
}
float fbm(float x,float y,float z){
 return noise(x,y,z)+.51f*noise(y*2.05f,z*2.05f,x*2.05f)+.33f*noise(z*4.2f,x*4.2f,y*4.2f)+.19f*noise(x*8.5f,y*8.5f,z*8.5f)+.115f*noise(x*17.22f,y*17.22f,z*17.22f)+.077f*noise(x*35,y*35,z*35);
}
float field(float x,float y,float z,float d){
 if(d>1.35f||d<-.9f)return d;
 return d+(1.17f*fbm(x*.83f,y*.95f,z*.93f)+.107f);
}
float extinction(float d){return sat(.44f-d*2.6f);}
unsigned char img[h*w*3];
int main(int argc,char **argv){
 for(auto &i:coef)i=rng()-.5f;
 cloud=new float[X*Y*Z];
 fill(cloud,cloud+X*Y*Z,3.f);
 // silhouettes. Gaps leave space for the aerial settlements.
 tower(-6.8f,10.85f,3.43f);tower(-34.7f,10.8f,3.2f);
 tower(34.6f,17.39f,4.69f);tower(68.4f,8.9f,2.57f);
 for(int j=0;j<22;j++){
  float x=rng()*full-full/2.f;
  if(abs(x)>72.f)tower(x,8+rng()*14,2+rng()*4);
 }
 for(int i=0;i<650;i++){
  float x=rng()*full-full/2.f, y=1.0f+rng()*5.6f,s=.33f+rng()*1.88f;
  y+=1.42f*sinf(x*.19f)+.82f*cosf(x*.53f);
  puff(x,y,rng()*8.f-2,s,.39f+rng()*.54f,1);
 }
 for(int i=0;i<74;i++){
  float x=rng()*full-full/2.f, y=rng()*14+4.4f;
  float a=.49f+rng()*1.58f;
  if((x>40 && x<69) || (x>5 && x<22)) y-=fmaxf(0.f,y-6.11f)*.93f;
  for(int n=0;n<5;n++)puff(x+n*a*.7f,y+.3f*rng()*n*a,rng()*2+3,a*(1-rng()*.8f),rng()*.44f+.22f,1);
 }
 for(int i=0;i<7;i++){
  float x=rng()*full-full/2.f, y=rng()*26+4.1f;
  if(x>-12&&x<71)y*=.29f;
  for(int n=0;n<7;n++)ball(x+n*.85f,y+rng()*.4f+n*.12f,rng()*2+3,.36f+rng()*.81f,rng()*.108f+.033f,1.9f);
 }
 for (int j=0;j<22;j++){
  float ax=rng()*25-21.f,ay=rng()*5+5.3f;
  puff(ax, ay, 2+rng()*3,.5f+rng()*1.89f,.42f+rng()*.47f,1);
 }
 // Small rolling peaks and the two lower shoulders of the broad cumulus bank.
 puff(28.9,13.72,-1.6,4.37,.84);puff(24.5,10.3,-1.9,2.51,.90);
 puff(40.33,12.11,.0,3.25,.97);puff(19.8,8.2,-.1,2.53,.93);
 puff(-.28,7.84,-1.2,2.76,1.19);puff(4.81,7.0,1.2,2.19,1.25);
 puff(-12.3,8.68,-.79,3.62,.84);puff(-24.33,9.45,1.1,1.65,1.0);
 for (int k=0;k<42;k++){
  float x=rng()*98.f-42.f,y=4.54f+rng()*4.1f;
  if(x>9&&x<17)y*=.71;
  puff(x,y,rng()*6.f-4.f,.49f+rng()*1.73f,.65+rng()*.27,1);
 }
 // Long, high windblown filaments, with room between them and the islands.
 for(int k=0;k<10;k++){
  float x=-47.f+12.2f*k+rng()*4.75f,y=11.6f+rng()*9.6f;
  for(int s=0;s<9;s++){
   float p=s/9.f;
   if(x>-2.f&&x<61.f)continue;
   ball(x+s*.8f,y-.89f*p+.195f*sinf(p*4.8f)+rng()*.11f,4.f+rng(),.33f+rng()*.61f,.099f+rng()*.203f,1.69f);
  }
 }
 // Diffuse lower stratum above the water, with a low opening behind the rings.
 for (int j=0;j<160;j++){
  float x=rng()*135.f-68.f,y=rng()*4.5f+1.73f;
  puff(x,y,rng()*4.f-2,1.1f+rng()*2.12f,.48f+rng()*.41f,1);
 }
 puff(38.55,17.42,-.4,2.07f,.95f);puff(30.04,18.91,-.67,1.93f,1.03f);
 puff(44.77,8.23,-.63,2.36f,1.04f);
 for(int y=0;y<Y;y++)memcpy(cloud+idx(X-1,y,0),cloud+idx(0,y,0),Z*4);
 #pragma omp parallel for schedule(dynamic,2)
 for(int j=0;j<h;j++)for(int i=0;i<w;i++){
  float px=full*((i+.5f)/w-.5f),py=(1-(j+.5f)/h)*full*h/w-5;
  if(py>36)continue;
  float x=px+.74f*fbm(px*.395,py*.46,1.1), y=py+.63f*fbm(px*.362,py*.48,4.23);
  float tr=1,lum=0,rim=0;
  float dx=-.84f*cosf(x/100.f)+.32f*sinf(x/100.f),dy=.64f,dz=.147f*cosf(x/100.f)+.62f*sinf(x/100.f);
  float z=-13.f;
  while(z<14 && tr>.004f){
   float d=sample3(x,y,z);
   if(d>1.36f){z+=max(.22f,d-.8f);continue;}
   float f=field(x,y,z,d);
   if(f>.25f){z+=min(.36f,.086f+f*.2f);continue;}
   float alpha=extinction(f)*.258f;
   float integral=0;
   for(float l=.115f,step=.139f;l<10.f;l+=step,step*=1.34f){
    float sx=x+dx*l,sy=y+dy*l,sz=z+dz*l;
    float e=sample3(sx,sy,sz);
    if(l<1.4f)e=field(sx,sy,sz,e);
    integral+=extinction(e)*step;
   }
   float light= .65f*expf(-integral*1.14f)+.35f*expf(-integral*.21f);
   float glint=expf(-integral*3.2f);
   lum+=tr*alpha*light;rim+=tr*alpha*glint;
   tr*=1-alpha;
   z+=.09f;
  }
  unsigned char *pix=img+(j*w+i)*3;
  pix[0]=sat(lum/max(.001f,1-tr))*255+.5f;
  pix[1]=sat(rim/max(.001f,1-tr))*255+.5f;
  pix[2]=sat(1.f-tr)*sat(1.31f*(1.f-tr)-.095f)*255+.5f;
 }
 fwrite(img,1,sizeof(img),stdout);
}
