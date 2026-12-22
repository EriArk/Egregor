// SPDX-License-Identifier: GPL-3.0-or-later
// A separate, lightweight leaf cluster substrate for discontinuous canopy shade.
void dapple(){
 auto &dap=layer("shadow");
 V sunlight=V{-.70f,.69f,-.318f}.normalized();
 V v=sunlight.cross(fr).normalized(),u=v.cross(sunlight);
 for(int i=0;i<314;i++){
  float x=rr(-5.96,2.37),z=rr(-12.8,-2.0);
  float t=stepf(-11.f,-8.3f,z),vign=stepf(1.54f,-2.4f,x);
  V center=V{x,0,z}+sunlight*rr(6.52f,8.87f);
  float radius=rr(.34,.79);
  if(r()>.8f+vign*.18f-t*.09f)continue;
  int count=ir(6,21);
  for(int j=0;j<count;j++){
   float theta=r()*tau;
   V dir=v*cosf(theta)+u*sinf(theta);
   V p=center+dir*rr(.16f*radius,radius);
   float size=rr(.08,.234);
   leaflet(dap,p,p+dir*size,sunlight,size*.343f,V{1,1,1},.91f);
  }
 }
 // Smaller leaves beyond the leading branches cut the wide bands of sunlight.
 for(int s=0;s<181;s++){
  float x=rr(-5.41f,-.52f),z=rr(-9.28f,-2.74f);
  V center=V{x,0,z}+sunlight*rr(4.45,6.71);
  float rad=rr(.145,.39);
  for(int k=0;k<ir(7,19);k++){
   V d=v.rot(sunlight,r()*tau);
   V p=center+d*rr(.11f,1.f)*rad;
   float sz=rr(.074f,.138f);
   leaflet(dap,p,p+d*sz,sunlight,.46f*sz,V{1,1,1},.73f);
  }
 }
}
void ivyroots(){
 Draw& ivy=layer("ivy");
 for(int bunch=0;bunch<14;bunch++){
  V p=V{-6.73f,rr(.188,2.07),-8.38};
  float phase=rr(-.28,2.54f);
  float len=rr(.49,1.57);
  vector<Knot> str;
  int count=11;
  for(int i=0;i<count;i++){
   float t=i/float(count-1),angle=phase+.6f*t+.16f*sin(t*6.5f);
   V n=dir(angle),side=n.cross(up);
   V center=p+up*(len*(t-.56f));
   float h=center.y;
   center.x+=.13f*sinf(h*3.1f);
   center.z-=.15f*sinf(h*1.35f);
   V pt=center+n*(.696f+max(.0f,1.57f-h)*.166f);
   str.push_back({pt,.014f-t*.01f});
   for(int k=-1;k<=1;k+=2){
    float w=rr(.026,.069)*(1-.47f*t);
    lamina(ivy,pt,side*(.77f*k)-up*rr(.24f,.57f)+n*.24f,n,w*2.12f,w,c(0x2b451a),blend(c(0x65741a),c(0x728f1b),r()),.21f,.08f,.21f,.087f,5,.225f);
   }
   if(r()<.09f)blossom(pt,n+up*.18f,.061);
  }
  limb(twig,str,c(0x514c22),5);
 }
 for(int j=0;j<68;j++){
  V p=V{-6.74,rr(.04,2.6),-8.38};
  V n=dir(rr(-.23,2.32));
  float s=rr(.053,.162);
  p+=n*(.58f+max(.0f,1.52f-p.y)*.139f);
  for(int k=0;k<40;k++){
   V pos=p+randomdir()*(s*rr(.66,1.14));
   V ty=blend(c(0x3e5010),c(0x808622),r());
   leaflet(moss,pos,pos+up*.046f+randomdir()*.031f,randomdir(),.018f,ty,.041f);
  }
 }
}
