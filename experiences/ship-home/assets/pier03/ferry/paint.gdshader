// SPDX-License-Identifier: GPL-3.0-or-later
// UV = roughness / metalness, UV2 = clear lacquer / lamp force.
// The ferry is one continuous surface per section. The material does not
// need atlas textures, and all of the small metal trim shares the same draw.
shader_type spatial;
render_mode cull_back, diffuse_burley, specular_schlick_ggx;
varying vec3 local_coord;

// Adjacent slices of a periodic 3D field share one bilinear fetch.
// Wood grain, enamel and brass keep their own object-space frequencies.
uniform sampler2D field : filter_linear, repeat_enable;
float noise(vec3 pos) {
 vec3 q=floor(pos);
 vec3 f=fract(pos);
 vec3 u=f*f*(3.-2.*f);
 vec2 uv=q.xy+u.xy+vec2(37.,17.)*q.z;
 vec2 layers=textureLod(field,(uv+.5)/128.,0.).rg;
 return mix(layers.x,layers.y,u.z);
}

void vertex() {
 local_coord=VERTEX;
}


// Small convex edges pick up flecks of newly exposed metal. Object-space
// colour and microrelief stay attached as the saloon moves on its moorings.
float scratches(vec3 p) {
 vec3 q=vec3(p.x+p.z*.717,p.y,p.z-.372*p.x);
 float n=noise(vec3(q.x*4.9,(q.y-.126*q.x)*141.,q.z*2.46));
 float s=noise(vec3(q.x*3.3,(q.y+.225*q.x)*101.,q.z*2.59)+7.9);
 return smoothstep(.806,.934,max(n,s));
}

void fragment() {
 vec3 p=local_coord;
 float aa=max(length(dFdx(p)),length(dFdy(p)));
 float micro=1.-smoothstep(.005,.022,aa);
 float grain_scale=1.-smoothstep(.023,.088,aa);
 int family=int(COLOR.a*8.+.5);
 float n=noise(2.65*p);
 float blot=noise(9.*p+.117*n);
 float track=noise(vec3(37.,2.45,38.)*p+.31*blot);
 float grain=noise(vec3(49.,35.,43.)*p);
 float fleck=noise(vec3(115.,72.,133.)*p);
 float speck=smoothstep(.741,.896,grain+.09*n);
 float divots=smoothstep(.786,.901,fleck+.067*grain);
 float grit=grain_scale*(grain-.5)+micro*.55*(fleck-.5);
 float diffuse=(n-.5)*.19+(blot-.5)*.145+grit*.115;
 float wear=smoothstep(.64,.82,(.77*grain+.10*fleck+.18*blot+.13*track));
 float recent=scratches(p)*micro*.61;
 float attrition=smoothstep(.72,.84,.53*fleck+.39*grain+.19*track);
 float moisture=1.0-smoothstep(-.53,.45,p.y+.14*grain+.15*n);
 float cabin=1.-smoothstep(2.305,2.535,abs(p.x));
 cabin*=smoothstep(2.265,2.659,-p.z)*(1.-smoothstep(2.758,3.04,p.y));
 float inside=cabin*smoothstep(.314,.44,p.y);
 float bump=.00031*grit-.00017*divots;
 float bright=1.0+diffuse;
 float rough=UV.x+.065*grit+.031*diffuse;
 float coat=UV2.x;
 float metal=UV.y;
 vec3 finish=COLOR.rgb*bright;
 vec3 fill=vec3(.0);
 float ao=1.;
 // Paint on the side of the tram and its brass-beaded roof is darker
 // where overhanging drip rails shelter it from the noon sun.
 if (family==1) {
  vec3 teal=mix(vec3(.79,.85,.83),vec3(1.18,1.12,1.07),track);
  float chip=smoothstep(.742,.923,.31*grain+.53*fleck+.29*blot+.12*recent);
  float bare=smoothstep(.716,.95,.40*grain+.38*fleck+.20*blot+.23*recent);
  finish*=teal;
  finish=mix(finish,vec3(.014,.065,.059),.35*moisture);
  finish=mix(finish,vec3(.117,.049,.022),.36*chip);
  finish=mix(finish,vec3(.517,.263,.072),.69*bare);
  finish+=vec3(.085,.058,.031)*recent*.49;
  float under_lip=1.-smoothstep(.0,.26,abs(p.y-3.19));
  finish*=1.-.39*under_lip;
  ao-=.36*under_lip;
  rough+=.16*wear+.18*chip-.08*recent;
  bump+=.00076*(blot-.5)-.0006*chip-.00031*recent;
  coat*=.90-.41*chip;
 }
 if (family==2) {
  // Mineral streaks follow gravity. The split shell collects ochre in
  // its rebates and a cool algae line under the softly gilded porcelain.
  float spall=smoothstep(.829,.971,.72*grain+.13*blot+.19*fleck+.08*track);
  float tide=1.-smoothstep(-.294,1.29,p.y+.088*blot+.059*grain);
  float scum=1.-smoothstep(-.408,.215,p.y+.149*blot+.092*grain-.079*track);
  float runoff=smoothstep(.58,.934,track+.113*blot);
  float scratch=recent*.295;
  float crack=0.;
  float ridge=0.;
  if(p.z>-2.735 && p.y<1.391) {
   float vr=asin(clamp((p.y-.563)/(p.y>.563?.79:.886),-.999,.999));
   float rx=3.09-(1.-cos(vr))*(p.y>.563?.516:1.04);
   float a=asin(clamp(abs(p.x-.085*cos(vr))/rx,.0,.9999));
   float seam=min(abs(p.y-.563),2.82*min(abs(a-.36),abs(a-1.101)));
   vec2 corner=abs(vec2((a-.674)*2.91,vr/(vr>.0?1.31:1.115)))-vec2(.296,.081);
   float hatch=abs(length(max(corner,vec2(0.)))+min(max(corner.x,corner.y),.0)-.404);
   float trench=min(seam,hatch);
   crack=exp(-trench*28.);
   ridge=exp(-abs(trench-.015)*103.)*.57;
  }
  finish*=vec3(1.0,.992,.962);
  finish*=1.-.202*crack-.07*runoff-.034*grit;
  finish=mix(finish,vec3(.242,.095,.033),min(.58,spall*.39+(.163+.27*crack)*runoff*blot+scratch*.37));
  finish=mix(finish,vec3(.32,.252,.126),.23*scum+.065*wear);
  finish+=vec3(.089,.073,.051)*(ridge+.16*recent);
  finish*=mix(vec3(1.),vec3(.352,.437,.406),tide);
  if(p.z> -2.715 && p.y<1.395) {
   float taper=smoothstep(.571,1.152,p.y)*(1.-smoothstep(1.242,1.436,p.y));
   float slope=pow(max(0.,1.-abs(p.y-1.158)*2.96),1.4);
   float portlight=exp(-pow(abs(p.x+.274)*1.96,2.));
   float leaflight=smoothstep(.291,.761,n*.54+.44*blot+.17*grain);
   float broad=exp(-pow(abs(p.x-1.112)*.943,2.));
   float flecks=pow(max(.0,leaflight),3.);
   fill+=vec3(.368,.254,.094)*slope*(.18+.519*portlight+.627*broad);
   fill+=vec3(.81,.522,.173)*flecks*taper*.138;
   fill+=vec3(.003,.026,.014)*tide;
  }
  finish*=1.-.35*scum;
  ao-=.54*tide+.08*crack;
  rough+=.081*runoff+.099*tide+.07*spall-.031*recent;
  bump+=.00084*(track-.5)+.00078*(blot-.5)-.00044*spall-.0012*crack;
  coat*=.69*(1.-.47*tide);
 }
 if (family==3) {
  // Brass pitting is darkest in the pits and warm along the polished crown.
  float pit=.52*divots*micro+.34*attrition;
  float polish=smoothstep(.14,.73,track*blot);
  rough=clamp(.81*rough+.19*pit-.053*polish,.122,.69);
  finish*=vec3(1.03,.96,.83)*(1.-.53*pit+.13*grit+.271*recent);
  finish=mix(finish,vec3(.037,.145,.125),smoothstep(.77,.96,n*.42+grain*.37+track*.39)*.62);
  bump-=.00069*pit;
  fill+=finish*.031;
 }
 if (family==4) {
  // The salon planks run fore and aft. A second, much finer band describes
  // the lacquered close grain on the walls and window returns.
  float timber=noise(vec3(p.x*45.,p.y*21.,p.z*2.)+vec3(.82*n+.357*blot,.0,.0));
  float streak=noise(vec3(p.x*116.,p.y*81.,p.z*3.85)+.37*timber+.86*blot);
  float fibres=timber-.48+(streak-.5)*.79*micro;
  finish*=vec3(1.1,1.,.84)*(1.+fibres*.48);
  bump=.38*bump+fibres*.00021;
  coat*=.78;
  rough+=.038+fibres*.037;
 }
 if (family==5) {
  float fill_up=smoothstep(1.107,1.829,p.y);
  fill+=finish*vec3(.179,.148,.038)*fill_up;
  float spots=(speck*.7+divots*.3)*micro;
  finish*=vec3(1.03,.96,.81)*(1.-.16*spots);
  rough+=.13*spots;
  bump-=.0008*spots;
 }
 if (family==6) {
  float lines=noise(p*vec3(92.,3.,112.));
  finish*=mix(vec3(.91,.82,.73),vec3(1.107,1.041,.981),lines);
  fill+=finish*vec3(.058,.013,.004);
  rough=.87;
  bump*=.19;
 }
 if (family==7) {
  finish*=.88+.29*blot;
  fill+=finish*vec3(.117,.084,.057);
  rough+=.048*grit;
  bump*=.53;
  inside*=.58;
 }
 // Cabin upholstery is shaded by the roof, with bounce from the amber
 // lamps, and almost no contribution from the blue sky.
 finish*=mix(vec3(1.),vec3(.717,.641,.466),inside);
 ao-=.77*inside;
 fill+=finish*inside*vec3(.089,.067,.029);
 float curvature=length(fwidth(NORMAL));
 float shiny=clamp(curvature*.069,.0,.234);
 rough+=shiny;
 float keel=1.-smoothstep(-.41,.0,p.y+.081*blot);
 finish*=1.-.32*keel;
 ao-=.11*keel;
 vec3 dx=dFdx(VERTEX);
 vec3 dy=dFdy(VERTEX);
 vec3 rx=cross(dy,NORMAL);
 vec3 ry=cross(NORMAL,dx);
 float det=dot(dx,rx);
 vec3 slope=sign(det)*(dFdx(bump)*rx+dFdy(bump)*ry);
 vec3 nn=normalize(NORMAL-slope/max(abs(det),.0000001));
 NORMAL=normalize(mix(NORMAL,nn,.83*grain_scale));
 ALBEDO=max(finish,vec3(.0001));
 METALLIC=metal;
 AO=clamp(ao,.14,1.);
 AO_LIGHT_AFFECT=.29;
 ROUGHNESS=clamp(rough,.109,1.);
 CLEARCOAT=coat;
 CLEARCOAT_ROUGHNESS=.184+.124*wear;
 EMISSION=COLOR.rgb*UV2.y+fill;
}
