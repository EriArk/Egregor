// SPDX-License-Identifier: GPL-3.0-or-later
#pragma once
#include "botany.h"
// Curved, folded lamina with independent rim control and a petiole. The midrib is analytical in the shared leaf shader.
void lamina(Draw &a,V origin,V fwd,V surface,float length,float width,V shade,V highlight,
            float arch,float bend,float curl,float wind,int resolution,float scallop=.0,float phase=0){
 fwd=fwd.normalized();
 V side=surface.cross(fwd);
 if(side.l2()<.001f)side=rt.cross(fwd);
 side=side.normalized();
 V normal=fwd.cross(side).normalized();
 int across=resolution>6?4:2;
 float freq=resolution>6?4.25f:2.3f;
 float bias=rr(-.14,.14);
 int base=a.size(),at=a.index.size();
 for(int j=0;j<=resolution;j++){
  int row=a.size();
  float s=j/float(resolution);
  float theta=pi*s;
  float bow=sin(theta)*arch-s*s*bend;
  V p=origin+(fwd*s+normal*bow+side*(bias*s*s))*length;
  float leafwidth=width*powf(max(.0002f,sinf(theta)),.683f)*(1.19f-.36f*s);
  for(int i=0;i<=across;i++){
   float x=i/float(across),u=2*x-1;
   float a0=sin(tau*s*freq+phase+u*.43f);
   float wave=1+scallop*abs(u)*a0;
   float ridge=abs(u)*curl-.14f*u*u+.083*u*a0;
   V pt=p+side*(leafwidth*u*wave)+normal*(leafwidth*ridge);
   V n=normal+fwd*(2*s*bend-arch*pi*cosf(theta))-side*(curl*spow(u,.47)-.28f*u);
   V tint=blend(shade,highlight,ss(.12f+.74f*s+.09f*abs(u)+.065f*a0));
   a.p(pt,n,tint,x,s,wind*(.61f+.39f*s),scallop,phase);
  }
  if(j)a.strip(row-across-1,row,across);
 }
 if(resolution>5)a.normals(base,at,.47f);
}
void leaflet(Draw &a,V start,V end,V normal,float width,V color,float wind,float curvature=.1f){
 V dr=end-start;
 V side=normal.cross(dr).normalized();V n=dr.normalized().cross(side);
 V mid=start+dr*.45f+n*(dr.len()*curvature);
 int i=a.size();
 a.p(start,n,color*.62f,.5,0,wind);
 a.p(mid-side*width,n+side*.18f,color,0,.5,wind);
 a.p(mid+side*width,n-side*.18f,color,1,.5,wind);
 a.p(end,n+dr.normalized()*.24f,color*1.19f,.5,1,wind);
 a.tri(i,i+1,i+2);a.tri(i+1,i+3,i+2);
}
void floret(Draw &a,V pos,V norm,float radius,V color,V bottom,int petals,float wind,int detail,V pollen=V{1.f,.48f,.029f}){
 norm=norm.normalized();
 V u=(abs(norm.z)<.92?fr:rt).cross(norm).normalized(),v=u.cross(norm);
 float phase=rr(0,tau);
 for(int j=0;j<petals;j++){
  float ang=phase+tau*j/petals;
  V f=(u*cosf(ang)+v*sinf(ang)),s=f.cross(norm);
  float len=radius*rr(.85f,1.08f),spread=radius*rr(.84f,1.12f)*sin(pi/petals);
  float incline=rr(.06,.31);
  int steps=detail==2?5:detail==1?3:2;
  for(int i=0;i<=steps;i++){
   int at=a.size();float t=float(i)/steps;
   float pr=powf(max(.012f,sinf(t*pi)),.48f)*(.74f+.38f*t);
   V n=(norm-f*(incline+.17f*cosf(t*pi))).normalized();
   V p=pos+f*(len*(t*.94f+.055f))+norm*(len*(incline*t-.064f*sinf(t*pi)));
   int across=detail>0?2:1;
   for(int k=0;k<=across;k++){
    float b=(k*2.f/across-1.f);
    V center=p+s*(pr*spread*b)+norm*(pr*spread*b*b*.19f);
    a.p(center,n-s*(b*.27f),blend(bottom,color,ss(1.53f*t)),b*.5f+.5f,t,wind);
   }
   if(i)a.strip(at-across-1,at,across);
  }
 }
 if(detail)ball(a,pos+norm*(.119f*radius),V{.235,.16,.235}*radius,pollen,7,4,norm,wind);
 else{
  int s=a.size();
  for(int i=0;i<4;i++){float x=i*tau*.25f;
   a.p(pos+(u*cosf(x)+v*sinf(x)+norm*.39f)*(.3f*radius),norm,pollen,0,0,wind);}
  a.quad(s,s+1,s+2,s+3);
 }
 if(detail==2){
  for(int i=0;i<12;i++){
   V stem=(u*cosf(i*2.4f)+v*sinf(i*2.4f))*rr(.08f,.32f)+norm*rr(.26f,.4f);
   V tip=pos+stem*radius;
   line(a,pos,tip,radius*.021f,radius*.009f,pollen*1.19f,4,wind);
   ball(a,tip,white*(.039f*radius),c(0xf8c147),5,3,up,wind);
  }
 }
}
