// SPDX-License-Identifier: GPL-3.0-or-later
#include "shore.h"
#include "leaf.h"
Draw &stems=layer("stem"),&leafs=layer("herb"),&petals=layer("petal"),&yellow=layer("flower"),
     &fern=layer("fern"),&fronds=layer("fernleaf"),&reeds=layer("reed"),&ivy=layer("ivy"),&little=layer("midgrass");
V plant_shade(float t){return blend(c(0x174525),c(0x556823),t);}
V plant_tip(float t){return blend(c(0x62932e),c(0xb3bf32),t);}

void rosette(V pos,float size,int count,int style=0){
 float rot=r()*tau,ton=r();
 for(int i=0;i<count;i++){
  float k=(i+.5f)/count;
  V ray=dir(rot+i*2.4f);
  float len=size*rr(.62f,1.21f)*(.73f+.32f*sinf(k*pi));
  V out=blend(ray,up,k*.87f+.07f).normalized();
  float width=len*rr(.15,.245);
  if(style==1)width*=1.37f;
  if(style==2)width*=.41f;
  V point=pos+ray*(size*rr(.02,.095));
  float v=ss(ton+rr(-.31,.31));
  V root=plant_shade(v)*rr(.66f,1.02f),tip=plant_tip(v)*rr(.76f,1.08f);
  if(style==3){
   leaflet(little,point,point+out*len,up-ray*.22f,width,tip*.72f,.32f,.17);
  }else{
   float h=(style==2?.169:.195);
   lamina(leafs,point,out,up-ray*.29f+randomdir()*.18f,len,width,root,tip,h,.06f+.044f*k,.31f,
          min(.85f,len*1.4f),style==2?5:style==4?4:8,style==2?.014f:.134f,rot+2.4*i);
  }
 }
}
// Bells with five scalloped petals, green sepals and a separate stamen.
void bell(V spot,V rot,float size,float wind,int q){
 V n=rot.normalized(), a=rt.cross(n).normalized(), b=n.cross(a);
 auto &m=yellow;
 float phase=r()*tau;
 int first=m.size(),beg=m.index.size();
 int rows=q?12:7,steps=q?30:15;
 V low=c(0xf89e26),hi=c(0xffc24f),tip=c(0xffd986);
 for(int j=0;j<=rows;j++){
  float t=float(j)/rows;
  float w=.10f+.216f*stepf(0,.25f,t)+.097f*t+.275f*stepf(.61,1,t);
  int start=m.size();
  for(int i=0;i<steps;i++){
   float s=i/(float)steps,angle=phase+s*tau,petal=cosf(s*tau*5);
   V v=a*cosf(angle)+b*sinf(angle);
   float opening=stepf(.54f,.999f,t);
   float h=t+(.135f*petal-.046f)*opening;
   float breadth=w*(1.f+.036f*petal+.137f*petal*opening);
   V col=blend(blend(low,hi,.55f+.31f*petal),tip,opening);
   V p=spot+(n*h+v*breadth)*size;
   m.p(p,v-n*opening*.42f,col,s,t,wind);
  }
  if(j)m.stripwrap(start-steps,start,steps);
 }
 m.normals(first,beg,.85f);
 V green=c(0x55732a);
 ball(stems,spot,V{.23f,.174f,.23f}*size,green,16,9,n,wind,c(0x8ea532));
 if(q){
  for(int j=0;j<5;j++){
   V d=a*cosf(tau*j/5.f)+b*sinf(tau*j/5.f);
   lamina(leafs,spot-n*size*.11f,n*.66f+d*.53f,d,size*.5f,size*.114f,green,c(0xa3b532),.057,.08,.2f,wind,4);
  }
 }
 for(int k=0;k<3;k++){
  V v=a*cosf(tau*k/3.f)+b*sinf(tau*k/3.f);
  V end=spot+(n*rr(.92,1.13)+v*.17f)*size;
  line(m,spot,end,size*.025f,size*.016f,c(0xffb743),5,wind);
  ball(m,end,V{.054,.111,.054}*size,c(0xe57d06),10,6,n,wind);
 }
}
void lily(V p,V toward,float size,int count,int q=1){
 rosette(p,size*.54f,ir(7,11),2);
 for(int j=0;j<count;j++){
  float k=float(j)/count;float ag=rr(-.54,.54);
  V v=toward.rotY(ag);
  float length=size*rr(.88,1.19)*(1.f-.41f*k);
  float width=length*rr(.28,.53);
  float h=.009f+size*.011f;
  V start=p+v*rr(.02,.081);
  V tip=start+up*(length*.856f)+v*width;
  vector<Knot> knots=spline({{start,h},{start+up*(length*.47f)+v*(width*.121f),h*.83f},{start+up*(length*.87f)+v*(width*.44f),h*.75f},{start+up*length+v*(width*.79f),h*.57f},{tip,h*.39f}},3);
  limb(stems,spline(knots,4),c(0x2d5b1b),q?14:7,0,.42f,false,0,c(0x678424));
  bell(tip,(v*.36f-up+fr*.33f).normalized(),size*rr(.123,.166),.42f,q);
  for(int n=0;n<2;n++){
   V base=knots[6+n].p;
   lamina(leafs,base,v*-1.27f+up*.5f+randomdir()*.5f,up+.6f*fr,length*.267f,.04f*length,c(0x335916),c(0x89a52b),.13,.02,.36,.26f,5);
  }
 }
}
void daisy(V p,float size,int count,int q,float shade=0){
 for(int j=0;j<count;j++){
  float k=ss(.5+r()*.5);
  V base=p+dir(2.4*j)*(.59f*size*r());
  V head=base+up*size*k+dir(j*2.4f)*rr(.01f,.31f)*size;
  float w=size*(q?.014f:.023f);
  if(q>0)line(stems,base,head,w,w*.57f,c(0x6b8829),4,0,.275f);
  else{
   V side=dir(r()*tau)*w;
   int i=stems.size();
   stems.p(base-side,fr,c(0x3e5019));stems.p(base+side,fr,c(0x5a741c));stems.p(head,fr,c(0x809a2d),1,1,.275f);
   stems.tri(i,i+1,i+2);
  }
  V color=blend(c(0xfff8e5),c(0xffb824),shade);
  if(r()<.124f)color=blend(color,c(0xffc1c2),.5);
  V n=(up+fr*.32f+randomdir()*.73f).normalized();
  float radius=size*rr(.097,.16);
  floret(petals,head,n,radius,color,blend(color,c(0xffc056),.54f),ir(5,7),.275f,q);
 }
}
void fern_curl(V p,float len,V toward){
 V u=toward.normalized();
 vector<Knot> pts;
 pts.push_back({p,.019f*len});
 pts.push_back({p+up*.27f*len-u*.065f*len,.015f*len});
 V end=p+up*.65f*len+u*.089f*len;
 pts.push_back({end,.014f*len});
 V center=end+u*len*.151f;
 for(int j=0;j<=25;j++){
  float t=j/25.f;
  float a=t*2.15f*tau;
  float rad=powf(1-t,.87f)*.147f+.006f;
  V pp=center+(-u*cosf(a)+up*sinf(a))*rad*len;
  pts.push_back({pp,.02f*len*(1.f-t*.71f)});
 }
 limb(fern,spline(pts,2),c(0x44691e),7,0,.28f,false,0,c(0xb2c83e));
}
void fernbed(V origin,float size,int count,int q){
 float q0=rr(0,6);
 for(int i=0;i<count;i++){
  V ray=dir(q0+2.41f*i),side=ray.cross(up);
  float h=rr(.45,.96),lean=rr(.36,.99);
  float len=size*rr(.82,1.19);
  int leaves=q?ir(10,14):ir(8,10);
  V tint=blend(c(0x2e681c),c(0x839d26),r());
  vector<Knot> rachis;
  for(int j=0;j<=leaves;j++){
   float t=float(j)/leaves;
   V p=origin+(ray*lean*(t*.22f+t*t*.68f)+up*(h*t+.21f*sinf(t*pi)-.24f*t*t))*len;
   V axis=(ray*lean*(.22f+1.36f*t)+up*(h+.66f*cosf(t*pi)-.48f*t)).normalized();
   rachis.push_back({p,(.011f-.008f*t)*len});
   if(j<2&&j!=leaves)continue;
   V normal=side.cross(axis);
   if(normal.y<0)normal=-normal;
   for(int k=-1;k<=1;k+=2){
    float width=(.142f+.035f*sin(t*pi))*len*powf(1.08f-t,.52f);
    V leaf=(side*(k*.79f)+axis*(.44f+t*.471f)+normal*.06f).normalized();
    V col=blend(tint,c(0xcdda46),t*.57f);
    if(q)lamina(fronds,p,leaf,normal,width*1.1f,len*.036f*(1.21f-t*.64f),tint*.68f,col,.108f,.19f,.19f,.41f*t,4,.14f);
    else leaflet(fronds,p,p+leaf*width,normal,len*.034f,col,t*.41f,.081);
   }
  }
  limb(fern,rachis,c(0x294d14),5,0,.41f,false,0,c(0xb1bf37));
 }
 if(q)fern_curl(origin,1.2f*size,dir(q0+3.3));
}
void cattails(float x,float z,int count,float length){
 for(int j=0;j<count;j++){
  V vec=dir(j*2.4f),p=atbank(x,z)+vec*(rr(.03,.41)*length);
  float h=length*rr(.59,1.23);
  V out=(up+vec*rr(.08,.34)).normalized();
  V head=p+out*h;
  line(reeds,p,head+out*.135f*h,.011f,.005f,c(0x809331),5,0,.42f);
  V amber=blend(c(0x512e17),c(0x966022),r());
  ball(reeds,head-out*length*.035,V{.0225,.113,.0225}*length,amber,9,7,out,.41f,amber*1.35f,.66f);
  for(int k=0;k<4;k++){
   V v=(vec+randomdir()*.81f).normalized();
   lamina(reeds,p,up+v*.5,up*.35f-v,length*rr(.54,.93),rr(.013,.035),c(0x1a4820),c(0xb8be41),.09f,.12,.39,.52,6);
  }
 }
}
void vine(V start,V along,float distance,int steps,float width){
 V p=start;vector<Knot> path;
 V left=along.cross(up).normalized();
 for(int i=0;i<=steps;i++){
  float t=i/(float)steps;
  V pt=start+along*(distance*t)+left*(.041f*sin(t*14));
  pt.y=max(bank(pt.x,pt.z)+.031f,pt.y);
  path.push_back({pt,.011f*(1-.73f*t)});
  for(int j=-1;j<=1;j+=2){
   V out=left*j*.71f+along*.68f+up*rr(-.26,.42);
   float w=width*rr(.66,1.12);
   lamina(ivy,pt,out,up+fr*.24f,2.2f*w,w,c(0x1b4419),blend(c(0x3b6c21),c(0x98b733),r()),.169,.19,.21,.12,5);
  }
 }
 limb(stems,path,c(0x406627),5);
}
void main_meadow(){
 auto root=[](float x,float z){return atbank(x,z)-up*.009f;};
 // The two groups of bells and the fiddlehead at the edge of the lawn.
 rosette(root(2.33,-4.24),.523f,13,0);
 rosette(root(2.7,-3.56),.448f,10,1);
 rosette(root(3.02,-5.74),.61f,17);
 rosette(root(3.26,-4.88),.74f,15);
 rosette(root(1.68,-5.49),.483f,11,2);
 lily(root(1.987,-4.54),V{-.87,0,.4},.759f,3);
 lily(root(1.835,-5.67),V{-1,0,.25},.846f,4);
 lily(root(3.74,-6.51),V{-.9,0,-.12},.745f,4,0);
 lily(root(4.12,-5.63),V{-.6,0,.72},.95f,4,0);
 lily(root(-1.65,-6.29),V{.972,0,-.13},.48f,3,0);
 fernbed(root(3.22,-4.68),.995,11,1);
 fern_curl(root(3.29,-4.68),1.16f,{-1,0,0});
 fernbed(root(2.475,-4.05),.488f,6,1);
 fernbed(root(4.55,-6.88),1.21f,7,0);
 fernbed(root(-1.29,-6.86),.52,5,0);
 fernbed(root(-5.83,-7.2),.66,7,0);
 fernbed(root(-6.16,-6.5),.77,7,0);
 vine({2.4,.138,-4.34},V{.63,.56,-.6},.735,10,.072);
 vine({2.77,.645,-5.02},V{.4,-.63,.74},.63,10,.063);
 vine({2.41,.115,-3.36},V{-.63,.23,.477},.52,8,.072);
 vine({-1.58,.23,-6.415},V{.62,-.46,.49},.59,7,.069);
 daisy(root(1.176,-3.82),.192f,6,1);
 daisy(root(1.13,-3.34),.227f,4,1);
 daisy(root(1.67,-3.55),.196f,3,1);
 daisy(root(.90,-5.64),.22,7,1);
 daisy(root(-1.39,-4.13),.19,5,1);
 daisy(root(-1.33,-3.46),.24,5,1,.7);
 daisy(root(-1.77,-5.96),.237,6,1,.1);
 daisy(root(-.81,-6.23),.168,5,1,.58);
 daisy(root(1.831,-4.93),.269,6,1,.37);
 cattails(2.018,coast(2.018)-.41,7,1.128f);
 cattails(-.67,coast(-.67)-.48,6,1.093f);
 cattails(6.545,coast(6.545)-.54,9,1.53f);
 cattails(-7.88,coast(-7.88)-.25,9,1.61f);
 for(int i=0;i<96;i++){
  float x=rr(-1.99,6.62),z=coast(x)+rr(.11f,1.32f);
  V p=root(x,z);
  rosette(p,rr(.136,.39),ir(5,9),r()<.6?3:4);
  if(i%3==0)daisy(p,rr(.152,.31),ir(2,5),0,r()<.71f?.92:.16);
 }
 for(int j=0;j<170;j++){
  float x=rr(-2.07,7.81),z=rr(-6.9,1.82);
  if(abs(x)<1.05&&r()<.97)continue;
  float radius=rr(.105,.29);
  V at=root(x,z);
  if(j%3==0)daisy(at,radius,ir(2,4),0,rr(.62,1));
  if(r()<.69f||x>2)rosette(at,radius*.84f,ir(4,9),j%5==0?4:3);
 }
 for(int j=0;j<218;j++){
  float x=rr(-11.59,-5.67),z=rr(-8.58,4.35);
  auto at=root(x,z);
  float radius=rr(.124,.485);
  rosette(at,radius,ir(4,9),r()<.83?3:4);
  if(r()<.195)daisy(at,radius*.882f,ir(2,5),0,r()>.23f?.77:.13);
 }
 for(int i=0;i<680;i++){
  float x=rr(-18,18),z=rr(-15,16);
  if(z<coast(x)||abs(x-trail(z))<2.15f||((x<5&&x>-7)&&z<=4.1f))continue;
  float size=rr(.27,1.16);
  V p=root(x,z);
  if(i%7==0)daisy(p,size*.67f,ir(3,6),0,r());
  rosette(p,size,ir(4,12),3);
 }
}
int main(){
 roller.seed(43412);
 main_meadow();
 save_scene("meadow");
}
