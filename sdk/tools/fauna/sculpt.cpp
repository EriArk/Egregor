// SPDX-License-Identifier: GPL-3.0-or-later
// Offline surface nets for the SDK. +Z forward, Y up, metres.
#include <vector>
#include <cmath>
#include <algorithm>
#include <cstdio>
using namespace std;
struct V{
 float x,y,z;
 V operator+(V b)const{return{x+b.x,y+b.y,z+b.z};}
 V operator-(V b)const{return{x-b.x,y-b.y,z-b.z};}
 V operator*(float k)const{return{x*k,y*k,z*k};}
 float len()const{return sqrtf(x*x+y*y+z*z);}
 V unit()const{return *this*(1/len());}
};
float sq(float t){return t*t;}
float merge(float a,float b,float k){
 return min(a,b)-sq(max(0.f,k-fabs(a-b)))*.25f/k;
}
float egg(V p,V c,V r){
 auto q=p-c;return (V{q.x/r.x,q.y/r.y,q.z/r.z}.len()-1)*min({r.x,r.y,r.z});
}
float face(V p){
 p.x=fabs(p.x);
 float d=egg(p,{0,0,0},{.225f-.14f*p.y,.197,.193});
 d=merge(d,egg(p,{.125,-.063,.063},{.114,.096,.118}),.053);
 d=merge(d,egg(p,{.015,-.078,.166},{.087,.066,.087}),.045);
 for(int j:{0,1}){
  V q=p-V{.215f-j*.009f,-.069f-j*.043f,.041};
  q.y-=q.x*(.3f-.39f*j);
  float w=clamp(1.f-q.x*10,.14f,1.5f);
  d=merge(d,egg(q,{0,0,0},{.071f-j*.009f,.037f*w,.06f*w}),.027);
 }
 d=merge(d,egg(p,{.099,.007,.144},{.051,.052,.039}),.009);
 return d;
}
float body(V p){
 float side=p.x<0?-1:1;
 p.x=fabs(p.x);
 float d=egg(p,{0,.334,-.06},{.165,.157,.324});
 d=merge(d,egg(p,{0,.33,.155},{.149,.194,.146}),.071);
 d=merge(d,egg(p,{0,.318,-.24},{.165,.175,.163}),.083);
 for(int i:{-1,1}){
  bool hind=i==-1;
  float z=.187*i-.025+side*.026*i;
  V q=p-V{.093,.0,z};
  q.x+=.048*(q.y-.07);
  q.z-=hind?(.042*sin((q.y-.18)*19)):.025*(q.y-.1);
  float upper=egg(q,{.0,.255,0},{.075,.149,hind?.108f:.071f});
  float l=egg(q,{0,.143,0},{.052,.133,.051});
  float f=egg(q,{.0,.053,.026},{.067,.052,.085});
  for(int j:{-1,0,1})f=merge(f,egg(q,{j*.032f,.04,.082f-.009f*abs(j)},{.027,.034,.038}),.008);
  l=merge(merge(upper,l,.057),f,.038);
  d=merge(d,l,hind?.059:.043);
 }
 return max(d,.004f-p.y);
}
float ear(V p){
 float w=clamp(1.03f-p.y*3.45f,.085f,1.5f);
 float d=egg(p,{0,.085,0},{.111f*w,.191,.067f*w});
 return -merge(-d,egg(p,{0,.079,.077f*w},{.078f*w,.142,.057f*w}),.009);
}
void build(const char *path,float (*shape)(V),V start,int N,float h){
 int stride=N*N,D[3]={1,N,stride};
 V ax[3]={{h,0,0},{0,h,0},{0,0,h}};
 int S=N*N*N;
 vector<float> g(S);vector<int> ids(S,-1);
 vector<V> xyz,n;vector<int> idx;
 auto at=[&](int i){return start+V{float(i%N),float(i/N%N),float(i/stride)}*h;};
 for(int i=0;i<S;i++)g[i]=shape(at(i));
 for(int i=0;i<S;i++){
  if(i%N<1||i/N%N<1||i<stride)continue;
  if(fabs(g[i])>h*5) continue;
  V sum={};int count=0;
  for(int a=0;a<3;a++)for(int b:{0,1})for(int c:{0,1}){
   int t=i-b*D[(a+1)%3]-c*D[(a+2)%3];
   float u=g[t],v=g[t-D[a]];
   if((u<0)==(v<0))continue;
   sum=sum+(at(t)-ax[a]*(u/(u-v)));count++;
  }
  if(!count)continue;
  V p=sum*(1.f/count);
  ids[i]=xyz.size();xyz.push_back(p);
  auto slope=[&](int k){V e=ax[k]*.64f;return shape(p+e)-shape(p-e);};
  n.push_back(V{slope(0),slope(1),slope(2)}.unit());
  for(int a=0;a<3;a++){int v=i-1-N-stride; if((g[v]<0)==(g[v+D[a]]<0))continue;
   int b=D[(a+1)%3],c=D[(a+2)%3];
   if(g[v]<0)swap(b,c);
   for(int j:{i,i-b,i-b-c,i,i-b-c,i-c}){
    if(ids[j]<0){fprintf(stderr,"edge %s %d\n",path,i);exit(1);}idx.push_back(ids[j]);
   }
  }
 }
 auto f=fopen(path,"wb");unsigned x=xyz.size(),m=idx.size();fwrite(&x,4,1,f);fwrite(&m,4,1,f);fwrite(xyz.data(),12,x,f);fwrite(n.data(),12,x,f);fwrite(idx.data(),4,m,f);fclose(f);
 printf("%s: %d\n",path,m/3);
}
int main(){
 build("head.bin",face,{-.31,-.23,-.24},48,.0136);
 build("body.bin",body,{-.26,-.035,-.44},52,.0164);
 build("ear.bin",ear,{-.18,-.13,-.13},32,.014);
}
