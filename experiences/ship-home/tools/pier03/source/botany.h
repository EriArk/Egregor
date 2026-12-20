// SPDX-License-Identifier: GPL-3.0-or-later
#pragma once
#include <algorithm>
#include <array>
#include <string>
#include <cstring>
#include <vector>
#include <cmath>
#include <random>
#include <map>
#include <cstdlib>
#include <cstdio>
#include <cstdint>
using namespace std;
constexpr float pi=3.14159265359f,tau=pi*2;
using u32=uint32_t;
mt19937 roller(129831u);
inline float r(){return roller()*(1.f/4294967296.f);}
inline float rr(float a,float b){return a+(b-a)*r();}
inline int ir(int a,int b){return a+int(r()*(b-a+1));}
inline float ss(float x){return min(1.f,max(0.f,x));}
inline float herm(float x){return x*x*(3-2*x);}
inline float stepf(float a,float b,float x){return herm(ss((x-a)/(b-a)));}
inline float spow(float x,float e){return copysignf(powf(abs(x),e),x);}
template<class T> inline T blend(T a,T b,float t){return a+(b-a)*t;}
struct V{
 float x=0,y=0,z=0;
 V operator+(V a)const{return{x+a.x,y+a.y,z+a.z};}
 V operator-(V a)const{return{x-a.x,y-a.y,z-a.z};}
 V operator-()const{return{-x,-y,-z};}
 V operator*(V a)const{return{x*a.x,y*a.y,z*a.z};}
 V operator*(float f)const{return{x*f,y*f,z*f};}
 V operator/(float f)const{return (*this)*(1.f/f);}
 V &operator+=(V a){x+=a.x;y+=a.y;z+=a.z;return *this;}
 float dot(V a) const {return x*a.x+y*a.y+z*a.z;}
 V cross(V a) const{return{y*a.z-z*a.y,z*a.x-x*a.z,x*a.y-y*a.x};}
 float l2()const{return dot(*this);}
 float len()const{return sqrtf(l2());}
 V normalized()const{return *this/max(len(),1.0e-9f);}
 V rotY(float a)const{return{x*cosf(a)+z*sinf(a),y,z*cosf(a)-x*sinf(a)};}
 V rot(V axis,float a)const{return (*this)*cosf(a)+axis*(dot(axis)*(1.f-cosf(a)))+axis.cross(*this)*sinf(a);}
};
inline V operator*(float a,V b){return b*a;}
const V up{0,1,0},rt{1,0,0},fr{0,0,1},white{1,1,1};
V c(int rgb){V x=V{float((rgb>>16)&255),float((rgb>>8)&255),float(rgb&255)}/255.f;return x*x*blend(V{.79,.79,.79},white,(x.x+x.y+x.z)*.3333f);}
V dir(float a){return {cosf(a),0,sinf(a)};}
V randomdir(){float u=rr(-1,1);return dir(r()*tau)*sqrtf(1-u*u)+up*u;}
float hash3(int x,int y,int z){
 u32 a=x*167372719u+y*387197231u+z*115845943u+19221u;
 a=(a^(a>>15))*0x86d2dcedu;a=(a^(a>>17))*0x12fc9187u;a^=a>>16;
 return a*(1.f/4294967296.f);
}
float n3(float x,float y,float z=0){
 int ix=floorf(x),iy=floorf(y),iz=floorf(z);
 x=herm(x-ix);y=herm(y-iy);z=herm(z-iz);
 auto slice=[&](int k){
  return blend(blend(hash3(ix,iy,k),hash3(ix+1,iy,k),x),
               blend(hash3(ix,iy+1,k),hash3(ix+1,iy+1,k),x),y);
 };
 return blend(slice(iz),slice(iz+1),z);
}
float n3(V p){return n3(p.x,p.y,p.z);}
float fbm(V p){return n3(p)*.539f+n3(p*2.03f)*.268f+n3(p*4.125f)*.128f+n3(p*8.325f)*.065f;}
struct V2{float x=0,y=0;};
struct RGBA{V color;float a;};
struct Draw{
 string label;
 vector<V> pos,nrm;
 vector<RGBA> col;
 vector<V2> uv,aux;
 vector<u32> index;
 int size()const{return int(pos.size());}
 int p(V pt,V normal,V color,float u=0,float v=0,float weight=0,float m=0,float k=0){
  pos.push_back(pt);nrm.push_back(normal.normalized());col.push_back({color,weight});
  uv.push_back({u,v});aux.push_back({m,k});return size()-1;
 }
 void tri(int a,int b,int d){
  auto normal=(pos[b]-pos[a]).cross(pos[d]-pos[a]);
  if(normal.dot(nrm[a]+nrm[b]+nrm[d])>0)swap(b,d);
  index.push_back(a);index.push_back(b);index.push_back(d);
 }
 void quad(int a,int b,int d,int e){
  tri(a,b,d);tri(a,d,e);
 }
 void strip(int prev,int curr,int edges){
  for(int j=0;j<edges;j++)quad(prev+j,prev+j+1,curr+j+1,curr+j);
 }
 void stripwrap(int prev,int curr,int edges){
  for(int j=0;j<edges;j++)quad(prev+j,prev+(j+1)%edges,curr+(j+1)%edges,curr+j);
 }
 void normals(int a,int i,float k=1){
  vector<V> acc(size()-a);
  for(;i<(int)index.size();i+=3){
   int f=index[i],b=index[i+1],c=index[i+2];V n=(pos[c]-pos[f]).cross(pos[b]-pos[f]);
   acc[f-a]+=n;acc[b-a]+=n;acc[c-a]+=n;
  }
  for(int j=a;j<size();j++)nrm[j]=blend(nrm[j],acc[j-a].normalized(),k).normalized();
 }
};
map<string,Draw> pool;
Draw& layer(string what){return pool[what];}
template<typename T>void dump(FILE *f,const vector<T>&v){if(!v.empty())fwrite(v.data(),sizeof(T),v.size(),f);}
void save_scene(string name){
 const char *p=getenv("P");if(!p)p="Pier03";
 string file=string(p)+"/world/"+name+".geo";
 FILE *f=fopen((file+".part").c_str(),"wb");
 if(!f){perror("open");exit(1);}
 u32 sum=0;
 for(auto &[what,a]:pool){
  if(a.index.empty())continue;
  u32 h[]={u32(what.size()),u32(a.pos.size()),u32(a.index.size())};
  fwrite(h,4,3,f);fwrite(what.c_str(),1,what.size(),f);
  dump(f,a.pos);dump(f,a.nrm);dump(f,a.col);dump(f,a.uv);dump(f,a.aux);dump(f,a.index);
  sum+=a.index.size()/3;
  fprintf(stderr,"%s %d K triangles\n",what.c_str(),int(a.index.size()/3000));
 }
 fprintf(stderr,"Total %d K, %.1f MiB\n",sum/1000,ftell(f)/1048576.);
 fclose(f);rename((file+".part").c_str(),file.c_str());
 pool.clear();
}
void ball(Draw&a,V center,V rad,V tint,int slices=12,int seg=7,V axis=up,float wind=0.f,V topcolor=V{-1,0,0},float exponent=1.f){
 axis=axis.normalized();
 V tangent=(abs(axis.x)>.96f?fr:rt).cross(axis).normalized(),bitan=tangent.cross(axis);
 for(int j=0;j<=seg;j++){
  int base=a.size();
  float v=j/float(seg), t=(v-.5f)*pi;
  float y=spow(sinf(t),exponent),r0=max(.0005f,spow(cosf(t),exponent));
  for(int i=0;i<slices;i++){
   float u=i/float(slices),phi=u*tau;
   float x=spow(cosf(phi),exponent)*r0,z=spow(sinf(phi),exponent)*r0;
   V n=tangent*(x/rad.x)+axis*(y/rad.y)+bitan*(z/rad.z);
   a.p(center+tangent*(rad.x*x)+axis*(rad.y*y)+bitan*(rad.z*z),n,
    (topcolor.x<0?tint:blend(tint,topcolor,v)),u,v,wind);
  }
  if(j)a.stripwrap(base-slices,base,slices);
 }
}
struct Knot{
 V p;float r;
 Knot operator+(Knot a)const{return{p+a.p,r+a.r};}
 Knot operator-(Knot a)const{return{p-a.p,r-a.r};}
 Knot operator*(float t)const{return{p*t,r*t};}
};
vector<Knot> spline(const vector<Knot>&k,int samples=3){
 vector<Knot> out;int n=k.size();
 for(int i=0;i<n-1;i++){
  auto a=k[max(0,i-1)],b=k[i],c=k[i+1],d=k[min(i+2,n-1)];
  for(int j=0;j<samples;j++){
   float t=float(j)/samples;
   out.push_back(b+(c-a)*(.5f*t)+(a*2.f-b*5.f+c*4.f-d)*(.5f*t*t)+(b*3.f-a-c*3.f+d)*(.5f*t*t*t));
  }
 }
 out.push_back(k.back());return out;
}
void limb(Draw&a,const vector<Knot>&pts,V col,int segments=7,float wind=0,float end_weight=-1,
          bool bark=false,float bark_phase=0,V top=V{-1,0,0}){
 V side;float len=0;
 int count=pts.size();
 if(end_weight<0)end_weight=wind;
 for(int i=0;i<count;i++){
  auto [p,r0]=pts[i];float t=i/float(count-1);
  r0=max(r0,.00016f);
  auto &prev=pts[max(0,i-1)],&next=pts[min(count-1,i+1)];
  V fwd=(next.p-prev.p).normalized();
  if(!i)side=(abs(fwd.x)>.95f?up:rt).cross(fwd).normalized();
  side=(side-fwd*side.dot(fwd)).normalized();
  V bin=fwd.cross(side);
  if(i)len+=(p-prev.p).len();
  float slope=(prev.r-next.r)/max(.0001f,(next.p-prev.p).len());
  int base=a.size();
  for(int j=0;j<=segments;j++){
   float u=j/float(segments),angle=u*tau;
   float angle_shift=bark?len*.23f:0;
   V out=side*cosf(angle+angle_shift)+bin*sinf(angle+angle_shift);
   V n=out+fwd*slope;
   float radius=r0;
   if(bark){
    float f=angle+bark_phase,s=bark_phase*2.356;
    float dent=.063f*sinf(f*5.f+len*.7f)+.033f*cosf(f*11.f-len*1.43f)+.042f*cosf(f*8.f+s+len*.2f)+.023f*sinf(f*16.f+len*2.);
    radius*=1.f+dent+(n3((p+out*r0)*2.56f)-.5f)*.155f;
   }
   V pos=p+out*radius;
   float loop=bark?float(max(1,int((pts.front().r+pts.back().r)*pi/.97f+.45f))):1;
   a.p(pos,n,(top.x<0?col:blend(col,top,t)),u*loop+bark_phase,len,blend(wind,end_weight,t),r0,t);
  }
  if(i)a.strip(base-segments-1,base,segments);
 }
}
void line(Draw&a,V start,V end,float ro,float r1,V tint,int seg=6,float wind=0.f,float flex=-1){
 limb(a,{{start,ro},{end,r1}},tint,seg,wind,flex);
}
void box(Draw&a,V pos,V dim,V col,float yaw=0){
 V axis[3]={rt.rotY(yaw),up,fr.rotY(yaw)};
 float l[]={dim.x*.5f,dim.y*.5f,dim.z*.5f};
 for(int i=0;i<3;i++)for(int side=-1;side<=1;side+=2){
  V n=axis[i]*side,mid=pos+n*l[i],u=axis[(i+1)%3]*l[(i+1)%3],v=axis[(i+2)%3]*l[(i+2)%3];
  int first=a.size();
  a.p(mid-u-v,n,col);a.p(mid-u+v,n,col,0,1);a.p(mid+u+v,n,col,1,1);a.p(mid+u-v,n,col,1,0);
  a.quad(first,first+1,first+2,first+3);
 }
}
