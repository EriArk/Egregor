// SPDX-License-Identifier: GPL-3.0-or-later
#pragma once
#include "botany.h"
float coast(float x){
 // Coves on either side of the footpath. A bed of flat rocks runs out into the water.
 return -7.28f-.62f*sinf(x*.62f-1.3f)-.26f*cosf(x*1.58f-.87f)
       -.94f*stepf(2.4f,5.7f,x)-.81f*stepf(-3.6f,-6.4f,x)
       -6.0f*stepf(8.f,17.8f,x)-8.5f*stepf(-10.5f,-20.f,x)
       -9.f*stepf(16.f,30.f,abs(x))+.39f*(n3(x*1.49f,3.4f)-.5f);
}
float trail(float z){return -3.8f+stepf(4.1f,19.f,z)*2.14f*sinf(z*.311f+.45f);}
float bank(float x,float z){
 float d=z-coast(x);
 if(d<-3.f)return -1.7f;
 float tuft=stepf(-1.71f,.58f,d), swell=stepf(1.5f,4.12f,x);
 float wild=max(stepf(-5.6f,-7.8f,x),swell);
 float high=stepf(6,22,abs(x))+stepf(4,25,z);
 float headland=high*(1.2f+5.3f*fbm(V{x*.1f,z*.1f,2.3}));
 float mound=wild*(.116f+.081f*sinf(.62f*x+z*.91f)+.112f*(n3(z*1.2f,x*.8f)-.5f))+.07f*sinf(1.2f*x-.91f*z);
 mound+=stepf(-6.4f,-10.5f,x)*stepf(-8.f,-5.2f,z)*.53f;
 float path=blend(stepf(-2.07f,-1.69f,x)+stepf(-5.49f,-5.86f,x),1.f,stepf(3.62f,4.33f,z));
 float clear=1.-stepf(.75,1.96f,abs(x+.34f));
 float fuzz=(n3(x*5.f,z*5.f)-.5f)*.039f+(n3(x*12,z*12)-.5f)*.022f;
 return blend(-1.21f,-.032f+headland+fuzz+
    blend(-.265f,mound*(1.f-.81f*clear),path)+stepf(1.38f,0,d)*(.027f+.048f*n3(x*1.45f,z)),tuft);
}
V atbank(float x,float z){return{x,bank(x,z),z};}
void ground(){
 Draw &a=layer("sward");
 // Uneven spacing, with finer subdivision through the playable lawn.
 vector<float> xs,zs;
 for(float x=-55.f;x<55;){
  xs.push_back(x);x+=.101f+.746f*stepf(4,19,abs(x));
 }
 for(float z=-34;z<46;){
  zs.push_back(z);z+=.102f+.84f*stepf(6,20,abs(z+3));
 }
 for(int j=0;j<(int)zs.size();j++){
  int base=a.size();
  for(float x:xs){
   float z=zs[j],y=bank(x,z);
   float relief=fbm(V{x*.61f,z*.61f,6.4f});
   V color=blend(c(0x375419),c(0x9b9b27),stepf(.27,.79,relief));
   color=blend(color,c(0x674929),.58f*stepf(-1.78f,-2.3f,x)*stepf(-5.82f,-5.f,x));
   color=blend(color,c(0xdfaf76),stepf(1.84f,.99f,abs(x-trail(z))-.152f*(relief-.5f))*stepf(3.72f,4.0f,z));
   color=blend(c(0x806852),color,stepf(-.43f,-.04f,y));
   a.p({x,y,z},up,color,x*.62f,z*.62f);
  }
  if(j)a.strip(base-xs.size(),base,xs.size()-1);
 }
 a.normals(0,0);
}
void boulder(Draw& a,V center,V scale,float yaw,float seed,int circum,int rings,float patina,bool squarish=false){
 int start=a.size(),at=a.index.size();float exponent=squarish?.64f:rr(.72,.94);
 V point=V{rr(-.24,.24),0,rr(-.26,.26)};
 V cv=blend(c(0x9a897f),c(0xe0c1a1),r());
 V q0={rr(1.f,5.f),rr(3,32),seed};
 float beach=stepf(-.25f,-.47f,center.y);
 for(int j=0;j<=rings;j++){
  int base=a.size();
  float t=pi*(j/(float)rings-.5f);
  float h=spow(sinf(t),exponent),sigma=max(.00001f,spow(cosf(t),exponent));
  for(int i=0;i<circum;i++){
   float ang=tau*i/circum;
   V u{spow(cosf(ang),exponent)*sigma,h,spow(sinf(ang),exponent)*sigma};
   float facet=fbm(q0+u*1.5f)-.5f;
   float cracks=n3(u*7.92f+q0)-.5f;
   V p=(u*(1.f+facet*.51f+cracks*.083f))+point*u.y;
   p.y+=.176f*p.x-.078f*p.z+.09f*(n3(u*4.17f)-.5f);
   V pt=(p*scale).rotY(yaw)+center;
   V n=V{u.x/scale.x,u.y/scale.y,u.z/scale.z}.rotY(yaw);
   a.p(pt,n,cv*(.85f+facet*.31f),u.x,u.z,0,patina,beach);
  }
  if(j)a.stripwrap(base-circum,base,circum);
 }
 a.normals(start,at,.86f);
}
void stone(V p,V scale,int quality=1,float moss=1){
 boulder(layer("boulder"),p,scale,rr(-1.4,1.4),rr(-3,48),quality==3?50:quality==2?20:quality==1?12:7,quality==3?30:quality==2?14:quality==1?8:4,moss);
}
void stones(){
 stone({2.8f,.138f,-5.05f},{.69,.543,.72},3,1);
 stone({2.04f,.07f,-5.02f},{.32,.275,.30},2,.74f);
 stone({3.32f,.08f,-4.69f},{.53,.41,.5},2,1.f);
 stone({2.06f,.016f,-3.41f},{.47,.31,.48},3,.79f);
 stone({2.64f,-.07f,-3.73f},{.52,.21,.36},2,.85f);
 stone({-1.32f,-.057f,-6.64f},{.35,.31,.35},2,1.f);
 stone({-1.91f,-.015f,-6.28f},{.227f,.232,.36},2,.77f);
 for(int i=0;i<13;i++){
  float x=rr(-6.45,-5.77),z=rr(-8,-2);
  stone(atbank(x,z)+up*.06f,V{.49,.34,.51}*rr(.35,.89),2,1);
 }
 for(int i=0;i<112;i++){
  float x=rr(-16,17),z=coast(x)+rr(-1.4,.23f);
  float size=rr(.16,.63);
  if(x<-1.92&&x>-5.67)continue;
  V p=atbank(x,z);
  p.y=clamp(p.y-.13f,-.73f,.02f);
  stone(p,V{rr(.81,1.47),rr(.52,1.01),rr(.85,1.35)}*size,1,rr(.44,.97));
 }
 for(int i=0;i<240;i++){
  float x=rr(-32,30),z=rr(-22,23);
  if(z>2.8&&abs(x-trail(z))<3.28)continue;
  if((z<3&&abs(x)<7.65)||z<coast(x)-1.f)continue;
  float s=rr(.31,1.7);
  stone(atbank(x,z)-up*(s*.27f),V{s*1.29f,s*.86f,s},1,.78f);
 }
 for(int i=0;i<505;i++){
  float x=rr(-2.22,7),z=coast(x)+rr(-1.6,1.1);
  float s=rr(.031,.17);
  stone(atbank(x,z),V{s*1.33f,s*.71f,s},0,.63f);
 }
}
// Tapered, folded ribbons. Normals bend toward the sky for soft lawn shading.
void grass_blade(Draw &a,V p,V v,float h,float w,V shade,V tip,float curvature,int detail=0){
 V side=v.cross(up);
 V lean=v*curvature*1.3f+V{.08f,0,-.04f};
 V bot=p+up*(h*.07f);
 V top=p+(up+lean)*h;
 V n=(up*.73f+v*.60f).normalized();
 V n2=(up+v*.28f).normalized();
 int j=a.size();
 float bend=min(1.f,2.18f*h);
 a.p(bot-side*w,n,shade,.0,.0);
 a.p(bot+side*w,n,shade,1,.0);
 if(detail){
  V mid=blend(bot,top,.53f)+up*(h*.112f)-v*(h*.157f);
  a.p(mid-side*(w*.68f),n*.65f+up*.37f,blend(shade,tip,.58f),.18,.55,bend*.4f);
  a.p(mid+side*(w*.68f),n*.55f+up*.48f,blend(shade,tip,.69f),.82,.55,bend*.4f);
  a.quad(j,j+1,j+3,j+2);j+=2;
 }
 a.p(top,n2,tip,.5f,1,bend);
 a.tri(j,j+1,j+2);
}
void grass(){
 for(int i=0;i<87530;i++){
  int zone=i<44500?0:i<64400?1:i<73100?2:3;
  float x,z;
  if(zone==0){x=rr(-2.05,4.85);z=rr(-8.49,.5);}
  else if(zone==1){x=rr(-11,11);z=rr(-9.91,6.24);}
  else if(zone==2){x=rr(-2,6.42);z=coast(x)+rr(0,1.6f);}
  else{x=rr(-18,19);z=rr(-15,16);}
  if(x< -1.97&&x> -5.61&&z<3.6)continue;
  V p=atbank(x,z);
  if(p.y<-.15||(z>3.91f&&abs(x-trail(z))<1.52f))continue;
  float edge=1-stepf(.48,1.36,z-coast(x));
  float distant=stepf(4,16,abs(x)+max(0.f,z-1));
  float roughness=stepf(1,2.41,abs(x+.39))+edge;
  float patch=fbm(V{x*1.74f,z*1.74f,2.16f}),var=n3(x*3.8,z*3.8,1.3f);
  float scale=rr(.62,1.22)*(.72f+.67f*var)*(.62f+patch);
  float h=(.072f+.036f*roughness+.146f*distant)*scale;
  float w=(.0087f+.0041f*roughness+.021f*distant)*rr(.77f,1.38f);
  float response=ss(.43f*patch+.57f*var+rr(-.24,.24));
  V base=blend(c(0x10200f),c(0x344217),response);
  V tip=blend(c(0x3c6522),c(0x9caa33),response)*rr(.71,1.14);
  if(r()<.12)tip=blend(tip,c(0xc8b957),.69f);
  float start=r()*tau;
  int num=zone==0?ir(2,4):ir(2,5);
  Draw &a=layer(zone==0||zone==2?"grass":"field");
  for(int j=0;j<num;j++){
   V v=dir(start+j*tau/num+rr(-.4,.4));
   grass_blade(a,p-up*.017f+v*(w*rr(.13,2.45)),v,h*rr(.56,1.31),w,base,tip,rr(.084,.68),(zone==0||zone==2)&&r()<.69);
  }
 }
}
