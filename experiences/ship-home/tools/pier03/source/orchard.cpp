// SPDX-License-Identifier: GPL-3.0-or-later
#include "shore.h"
#include "leaf.h"
Draw &bark=layer("trunk"),&twig=layer("twig"),&leaves=layer("leaf"),&crown=layer("leafwide"),
     &bloom=layer("blossom"),&fruit=layer("apple"),&moss=layer("moss");
void apple(V origin,float radius,V tilt=V{.08f,-1.f,0},int lod=2){
 V u=tilt.normalized();
 V center=origin+u*(radius*1.61f),a=u.cross(fr).normalized(),b=a.cross(u);
 float r0=rr(0,tau);
 V sunny=c(0xe95017),pale=c(0xffb333),red=c(0xb52016),dark=c(0x6d1713);
 if(r()<.29f){sunny=c(0xe15713);red=c(0xd34013);}
 if(lod==0){ball(fruit,center,V{1.f,1.02f,1.f}*radius,red,8,5,-u,.283f,sunny);return;}
 auto &m=fruit;
 int steps=lod==2?26:14,slices=lod==2?33:16;
 int base=m.size(),idx=m.index.size();
 for(int j=0;j<=steps;j++){
  int row=m.size();
  float v=j/float(steps),t=(v-.5f)*pi,y=sinf(t);
  float rad=max(.0001f,cosf(t));
  for(int i=0;i<slices;i++){
   float s=float(i)/slices,x=tau*s;
   float ribs=cosf(x*5+r0)*.025f;
   V outward=a*cosf(x)+b*sinf(x);
   float width=(.963f-.103f*y+ribs)*rad;
   float yy=y*(1.08f-.253f*powf(abs(y),13.f))+ribs*y*.52f;
   V p=center+(outward*width+u*yy)*radius;
   float striation=.048f*sinf(x*22.f+y*4.f)+.04f*cosf(x*14.f+y);
   float val=ss(.5f+.49f*sin(x+r0)+striation+.25f*y);
   V skin=blend(red,blend(sunny,pale,stepf(.6,1,val)),val);
   skin=blend(skin,dark,stepf(.81f,1.f,abs(y))*.52f);
   m.p(p,outward*width+u*y,skin,s,v,.283f);
  }
  if(j)m.stripwrap(row-slices,row,slices);
 }
 m.normals(base,idx,.92f);
 V stemtop=center-u*(radius*.81f);
 limb(twig,{{origin,.078f*radius},{blend(origin,stemtop,.5f)+a*radius*.18f,.056f*radius},{stemtop,.041f*radius}},c(0x704321),6,.283f);
 lamina(leaves,origin+u*.24f*radius,(a+u*.35f),up*.7f+fr*.63f,1.48f*radius,.48f*radius,c(0x345318),c(0x90a124),.083,.18,.24,.32f,5);
}
void blossom(V pos,V axis,float size){
 axis=axis.normalized();
 V origin=pos+axis*size*.61f;
 line(twig,pos,origin,size*.061f,size*.041f,c(0x5c6725),5,.5f);
 floret(bloom,origin,axis,size,blend(c(0xffeee2),c(0xf8acc1),rr(.0,.54)),c(0xf1938d),5,.5f,size>.083f?2:1);
 for(int j=0;j<ir(1,3);j++){
  V f=(axis+randomdir()*1.5f).normalized();
  V end=pos+f*(size*1.08f);
  ball(bloom,end,V{.183f,.237f,.183f}*size,c(0xe56366),8,5,f,.46,c(0xf7d3db));
  line(twig,pos,end,size*.038f,size*.029f,c(0x5f7b26),4,.46f);
 }
}
void wood(vector<Knot> line,int quality=2){
 vector<Knot> sp=spline(line,quality==3?8:quality==2?5:3);
 int t=bark.size(),i=bark.index.size();
 limb(bark,sp,blend(V{1,.925,.81},V{1,.955,.912},r()),quality==3?42:quality==2?27:12,.0f,.0f,true,rr(0,1));
 bark.normals(t,i,quality>1?.78f:.44f);
 if(quality>=2){
  // Raised ridges of old bark follow the grain.
  for(int j=0;j<(quality==3?19:6);j++){
   float angle=r()*tau;
   int a=ir(0,int(sp.size()*.55f)),b=min(int(sp.size()-1),a+ir(4,int(sp.size()*.84f)));
   vector<Knot> fold;
   V ref;
   for(int k=a;k<=b;k++){
    auto [p,rad]=sp[k];
    V v=(sp[min((int)sp.size()-1,k+1)].p-sp[max(0,k-1)].p).normalized();
    if(k==a)ref=v.cross(abs(v.x)>.89?up:rt).normalized();
    ref=(ref-v*ref.dot(v)).normalized();
    float phase=angle+.24f*sin(k*.38f+j)+.02f*k;
    V n=ref.rot(v,phase);
    fold.push_back({p+n*rad*.924f,rad*.123f*(.1f+.96f*sinf(pi*(k-a)/(b-a)))});
   }
   if(fold.size()>1)limb(bark,fold,V{.82f,.76f,.74f},7,0,0,true,rr(0,1));
  }
 }
}
void sprout(V base,V f,float reach,int count,float breadth,int lod=1,bool blossom_ok=false){
 V top=base+f*reach;
 V b=(up+randomdir()*.53f)*.14f;
 V mid=base+(f*.46f+b)*reach;
 if(lod>0)limb(twig,{{base,reach*.023f},{mid,reach*.017f},{top,.005f}},c(0x644720),5,.08,.53);
 V a=(abs(f.z)>.91f?up:fr).cross(f).normalized();
 V v=a.cross(f);
 float ang=r()*tau;
 V mid_col=blend(c(0x526415),c(0x97a92d),r());
 if(r()<.28f)mid_col=c(0x3d6419);
 for(int j=0;j<count;j++){
  float t=.06f+.93f*j/(count-1.f);
  V start=base+(f*t+b*sinf(t*pi))*reach;
  float phase=j*2.43f+ang;
  V lateral=a*cosf(phase)+v*sinf(phase);
  V out=(f*(.32f+.42f*t)+lateral*.92f-up*.31f).normalized();
  V face=(up*.96f+lateral*.4f+randomdir()*.54f).normalized();
  float len=rr(.657f,1.20f)*breadth,width=len*rr(.242f,.349f);
  V tint=mid_col*rr(.81,1.31);
  if(lod>0)lamina(leaves,start,out,face,len,width,tint*.55f,tint*1.22f,.13f,.163f,.32f,.36f+.25f*t,lod==2?11:7,.038f,ang);
  else {
    if(start.z>-9.04f && start.y<5.31f && start.x> -7.02f)lamina(crown,start,out,face,len,width,tint*.62f,tint*1.31f,.08f,.134f,.27f,.55f,4);
    else leaflet(crown,start,start+out*len,face,width*1.09f,tint,.61f);
  }
 }
 if(blossom_ok&&r()<.22f)blossom(top,randomdir()*.68f+fr*.55f-up*.51f,.067f*rr(.65,1.18));
}
void tuft(V center,V rad,int amount,int lod=0){
 for(int j=0;j<amount;j++){
  V v=randomdir();
  V start=center+(v*rad)*rr(.12,.74);
  V f=(v+randomdir()*.44f).normalized();
  sprout(start,f,rr(.51f,.94f)*rad.x,ir(6,10),rr(.24,.39),lod,lod>0);
 }
}
void foliage(vector<Knot> control,int leaves_count,int q,int quality=1){
 wood(control,quality);
 auto curve=spline(control,6);
 for(int j=0;j<leaves_count;j++){
  int k=ir(int(curve.size()*.07f),curve.size()-1);
  V f=(randomdir()+up*.10f).normalized();
  float len=rr(.34,.87);
  sprout(curve[k].p,f,len,ir(5,10),rr(.22,.38f),q,q==2);
 }
}
void big_apple(){
 wood({{{-6.82,-.74,-8.66},1.27},{{-6.59,.32,-8.67},.88},{{-6.81,1.37,-8.57},.72},{{-6.77,2.19,-8.32},.68},{{-6.24,2.94,-8.22},.57},{{-5.43,3.46,-8.04},.464},{{-5.26,4.36,-8.24},.427},{{-5.57,5.18,-8.71},.369},{{-5.3,6.1,-8.82},.255},{{-4.3,7.2,-8.25},.079}},3);
 for(int j=0;j<12;j++){
  V start={-6.68,.18,-8.66};
  V d=dir(tau*j/12.f+.27f);
  V goal=start+d*rr(1.47f,2.93f);
  goal.x=min(-5.76f,goal.x);
  goal.y=bank(goal.x,goal.z)-.095f;
  V mid=start+d*rr(.72,1.2);
  mid.x=min(-5.92f,mid.x);
  mid.y=max(bank(mid.x,mid.z)+.088f,-.11f);
  wood({{start+up*rr(.79,1.44),.33},{start+d*.57f+up*.41f,.41},{mid,.284},{goal,.058}},2);
 }
 wood({{{-6.4,2.78,-8.29},.435},{{-5.62,3.26,-8.11},.359},{{-4.82,3.47,-7.94},.303},{{-4.32,3.4,-7.83},.246},{{-3.71,3.57,-7.64},.233},{{-3.24,4.027,-7.22},.19},{{-2.7,4.067,-6.9},.134},{{-1.83,3.972,-6.85},.084},{{-.97,4.26,-6.97},.029}},3);
 wood({{{-6.6,2.36,-8.6},.53},{{-7.08,3.82,-8.98},.435},{{-8.17,4.62,-9.2},.33},{{-9.5,5.19,-9.29},.18},{{-11.31,5.63,-9.73},.05}},2);
 wood({{{-6.46,2.85,-8.57},.425},{{-6.07,4.26,-9.6},.317},{{-6.67,4.87,-10.74},.24},{{-6.8,5.4,-12.28},.153},{{-6.24,5.94,-12.94},.049}},2);
 wood({{{-6.66,2.38,-8.53},.49},{{-7.4,3.2,-7.34},.37},{{-7.34,4.2,-6.68},.243},{{-8.6,4.94,-6.24},.17},{{-9.17,5.89,-5.78},.079}},2);
 wood({{{-5.46,4.12,-8.02},.291},{{-4.46,5.34,-7.7},.218},{{-3.7,5.33,-6.9},.181},{{-3.08,5.5,-6.29},.123},{{-2.23,5.87,-5.4},.034}},2);
 // Fruit-laden spurs traced against the summer sky.
 foliage({{{-4.46,3.45,-7.86},.132},{{-4.17,3.83,-7.6},.088},{{-3.93,4.1,-7.62},.036},{{-3.48,4.21,-7.21},.01}},9,1);
 foliage({{{-5.29,4.64,-8.18},.135},{{-5.16,4.3,-7.56},.087},{{-4.76,4.12,-7.38},.046},{{-4.53,4.28,-7.06},.023}},8,1);
 foliage({{{-4.07,3.44,-7.69},.113},{{-3.61,3.43,-7.48},.071},{{-3.23,3.21,-7.34},.043},{{-2.85,3.16,-7.09},.019}},8,1);
 foliage({{{-2.91,4.02,-6.95},.094},{{-2.62,3.91,-6.78},.068},{{-2.32,3.58,-6.99},.039},{{-1.61,3.43,-6.81},.016}},8,1);
 foliage({{{-2.28,3.92,-6.96},.083},{{-1.69,3.88,-6.93},.05},{{-.986,3.75,-7.18},.026},{{-.58,3.73,-7.56},.015}},6,1);
 foliage({{{-2.06,4.1,-6.88},.063},{{-1.25,4.01,-6.72},.054},{{-.51,4.11,-6.64},.03},{{.09,4.15,-6.56},.017},{{.57,4.06,-6.7},.008}},11,1);
 foliage({{{-5.26,4.47,-8.1},.117},{{-5.18,4.22,-7.44},.089},{{-5.54,3.95,-7.15},.031},{{-5.79,3.83,-7.11},.009}},5,1);
 // The leading edge of the canopy is hand posed.
 sprout({-.63,3.84,-7.54},{.34,-.42,-.21},.44,8,.28,2,true);
 sprout({-.78,4.09,-6.81},{-.19,-.81,.15},.59,9,.33,2,true);
 sprout({-1.08,3.957,-6.71},{.66,-.55,.15},.5,6,.3,2,true);
 sprout({-1.81,3.67,-6.86},{.52,-.44,-.22},.59,6,.28,2,true);
 sprout({-.99,4.02,-6.66},{.92,-.33,-.05},.98,9,.32,2,true);
 sprout({-.13,4.19,-6.81},{.96,-.18,-.23},.95,11,.30,2,true);
 sprout({-1.79,3.69,-6.98},{.69,-.71,-.26},.65,8,.29,2,true);
 sprout({-3.31,3.39,-7.32},{.84,-.49,.11},.66,8,.32,2,true);
 apple({-5.09,4.23,-7.32},.214,{.31,-1,.17});
 apple({-4.63,4.14,-7.28},.172,{-.25,-1,.14});
 apple({-4.02,4.09,-7.31},.197,{-.36,-1,.13});
 apple({-3.88,4.02,-7.2},.169,{.49,-1,.23});
 apple({-3.136,3.32,-7.06},.163,{.34,-1,.25});
 apple({-3.21,3.3,-7.11},.139,{-.48,-1,.11});
 apple({-5.64,3.93,-7.14},.223,{-.23,-1,.12});
 blossom({-4.65,4.01,-7.13},{.06,-.374,1},.184);
 blossom({-3.05,3.18,-6.97},{.26,-.321,1},.128);
 blossom({-2.79,3.24,-7.02},{.2,-.44,1},.083);
 blossom({-5.68,3.81,-7.09},{.58,-.41,1},.135);
 vector<V> heads={{-5.6,6,-9.53},{-4.89,6.97,-8.78},{-6.68,5.89,-11.32},{-7.87,5.5,-12.21},{-9.2,5.75,-10.26},{-8.6,5.3,-8.37},{-10.39,5.87,-9.33},{-8.95,5.18,-6.5},{-6.59,5.29,-6.22},{-4.39,5.15,-6.3},{-2.75,5.38,-6.43},{-3.54,5.07,-8.0},{-1.52,5.07,-6.57},{-6.28,5.8,-7.67},{-6.18,6.12,-12.69}};
 for(int i=0;i<(int)heads.size();i++){
  V p=heads[i],rad=V{1.61,1.21,1.49}*rr(.78,1.13);
  if(i==12||i==11||i==10)rad.y*=.75;
  tuft(p,rad,68,0);
  for(int j=0;j<6;j++){
   V v=(randomdir()+up*.26f).normalized();
   V tip=p+v*rad;
   limb(twig,{{p,.046f},{p+v*rad*.52f+randomdir()*.22f,.031f},{tip,.013f}},c(0x533419),6,0,.15);
   if(r()<.65)apple(tip,rr(.118f,.184f),V{rr(-.37,.37),-1,.2f},1);
   sprout(tip,v,.71f,7,.3f,0);
  }
 }
}
#include "bough.h"
int main(){
 roller.seed(2174);
 big_apple();ivyroots();
 // Narrow hanging flowering boughs break up the dark shelf of the main limb.
 roller.seed(976749u);
 for (auto q:vector<V>{{-5.57,3.676,-6.952},{-4.88,4.007,-6.76},{-4.52,3.844,-6.92},{-3.188,3.17,-6.828},{-2.87,3.368,-6.95},{-2.49,3.682,-7.09},{-2.17,3.719,-6.77}}){
  V b=q+up*.21f-fr*.088f;
  line(twig,b,q,.019,.008,c(0x4e381a),6,.33);
  for (int col=0;col<2;col++){
   V u=q+V{rr(-.22,.24),rr(-.092,.166),rr(-.11,.11)};
   line(twig,q,u,.012,.005,c(0x674312),6,.34);
   blossom(u,fr*.91f-up*.33f+randomdir()*.22f,rr(.056,.106));
  }
  sprout(q,fr*.45f+rt*.65f,.28,6,.184f,2);
 }
 // Soft backlit leaf sprays seen through the fork to the low sun.
 for (int i=0;i<46;i++){
  V org=V{rr(-7.9,-5.66),rr(3.47,4.23),rr(-10.29,-8.65)};
  V to=(randomdir()*.9f+rt*.44f-up*.18f).normalized();
  sprout(org,to,rr(.45,.86),ir(5,9),rr(.19,.35),1,true);
 }

 for (auto& [label,mesh] : pool){
  for(auto &pt:mesh.pos) {
   pt.x-=.863f*stepf(3.88f,1.506f,pt.y);
   pt.y+=.094f*stepf(-5.01,-2.68,pt.x);
   // Thin the lower boughs, leave a glade between the two flowering stems.
   float part=stepf(-5.66f,-6.15f,pt.z)*stepf(-9.93f,-8.81f,pt.z);
   float i=stepf(-6.4f,-5.51f,pt.x)*stepf(-2.12f,-3.15f,pt.x);
   float bottom=stepf(3.31f,2.83f,pt.y)*stepf(1.89f,2.48f,pt.y);
   pt.y+=part*i*bottom*.171f;
   if (label=="leaf"||label=="leafwide"||label=="blossom"||label=="apple"||label=="twig"){
    V mid={-4.22f,3.93f,-7.28f};
    V d={pt.x-mid.x,pt.y-mid.y,0};
    float brush=stepf(.72f,.16f,d.len())*part;
    pt+=d*brush*.62f;
   }
  }
 }
 roller.seed(74276);dapple();
 save_scene("orchard");
}
