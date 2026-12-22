// SPDX-License-Identifier: GPL-3.0-or-later
// Draw a sprig into a small alpha-tested tile. The longitudinal rib, pairs
// of side veins and shallow serrations follow the leaf through its bend.
constexpr int tile_size=256;
uint8_t atlas[tile_size*2][tile_size*2][4];
void blade(int tile,float x,float y,float tip_x,float tip_y,float width,float bend,float value,bool grass=false){
 float dx=tip_x-x,dy=tip_y-y,len=sqrtf(dx*dx+dy*dy);
 dx/=len;dy/=len;
 float phase=rr(0,12);
 for(int i=0;i<tile_size;i++)for(int j=0;j<tile_size;j++){
  float a=j/float(tile_size)-x,b=i/float(tile_size)-y;
  float v=(a*dx+b*dy)/len;
  if(v<0||v>1)continue;
  float u=(a*dy-b*dx+bend*sinf(v*pi))/width;
  float edge=grass?1.f-v*.94f:powf(sinf(v*pi),.78f)*(1.14f-.32f*v)*(.975f+.025f*sin(phase+65*v));
  if(abs(u)>edge)continue;
  float rib=1-stepf(.013f,.084f,abs(u));
  float side=1-stepf(.01f,.37f,abs(sinf(21.f*(v-abs(u)*.38f))));
  float p=value*(.86f+.22f*v+.067f*u+.06f*hash3(i,j,tile)+.16f*rib+.08f*side);
  uint8_t* pixel=atlas[i+tile_size*(tile/2)][j+tile_size*(tile%2)];
  pixel[0]=255*ss(p*(.83f+.186f*v));pixel[1]=255*ss(p);pixel[2]=255*ss(p*(1.04f-.18f*v));pixel[3]=255;
 }
}

void atlas_file(const string& path){
 roller.seed(3304);
 for(int tile:{0,1,3}){
  float tx=tile?.43f:.57f;
  blade(tile,.5f,.96f,tx,.14f,.016f,.026f,.36f,true);
  for(int j=0;j<10;j++){
   float t=j*.073f;
   float s=j%2?1:-1;
   float x=.5f+.52f*(tx-.5f)*t;
   float y=.945f-.82f*t;
   float reach=rr(.72f,.97f)*(.52f-.19f*t);
   blade(tile,x,y,x+s*reach,y-rr(-.01f,.32f)-.135f*t,rr(.103f,.157f),rr(-.067f,.072f),rr(.42f,.86f));
  }
  blade(tile,.5f,.45f,tx,.014f,.152f,.03f,.78f);
 }
 for(int i=0;i<39;i++){
  float x=rr(.08f,.92f);
  float tip=ss(x+rr(-.19f,.18f));
  blade(2,x,1,tip,rr(.01f,.56f),rr(.009f,.026f),rr(-.06f,.04f),rr(.4f,.83f),true);
 }
 for(int j=0;j<21;j++){
  float x=rr(.08f,.92f);
  blade(2,x,1,ss(x+rr(-.18f,.18f)),rr(.44f,.81f),rr(.008f,.027f),rr(-.07f,.05f),rr(.41f,.81f),true);
 }
 FILE *f=fopen(path.c_str(),"wb");
 if(!f||fwrite(atlas,1,sizeof(atlas),f)!=sizeof(atlas))throw runtime_error("Cannot write sprays");
 fclose(f);
}
