// SPDX-License-Identifier: GPL-3.0-or-later
// Tileable ripple normals, crest noise, cell caustics.
#include <cmath>
#include <algorithm>
#include <random>
#include <cstdio>
using namespace std;
static const int D=1024;
float v[D][D], height[D][D];
unsigned char pixels[D][D][4];
float mix1(float a,float b,float f){return a+(b-a)*f;}
float smooth(float x){return x*x*(3-2*x);}
float blob(float x,float y,int N){
 x+=N*4;y+=N*4;int ix=x,iy=y;float sx=smooth(x-ix),sy=smooth(y-iy);
 int j=(iy+1)%N,i=(ix+1)%N;
 return mix1(mix1(v[ix%N][iy%N],v[i][iy%N],sx),mix1(v[ix%N][j],v[i][j],sx),sy);
}
float ripple(float x,float y){
 float p=0,a=.55;
 for(int n=8;n<=512;n*=2){
   p+=a*blob(n*(x+y),n*(x-y),n);a*=.48;
 }
 return p;
}
float cells(float x,float y){
 x=x*16+64;y=y*16+64;
 int ix=x,iy=y;float d1=2,d2=2;
 for(int i=ix-1;i<=ix+1;i++)for(int j=iy-1;j<=iy+1;j++){
  float a=i+.5f+.97f*v[i%16][j%16]-x,b=j+.5f+.97f*v[j%16+16][i%16]-y,d=sqrtf(a*a+b*b);
  if(d<d1){d2=d1;d1=d;}else d2=min(d,d2);
 }
 return expf(-18.f*(d2-d1));
}
unsigned char pack(float a){return max(.0f,min(1.f,a))*255+.5f;}
int main(){
 mt19937 s(772);
 for(auto &r:v)for(float &i:r)i=s()*(1.f/4294967296.f)-.5f;
 for(int i=0;i<D;i++)for(int j=0;j<D;j++){
  float x=i/float(D), y=j/float(D);
  float a=ripple(x,y),b=ripple(y+.21,x-.74);
  float big=ripple(x+.058f*b,y+.039f*a);
  height[i][j]=big;
  pixels[j][i][2]=pack(.5f+1.51f*big);
  pixels[j][i][3]=pack(cells(x+.047f*b,y+.037f*a));
 }
 for(int i=0;i<D;i++)for(int j=0;j<D;j++){
  pixels[j][i][0]=pack(.5f+(height[(i+1)%D][j]-height[(i+D-1)%D][j])*8.3f);
  pixels[j][i][1]=pack(.5f+(height[i][(j+1)%D]-height[i][(j+D-1)%D])*8.3f);
 }
 fwrite(pixels,1,sizeof(pixels),stdout);
}
