// SPDX-License-Identifier: GPL-3.0-or-later
// Offline only. Compile with the Pier03 source directory for botany, shore and
// leaf headers. Read the actual shoots from the film, retaining their poses.
// No game build, save or island is needed to rebuild the mesh library.
#include "shore.h"
#define main pier03_meadow_main
#include "meadow.cpp"
#undef main
#include <stdexcept>
#include "sprays.h"

enum Surface { Leaf, Bark, Petal, Fruit, Stem, Blade, Berry };
enum Species { Apple, Pear, Plum };

template<typename T> void read_n(FILE* file, vector<T>& data, size_t count){
 data.resize(count);
 if(fread(data.data(),sizeof(T),count,file)!=count)throw runtime_error("Incomplete Pier03 mesh");
}

map<string,Draw> original(const string& path){
 FILE *file=fopen(path.c_str(),"rb");
 if(!file)throw runtime_error("Missing "+path);
 map<string,Draw> source;
 u32 h[3];
 while(fread(h,4,3,file)==3){
  vector<char> name;
  read_n(file,name,h[0]);
  auto& a=source[string(name.begin(),name.end())];
  read_n(file,a.pos,h[1]);read_n(file,a.nrm,h[1]);read_n(file,a.col,h[1]);
  read_n(file,a.uv,h[1]);read_n(file,a.aux,h[1]);read_n(file,a.index,h[2]);
 }
 fclose(file);
 return source;
}

// Studio emits independent strips, in vertex order. Re-tessellate down the
// strip and around it, keeping the end rings, UV seams and wind weights.
struct Piece{
 Draw& src;
 int base,first,end=0,last=0,cols=0,rows=0;
 bool wrap=false;
 Piece(Draw& data,int start,int offset):src(data),base(start),first(offset){
  int next=base+1;
  last=first;
  while(last<int(src.index.size()) && src.index[last]<u32(next)){
   for(int i=0;i<3;i++)next=max(next,1+int(src.index[last++]));
  }
  end=next;
  if(last-first<6)return;
  cols=int(*max_element(src.index.begin()+first,src.index.begin()+first+6))-base-1;
  if(cols<2 || (end-base)%cols)throw runtime_error("Unexpected topology");
  rows=(end-base)/cols;
  wrap=last-first==cols*6*(rows-1);
  if(!wrap && last-first!=(cols-1)*6*(rows-1))throw runtime_error("Damaged strip");
 }
 void fit(Draw& result,int width,int height,Surface kind,float gain=1,float size=1)const{
  int x=min(cols,max(2,width)),y=min(rows,max(2,height));
  if(!cols)return;
  V center=(src.pos[base]+src.pos[end-1])*.5f;
  for(int j=0;j<y;j++){
   int row=base+int(roundf(j*float(rows-1)/(y-1)))*cols;
   int start=result.size();
   for(int i=0;i<x;i++){
    int index=row+int(roundf(i*float(cols-!wrap)/(x-!wrap)));
    V pos=src.pos[index];
    if(size!=1)pos=center+(pos-center)*size;
    auto uv=src.uv[index];auto tone=src.col[index];
    result.p(pos,src.nrm[index],tone.color*gain,uv.x,uv.y,tone.a,kind);
   }
   if(!j)continue;
   if(wrap)result.stripwrap(start-x,start,x);
   else result.strip(start-x,start,x-1);
  }
 }
};

template<typename Callback> void parts(Draw& a,Callback callback){
 for(int i=0,k=0;i<a.size();){
  Piece shape(a,i,k);
  callback(shape,a.pos[i]);
  i=shape.end;k=shape.last;
 }
}

void landmark(map<string,Draw>& film,bool far){
 auto& a=layer(far?"mother_far":"mother");
 parts(film.at("trunk"),[&](Piece& s,V){
  float width=s.src.aux[s.base].x;
  if(width<(far?.071f:.016f))return;
  int edges=width>.54f?23:width>.18f?13:7;
  s.fit(a,far?5:edges,max(2,(s.rows+1)/(far?5:2)),Bark);
 });
 parts(film.at("leafwide"),[&](Piece& s,V p){
  float thin=far?.10f:p.y<4.9f?.78f:.43f;
  if(r()<thin)s.fit(a,2,3,Leaf,.97f,far?2.2f:1.29f);
 });
 parts(film.at("leaf"),[&](Piece& s,V){
  if(!far||r()<.22f)s.fit(a,far?2:3,far?3:5,Leaf,.95f,far?1.94f:1.f);
 });
 if(!far){
  parts(film.at("ivy"),[&](Piece& s,V){s.fit(a,2,3,Leaf);});
  parts(film.at("twig"),[&](Piece& s,V p){if(p.y<5.63f)s.fit(a,4,3,Stem);});
  parts(film.at("blossom"),[&](Piece& s,V){
   if(s.cols==5||s.cols==6)return; // individual pollen grains and filaments
   s.fit(a,s.wrap?5:3,4,Petal,1.09f);
  });
 }
 parts(film.at("apple"),[&](Piece& s,V){
  bool close=s.cols>20;
  s.fit(a,far?5:close?15:8,far?4:close?12:6,Fruit);
 });
 // Film's crown and boardwalk are in the same frame. Use the foot as pivot
 // so the same tree can stand on the hill with a different size and heading.
 for(auto& p:a.pos)p=p+V{7.52,0,8.66};
}

// Draw the leading beds straight from the Pier03 Studio plant routines.
// Keep each plant in one piece. The Godot baker surveys the actual height
// of every root as some of the water was deepened to clear the ferry.
void lawn(){
 auto& a=layer("quayside");
 vector<V> roots;
 auto pot=[&](float x,float z,bool wet=false){
  int start=a.size();
  V old=wet?atbank(x,z):V{};
  for(string name:{"flower","stem","fern","fernleaf","reed","herb","petal","midgrass"}){
   auto& d=layer(name);
   parts(d,[&](Piece& s,V){
    if(name=="flower"){if(s.cols>=10)s.fit(a,15,6,Petal);}
    else if(name=="petal")s.fit(a,s.wrap?5:2,3,Petal);
    else if(name=="fernleaf")s.fit(a,2,3,Leaf);
    else if(name=="fern")s.fit(a,4,s.rows/2,Stem);
    else if(name=="stem"){if(!s.wrap)s.fit(a,4,7,Stem);}
    else if(name=="reed")s.fit(a,s.wrap?6:3,5,Stem);
    else s.fit(a,3,4,Leaf);
   });
   d=Draw{};
  }
  for(int j=start;j<a.size();j++){
   a.pos[j]=a.pos[j]-old;
   a.aux[j].y=float(roots.size());
  }
  roots.push_back({x,wet?1.f:0.f,z});
 };
 roller.seed(43412);
 rosette({},.523f,13);pot(2.33,-4.24);
 rosette({},.448f,10,1);pot(2.7,-3.56);
 rosette({},.61f,17);pot(3.02,-4.21);
 rosette({},.74f,15);pot(3.26,-3.78);
 rosette({},.483f,11,2);pot(1.68,-5.49);
 lily({},V{-.87,0,.4},.759f,3);pot(1.987,-4.54);
 lily({},V{-1,0,.25},.846f,4);pot(1.835,-5.67);
 lily({},V{-.9,0,-.12},.745f,4,0);pot(3.74,-4.33);
 lily({},V{-.6,0,.72},.95f,4,0);pot(4.12,-3.89);
 lily({},V{.972,0,-.13},.48f,3,0);pot(-1.35,-6.29);
 fernbed({},.995,11,1);pot(3.22,-4.18);
 fern_curl({},1.16f,{-1,0,0});pot(3.29,-4.18);
 fernbed({},.488f,6,1);pot(2.475,-4.05);
 fernbed({},1.21f,7,0);pot(4.55,-4.43);
 fernbed({},.52,5,0);pot(-1.29,-6.86);
 fernbed({},.66,7,0);pot(-5.98,-7.2);
 fernbed({},.77,7,0);pot(-6.16,-6.5);
 for(V p:vector<V>{{1.176,.192,-3.82},{1.13,.227,-3.34},{1.67,.196,-3.55},
    {.90,.22,-5.64},{-1.39,.19,-4.13},{-1.33,.24,-3.46},{-.81,.168,-6.23}}){
  daisy({},p.y,5,1);pot(p.x,p.z);
 }
 for(V p:vector<V>{{1.4,1.13,-6.44},{-.67,1.09,-6.88},{4.23,1.53,-4.78},{-7.88,1.61,-8.54}}){
  cattails(p.x,p.z,7,p.y);pot(p.x,p.z,true);
 }
 for(int i=0;i<89;i++){
  float x=rr(-1.36f,6.08f),z=rr(-6.56f,1.25f);
  float size=rr(.117f,.29f);
  if(abs(x)<1.05f)continue;
  if(i%3==0)daisy({},size,ir(2,4),0,rr(.28f,1.f));
  rosette({},size,ir(5,8),3);pot(x,z);
 }
 FILE *f=fopen((string(getenv("P"))+"/world/roots.xyz").c_str(),"wb");
 if(!f)throw runtime_error("Cannot save planting points");
 dump(f,roots);
 fclose(f);
}

void tag(Draw& a,int from,Surface kind){
 for(int i=from;i<a.size();i++)a.aux[i]={float(kind),0};
}

// The texture covers a short twig with overlapping leaves. Their axes are
// fixed in the crown, never aimed at the camera. Only the tips are flexible.
void fan(Draw& a,V p,V out,V normal,float length,float width,V tint,int tile,float wind){
 V f=out.normalized(),s=normal.cross(f).normalized(),n=f.cross(s);
 V end=p+f*length;V side=s*width;
 int i=a.size();
 a.p(p-side,n-s*.22f,tint*.62f,0,1,wind*.32f,tile);
 a.p(p+side,n+s*.21f,tint*.65f,1,1,wind*.32f,tile);
 a.p(end+side,n+s*.23f+f*.27f,tint*1.24f,1,0,wind,tile);
 a.p(end-side,n-s*.22f+f*.27f,tint*1.19f,0,0,wind,tile);
 a.quad(i,i+1,i+2,i+3);
}

void sprays(Draw& a,V center,V rad,V hue,int count,float breadth,int tile){
 for(int j=0;j<count;j++){
  V v=randomdir(),axis=(v+randomdir()*.53f).normalized();
  V leaf=center+rad*v*rr(.21f,.77f);
  V tint=hue*rr(.73f,1.12f)*(.94f+.31f*v.y);
  V lift=blend(up,axis,.33f)+randomdir()*.72f;
  float len=rad.x*rr(.87f,1.23f)*breadth;
  fan(a,leaf-axis*len*.34f,axis,lift,len,len*rr(.42f,.59f),tint,tile,rr(.37f,.78f));
 }
}

// A small domed centre, with an irregular scalloped edge on the flowers.
// The profile is useful for the dark star of the blueberry as well.
void button(Draw& a,V p,V n,float size,V color,float wind,int sides,Surface kind,float scallop){
 n=n.normalized();
 V x=n.cross(abs(n.x)>.91f?fr:rt).normalized(),z=x.cross(n);
 int base=a.p(p+n*(size*.56f),n,color*1.24f,.5f,.5f,wind,kind);
 for(int i=0;i<sides;i++){
  float ang=tau*i/sides;
  V ray=x*cosf(ang)+z*sinf(ang);
  a.p(p+ray*size*(1.f-(i%2)*scallop),n+ray*.63f,color,.5f+.5f*cosf(ang),.5f+.5f*sinf(ang),wind,kind);
 }
 for(int i=0;i<sides;i++)a.tri(base,base+1+i,base+1+(i+1)%sides);
}

void stalk(Draw& far,V root,V end,V out,float flex){
 V side=out.cross(up).normalized();
 int base=far.p(root-side*.016f,out,c(0x466a24),0,0,0,Stem);
 far.p(root+side*.016f,out,c(0x466a24),1,0,0,Stem);
 far.p(end+side*.007f,out,c(0x87a336),1,1,flex,Stem);
 far.p(end-side*.007f,out,c(0x87a336),0,1,flex,Stem);
 far.quad(base,base+1,base+2,base+3);
}

void bloom(Draw& a,Draw& far,V root,V at,V face,float radius,V petal,V rim,V heart,int petals,float flex){
 face=face.normalized();
 V x=face.cross(rt).normalized(),z=x.cross(face);
 for(int i=0;i<petals;i++){
  float angle=i*tau/petals;
  V ray=x*cosf(angle)+z*sinf(angle),side=ray.cross(face);
  float len=rr(.82f,1.14f)*radius;
  float rise=rr(.06f,.31f);
  float width=len*(3.f/petals)*rr(.82f,1.06f);
  V n=face-ray*rise;
  int base=a.p(at,face,rim,.5f,0,flex,Petal);
  for(int k=0;k<5;k++){
   float t=(k-2)*.5f;
   V p=at+ray*(len*(1-.46f*t*t))+side*(width*t*(1.45f-.69f*abs(t)))+face*(len*(rise+.12f*t*t));
   a.p(p,n-side*(t*.32f),petal*(1.f-.19f*t*t),.5f+.5f*t,.97f-.38f*t*t,flex,Petal);
   if(k)a.tri(base,base+k,base+k+1);
  }
 }
 button(a,at+face*(.043f*radius),face,.246f*radius,heart,flex,8,Petal,.07f);
 stalk(far,root,at,face,flex);
 button(far,at,face,radius*1.2f,petal,flex,5,Petal,0);
}

// Distant branches had no underside in the forward shot. Carry the glints
// and shadows through to the return view from the boat.
void apple_shoots(){
 Draw& a=layer("mother_shoots");
 roller.seed(18344);
 for(V q:vector<V>{{-5.6,6,-9.53},{-4.89,6.97,-8.78},{-6.68,5.89,-11.32},
    {-7.87,5.5,-12.21},{-9.2,5.75,-10.26},{-8.6,5.3,-8.37},{-10.39,5.87,-9.33},
    {-8.95,5.18,-6.5},{-6.59,5.29,-6.22},{-4.39,5.15,-6.3},{-2.75,5.38,-6.43},
    {-3.54,5.07,-8.0},{-1.52,5.07,-6.57},{-6.28,5.8,-7.67},{-6.18,6.12,-12.69}}){
  V base=q+V{7.52,0,8.66};
  V hue=blend(c(0x415816),c(0x8aa320),r());
  sprays(a,base,V{1.53,1.27,1.51},hue,72,.73f,ir(0,1));
 }
}

// A continuous bend across all crown levels leaves the filmed lower boughs
// and fruit untouched. Allow a millimetre under the 8.47 m flight envelope.
void prune_crown(){
 const float fork=5.f,ceiling=8.469f;
 Draw* crown[]={&layer("mother"),&layer("mother_far"),&layer("mother_shoots")};
 float top=fork;
 for(Draw* part:crown)for(V p:part->pos)top=max(top,p.y);
 if(top<=ceiling)return;
 float k=(top-ceiling)/((top-fork)*(top-fork));
 if(2.f*k*(top-fork)>=1.f)throw runtime_error("Unexpected Pier03 crown height");
 for(Draw* part:crown)for(int i=0;i<part->size();i++){
  float rise=part->pos[i].y-fork;
  if(rise<=0)continue;
  part->pos[i].y-=k*rise*rise;
  part->nrm[i].y/=1.f-2.f*k*rise;
  part->nrm[i]=part->nrm[i].normalized();
 }
}

// Shape the fruit along its stalk. Apples have dimples, pears a curved
// neck over a full lower lobe, and plums a longitudinal suture.
void fruit(Draw& a,int cultivar,V hang,V out,float radius,bool near,int j){
 bool pear=cultivar==Pear,plum=cultivar==Plum;
 float aspect=pear?1.59f:plum?1.22f:.95f;
 V center=hang-up*(aspect*radius);
 V low=c(pear?0xeb8b15:plum?0x742276:0xa8190b);
 V high=c(pear?0xffeb3b:plum?0xc08ef2:j%2?0xffb32a:0xf25419);
 int t=a.size();
 ball(a,center,V{1,aspect,1}*radius,low,near?8:5,near?(pear?7:5):3,up,.31f,high);
 for(int k=t;k<a.size();k++){
  V point=a.pos[k]-center;
  float h=point.y/(aspect*radius);
  if(pear){
   float u=(h-.54f)*3.2f;
   float f=.99f-.35f*h-.29f*exp(-u*u);
   float slope=-.35f+1.856f*u*exp(-u*u);
   V normal=a.nrm[k];
   normal.y-=normal.dot(V{point.x,0,point.z})*slope/(radius*aspect*f);
   a.nrm[k]=(normal*V{1/f,1,1/f}).normalized();
   point=point*V{f,1,f}+out*(.14f*radius*(1-h*h));
  }else if(plum){
   float crease=powf(max(.0f,cosf(a.uv[k].x*tau)),14.f);
   point=point*V{1,.98f,1}*(1.f-crease*.115f);
   a.col[k].color=a.col[k].color*(1.f-.42f*crease);
  }else{
   point.y-=radius*.19f*powf(abs(h),11.f)*h;
   point=point*(1.f+.066f*h);
  }
  a.pos[k]=center+point;
 }
 tag(a,t,Fruit);
}

// Scaled from the Studio grove. Keep trunks on the gameplay cylinders.
// Clear the lower limbs on the pear, spread the plum away from its fork.
void orchard(int cultivar,int lod){
 string id=to_string(cultivar)+"_"+to_string(lod);
 auto& a=layer("tree"+id);
 auto& sprays_layer=layer("shoot"+id);
 bool near=lod==0;
 bool far=lod==2;
 bool pear=cultivar==Pear,plum=cultivar==Plum;
 roller.seed(96921+131* cultivar);
 V d=dir(r()*tau),tint=V{.91f,.89f,.76f}*rr(.94f,1.06f);
 V fork=up*.401f-d*.018f,top=up*.69f+d*.073f,tip=up*.972f-d*.065f;
 if(pear){top=up*.763f+d*.034f;tip=up*1.056f+d*.012f;tint=tint*V{.87f,1.08f,.75f};}
 if(plum){fork=up*.316f+d*.021f;top=up*.51f-d*.086f;tip=up*.757f-d*.046f;tint=tint*V{.67f,.63f,.86f};}
 V low=c(pear?0x789125:plum?0x356347:0x587124);
 float span=pear?.37f:plum?.51f:.413f;
 if(far){
  line(a,-up*.08f,top,.058f,.033f,c(0x71482d),4);
  for(auto& m:a.aux)m.x=3;
 }
 else{
  limb(a,spline({{-up*.17f,.091f},{up*.018f,.071f},{up*.127f,.054f},{fork,.048f},{top,.033f},{tip,.005f}},near?3:1),tint,near?12:6,0,0,true,.231f);
  if(near)for(int j=0;j<6;j++){
   V side=dir(j*tau/6);
   limb(a,{{up*.21f,.029f},{side*.058f+up*.054f,.027f},{side*.115f-up*.013f,.016f},{side*.19f-up*.085f,.004f}},tint,5,0,0,true,0);
  }
  tag(a,0,Bark);
 }
 int count=pear?8:plum?7:6;
 for(int j=0;j<=count;j++){
  V v=d.rotY(j*2.41f);
  float level=(j+.056f)/count;
  V start=blend(fork,top,level);
  V end=start+(v*rr(.37f,.84f)+up*rr(.5f,.92f))*span;
  if(pear)end=start+(v*(.69f-.41f*level)+up*rr(.40f,.82f))*span;
  if(plum)end=start+(v*rr(.57f,.89f)+up*rr(.26f,.61f))*span;
  V mid=blend(start,end,.46f)-up*.124f*span;
  V knuckle=blend(mid,end,.51f)+randomdir()*.117f*span;
  if(j<count&&!far){
   int t=a.size();
   limb(a,spline({{start,.033f},{mid,.024f},{knuckle,.012f},{end,.003f}},near?2:1),tint,near?6:3,.0f,.0f,true,j*.83f);
   tag(a,t,Bark);
  }
  float width=span*rr(.42f,.72f);
  V rad{width,width*.78f,width};
  if(pear)rad=V{.22f-.072f*level,.253f,.215f-.068f*level};
  if(plum)rad=V{width,.154f,width*.93f};
  V head=end+up*.144f*span;
  if(j==count){head=tip;rad=V{.74f,.539f,.71f}*span;}
  if(j==count&&pear)rad={.148f,.204f,.144f};
  if(j==count&&plum)rad={.344f,.193f,.312f};
  V tone=low*(.74f+.43f*j/count);
  auto state=roller;
  if(far){
   sprays(a,head,rad,tone*1.16f,10,1.51f,j%2);
  }else{
   sprays(sprays_layer,head,rad,tone*1.13f,near?64:18,near?.756f:1.14f,j%2);
   roller=state; // same first fruit and stalk on the middle model
   for(int m=0;m<(near?3:1);m++){
    V out=dir(m*2.4f+j);
    V hang=head+(out*rr(.63f,1.f)-up*rr(.81f,1.12f))*rad;
    if(plum)hang=hang-up*.036f;
    int t=a.size();
    line(a,end,hang,.0045f,.0017f,c(0x5d4c21),3,.13f,.31f);
    tag(a,t,Stem);t=a.size();
    if(m==2&&j%2){
     floret(a,hang,out-up*.4f,.017f,c(0xffead1),c(plum?0xeb72a3:0xe78376),5,.31f,0);
     tag(a,t,Petal);
    }else{
     // At five metres the apple is 14–17 cm wide and the pear is
     // 17–21 cm long. The exceptional apples on the pier stay film-sized.
     float radius=rr(.0136f,.0171f)*(pear?.77f:plum?.71f:1.f);
     fruit(a,cultivar,hang,out,radius,near,m);
     if(near&&m==0&&(plum||j%2==0)){
      V pair=hang+out.cross(up)*(radius*2.16f)+up*.013f;
      t=a.size();
      line(a,blend(end,hang,.63f),pair,.0024f,.0015f,c(0x675323),3,.23f,.31f);
      tag(a,t,Stem);
      fruit(a,cultivar,pair,out,radius*.91f,false,1);
     }
     if(near)leaflet(a,hang,hang+(out+.48f*up)*.034f,up-.34f*out,.011f,tone*1.47f,.37f);
    }
   }
   if(near)for(int k=0;k<15;k++){
    V out=randomdir();V p=head+rad*out*.87f;
    leaflet(a,p,p+(out-up*.41f)*.052f,up+out*.31f,.018f,tone*rr(.86,1.27),.61f);
   }
  }
  roller=state;
 }
 // Restore metre-based bark tiling after normalising the trees for instancing.
 for(int j=0;j<a.size();j++)if(a.aux[j].x==float(Bark))a.uv[j].y*=5.25f;
}

// Currants hang in long racemes. Blueberries sit in compact clusters, with
// a little dark calyx visible at the tip of each fruit. Use solid geometry
// here even at reduced vegetation density: these are gathering locations.
void berries(bool blue,bool near){
 string id=blue?"blueberry":"currant";
 auto& a=layer(near?id:id+"_far");
 roller.seed(blue?47212u:12634u);
 V twig=c(blue?0x703c21:0x695623);
 V foliage=c(blue?0x386f53:0x538321);
 for(int branch=0;branch<11;branch++){
  V out=dir(branch*2.4f);
  V side=up.cross(out);
  float radius=branch<8?rr(.43f,.57f):.22f;
  float height=(branch<8?rr(.63f,.91f):rr(.86f,1.13f))*(blue?.91f:1.08f);
  V root=out*.035f-up*.17f;
  V stem=out*radius+up*height;
  V tip=stem+out*.13f-up*(blue?.027f:.138f);
  V mid=out*(.58f*radius)+up*(height*.39f);
  auto state=roller;
  int start=a.size();
  limb(a,{{root,.024f},{mid,.014f},{stem,.008f},{tip,.006f}},twig,near?5:3,0,.32f);
  tag(a,start,Stem);
  V low=mid+out*.196f+side*.102f-up*.083f;
  start=a.size();
  line(a,mid,low,.011f,.007f,twig,3,.094f,.18f);
  tag(a,start,Stem);
  for(int i=0;i<7;i++){
   V at=blend(mid,low,i/7.f);
   V rd=dir(i*2.4f+branch);
   leaflet(a,at,at+rd*rr(.18f,.26f)+up*rr(-.053f,.089f),up-rd*.28f,.102f,foliage*.81f,.14f);
  }
  for(int j=0;j<(near?14:10);j++){
   float f=(j+1.f)/(near?14:10);
   V at=f>.87f?blend(stem,tip,(f-.87f)/.13f):blend(mid,stem,f/.87f);
   V ray=side*(j%2?1.f:-1.f)+up*rr(-.62f,.44f)+out*rr(.09f,.88f);
   V face=up-(ray*.36f)+side*rr(-.53f,.53f);
   V tone=foliage*(.63f+.64f*f)*rr(.76f,1.29f);
   float len=rr(.102f,.167f)*(near?1.f:1.48f);
   if(blue&&near)lamina(a,at,ray,face,1.29f*len,.54f*len,tone*.71f,tone*1.15f,.11f,.13f,.13f,.28f*f,3);
   else if(blue)leaflet(a,at,at+ray*len,face,.47f*len,tone,.29f*f,.134f);
   else{
    leaflet(a,at,at+ray*len,face,.51f*len,tone,.28f*f,.137f);
    if(near)for(int k:{-1,1}){
     V lobe=ray.rotY(k*.55f);
     leaflet(a,at,at+lobe*len*.87f,face,.32f*len,tone*.94f,.28f*f);
    }
   }
  }
  V end=tip+out*.052f-up*(blue?.076f:.227f);
  start=a.size();
  line(a,tip,end,.006f,.003f,twig,3,.32f,.39f);
  tag(a,start,Stem);
  int n=near?(blue?6:9):2;
  for(int i=0;i<n;i++){
   float f=float(i)/n;
   V sideway=dir(i*2.4f);
   V node=blend(tip,end,f);
   V center=node+sideway*(blue?.046f:.031f)+out*.019f;
   float size=(blue?.031f:.024f)*(near?1.f:1.92f)*(1.f-.23f*f);
   float flex=.32f+.064f*f;
   V lower=c(blue?0x0e1843:0x920517);
   V upper=c(blue?0x526cb7:0xfc2536);
   if(near){
    start=a.size();
    line(a,node,center,.004f,.003f,twig,3,flex);
    tag(a,start,Stem);
   }
   start=a.size();
   ball(a,center,white*size,lower,near?7:4,near?4:2,up,flex,upper);
   tag(a,start,Berry);
   if(near){
    V axis=(sideway+up*(blue?1.3f:-.6f)).normalized();
    button(a,center+axis*size*.94f,axis,(blue?.31f:.19f)*size,c(blue?0x1c172b:0x792a11),flex,10,Stem,.32f);
   }
  }
  roller=state;
 }
}

void wildflowers(){
 auto& tuft=layer("tuft");
 auto& pink=layer("campion");
 auto& violet=layer("lupin");
 roller.seed(6310u);
 // A cropped lawn needs upright blades even at grazing camera angles.
 for(int j=0;j<16;j++){
  V root=dir(j*2.4f)*rr(.035f,.39f)-up*.015f;
  for(int k=0;k<3;k++){
   V axis=dir(j+k*2.12f);
   grass_blade(tuft,root,axis,rr(.067f,.177f),rr(.009f,.018f),c(0x304214),c(0x8c9a2d),rr(.15f,.51f));
  }
 }
 tag(tuft,0,Blade);
 for(int j=0;j<5;j++){
  V ray=dir(j*2.4f);
  V p=ray*rr(.14f,.49f)-up*.054f;
  V q=p+up*rr(.35f,.58f)+ray*.14f;
  int t=pink.size();
  line(pink,p,q,.007f,.004f,c(0x557829),3,0,.29f);
  tag(pink,t,Stem);
  for(int k=0;k<3;k++){
   V leaf=blend(p,q,.21f+.19f*k);
   leaflet(pink,leaf,leaf+dir(k*2.4f+j)*.16f+up*.09f,up,.045f,c(0x69882f),.14f);
  }
  V petal=blend(c(0xff929f),c(0xfa2c66),r());
  bloom(pink,layer("campion_far"),p,q,up+ray*.86f,rr(.064f,.094f),petal,c(0xd6194d),c(0xffdf9c),5,.29f);
 }
 for(int j=0;j<3;j++){
  V ray=dir(j*2.4f);
  V p=ray*rr(.14f,.41f)-up*.08f;
  V q=p+up*rr(.69f,.97f)+ray*.157f;
  int t=violet.size();
  line(violet,p,q,.011f,.005f,c(0x3d6743),3,0,.37f);
  tag(violet,t,Stem);
  for(int k=0;k<9;k++){
   V start=blend(p,q,.31f);
   V leaf=dir(k*.71f)*.21f+up*rr(.012f,.18f);
   leaflet(violet,start,start+leaf,up,.033f,c(0x588939),.12f);
  }
  // The flower spike is a spiral of little two-tone, folded petals.
  t=violet.size();
  for(int k=0;k<31;k++){
   float f=k/31.f;
   V out=dir(k*2.4f+j);
   V at=blend(p,q,.51f+.49f*f);
   V tone=blend(c(j==1?0x4820aa:0x1a46ba),c(0xc9aafe),f);
   float s=.089f-.042f*f;
   leaflet(violet,at,at+(out+up*.71f)*s,up-out*.68f,.55f*s,tone,.19f+.18f*f,.17f);
  }
  tag(violet,t,Petal);
  auto& far=layer("lupin_far");
  V feet=blend(p,q,.51f);
  stalk(far,p,feet,ray,.19f);
  int head=far.p(q,up,c(0xd5a8fc),.5f,1,.37f,Petal);
  for(int i=0;i<5;i++){
   V out=dir(i*tau/5);
   far.p(feet+out*.11f,up*.57f+out,c(0x4b24bb),.5f,0,.19f,Petal);
  }
  for(int i=0;i<5;i++)far.tri(head,head+1+i,head+1+(i+1)%5);
 }
}

void herbs(){
 auto& grass=layer("grass");
 auto& patch=layer("flowers");
 auto& hedge=layer("shrub");
 auto& rush=layer("rush");
 roller.seed(1645202u);
 for(int j=0;j<14;j++){
  V ray=dir(j*2.39996f);
  V center=ray*(.14f+.64f*sqrtf(j/17.f));
  V axis=ray.rotY(rr(-.92f,.92f));
  V out=up+axis*rr(.11f,.47f);
  V face=up*.48f-axis;
  float height=rr(.25f,.51f);
  V tint=blend(c(0x43681e),c(0x99a42f),r());
  fan(grass,center-up*.024f,out,face,height+.023f,rr(.25f,.39f),tint,2,.36f);
 }
 sprays(hedge,up*.33f,{.59,.42,.59},c(0x59791e),26,.96f,1);
 for(int j=0;j<9;j++){
  V ray=dir(j*2.4f),p=ray*rr(.021f,.14f)-up*.054f;
  float l=rr(.25f,.53f);
  leaflet(patch,p,p+blend(ray,up,.33f+.53f*j/9).normalized()*l,up-ray*.36f,.19f*l,c(0x719125),.31f,.19f);
 }
 for(int j=0;j<4;j++){
  V ray=dir(j*2.4f),p=ray*rr(.26f,.51f)-up*.052f;
  V q=p+up*rr(.38f,.66f)+ray*.066f;
  V tint=blend(c(0xfff2d9),c(j%2?0xffad20:0xf6b8c6),r());
  int t=patch.size();
  line(patch,p,q,.006f,.003f,c(0x567129),3,0,.34f);
  tag(patch,t,Stem);
  bloom(patch,layer("flowers_far"),p,q,up+ray*.57f,rr(.049f,.082f),tint,c(0xffb92f),c(0xffa527),7,.34f);
 }
 for(int j=0;j<5;j++){
  V ray=dir(j*2.4f),p=ray*rr(.08,.23)-up*.12f;
  V axis=(up+ray*rr(.17f,.28f)).normalized();
  V q=p+axis*rr(.79,1.24);
  line(rush,p,q+axis*.17f,.012f,.006f,c(0x809331),3,0,.49f);
  ball(rush,q,V{.031,.132,.031},c(0x562f14),5,4,axis,.47f,c(0x976333),.69f);
  for(int k=0;k<3;k++){
   V out=(ray+randomdir()*.79f).normalized();
   lamina(rush,p,up+out*.63f,up*.41f-out,rr(.57f,.92f),.034f,c(0x17481c),c(0xb6c13f),.07f,.12f,.26f,.48f,3);
  }
 }
 tag(rush,0,Stem);
 // Bent blades on the playable lawn. Carry the same root gradient as the
 // film in full geometry through to the point where the fans take over.
 auto& lawn=layer("lawn");
 for(int i=0;i<48;i++){
  V p=dir(r()*tau)*(.63f*sqrtf(r()))-up*.029f;
  float tone=r();
  V root=blend(c(0x13280d),c(0x354919),tone);
  V tip=blend(c(0x446e21),c(0xabb239),tone);
  float angle=r()*tau;
  for(int j=0;j<3;j++){
   V v=dir(angle+j*2.4f);
   grass_blade(lawn,p+v*rr(.01f,.041f),v,rr(.075f,.198f),rr(.008f,.018f),root,tip,rr(.19f,.63f),j==1);
  }
 }
 tag(lawn,0,Blade);
 // Low shoreline and bluff plants provide a silhouette on approach.
 auto& scrub=layer("scrub");
 for(int i=0;i<3;i++){
  V d=dir(i*2.4f);
  V tint=blend(c(0x254417),c(0x87a52a),r());
  sprays(scrub,up*.23f+d*.41f,{.59,.45,.62},tint,5,1.51f,i%2);
 }
}

int main(int argc,char** argv){
 if(argc!=2 || !getenv("P"))return 1;
 string root=argv[1];
 roller.seed(2174);
 auto tree=original(root+"/orchard.geo");
 landmark(tree,false);landmark(tree,true);
 lawn();apple_shoots();prune_crown();
 for(int i=0;i<3;i++)for(int lod=0;lod<3;lod++)orchard(i,lod);
 for(bool blue:{false,true})for(bool near:{false,true})berries(blue,near);
 herbs();wildflowers();
 save_scene("nursery");
 atlas_file(string(getenv("P"))+"/world/sprays.rgba");
}
