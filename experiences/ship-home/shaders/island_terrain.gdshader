// SPDX-License-Identifier: GPL-3.0-or-later
shader_type spatial;
render_mode ambient_light_disabled, specular_disabled;
uniform sampler2D eddies : filter_linear_mipmap, repeat_enable;
#include "res://shaders/cloud_deck.gdshaderinc"
uniform sampler2D occlusion : hint_default_white, filter_linear_mipmap, repeat_disable;
uniform float shade_scale=0.;
uniform vec3 light_filter=vec3(1.);
uniform vec3 key_direction=vec3(-.47,.77,-.42);
uniform vec4 turf_tint : source_color=vec4(.51,.67,.39,1.);
uniform vec4 stone_tint : source_color=vec4(.6,.53,.5,1.);
uniform bool bog=false;
uniform bool marsh=false;
uniform float sea_level=-.95;
uniform sampler2D pebbles : filter_linear_mipmap, repeat_enable;
uniform int light_detail=1;
uniform bool scoria=false;
varying vec3 stone_pos;
varying vec3 film;
varying float proximity;
varying vec3 face;
void vertex(){
 stone_pos=VERTEX;face=NORMAL;
 proximity=1.-smoothstep(65.,225.,length((MODELVIEW_MATRIX*vec4(VERTEX,1.)).xyz));
}
void fragment(){
 vec3 n=normalize(face);
 vec2 p=stone_pos.xz;
 // Use stationary metres for material coordinates. Project side faces onto
 // their own planes so strata do not stretch at a cliff or swim when turning.
 vec2 warp=vec2(texture(eddies,p*.0057).r,texture(eddies,p.yx*.0091).r)-.5;
 float bed=texture(eddies,p*.0127+warp*.054).r;
 float grain=texture(eddies,p*.077+warp*.084).r;
 float slope=1.-smoothstep(.58,.91,n.y+(grain-.5)*.22+(bed-.5)*.17);
 float flatness=1.-slope;
 float facing=dot(n,key_direction);
 float sun=smoothstep(-.42,.86,facing);
 vec3 light=mix(vec3(.56,.67,.87),vec3(1.19,1.10,.92),sun);
 // Interleaved patches of ochre, new growth and weathered earth.
 float patchiness=.76*bed+.16*grain+.08*(warp.x+.5);
 float dry=smoothstep(.53,.73,patchiness);
 float damp=1.-smoothstep(.26,.51,patchiness);
 vec3 turf=turf_tint.rgb;
 turf=mix(turf,turf*vec3(.39,.67,.88),damp);
 turf=mix(turf,mix(turf*vec3(1.59,1.17,.73),stone_tint.rgb,.36),dry);
 vec3 rock_uv3=stone_pos+vec3(warp.x,bed-.5,warp.y)*.53;
 vec2 rock_uv=p+warp*.29;
 float span=rock_uv3.y+.37*grain+.87*bed;
 // Surveyed windward rock carries a continuous erosion mask in tint.a.
 // Tilt the bed locally without changing the UV used for the wave edge.
 float weathered=1.-COLOR.a;
 span+=weathered*(dot(p,vec2(.19,-.11))+1.8*warp.x);
 float layer=fract(span*.46);
 float ledge=smoothstep(.01,.19,layer)*(1.-smoothstep(.66,1.,layer));
 ledge=mix(ledge,.60+.27*(grain-bed)+.17*warp.y,weathered);
 vec3 shale=stone_tint.rgb*mix(vec3(.61,.67,.81),vec3(1.14,1.08,.96),.44*ledge+.56*bed);
 vec3 pigment=mix(COLOR.rgb,mix(turf,shale,slope),bog?.92:.88);
 vec3 rock=pigment*light*(.83+.21*bed+.16*grain);
 // A surveyed meadow has clipped turf in the city, long grass in the
 // hollows, and exposed windward ribbons. Keep one palette as elevation
 // changes, with broad, low-contrast changes of species before fine detail.
 if(weathered>.001){
  float height=stone_pos.y-sea_level;
  float meadow=smoothstep(4.,23.,height);
  float lee=smoothstep(-.65,.68,dot(n,vec3(-.72,0.,.69))+.46*warp.y);
  float cool=clamp(.41+.24*warp.x+.30*(bed-.5)+meadow*(lee-.20),.0,1.);
  vec3 lawn=turf_tint.rgb*mix(vec3(.98,.97,.86),vec3(.51,.79,1.08),cool);
  lawn*=.94+.075*bed+.058*grain;
  float cliff=1.-smoothstep(.60,.87,n.y+.087*(grain-.5)+.072*warp.x);
  // Wind-scoured exposures follow the fault rather than a stack of
  // unbroken horizontal stripes. Fade the ledges into the grass first.
  float run=dot(p,vec2(.872,.49));
  float jointed=span*.092+warp.x*.87+warp.y*.64+.21*bed+.097*grain;
  float band=.43+.16*sin(6.28318*jointed)+.20*(bed-.5);
  float ribs=sin(.091*run+warp.y*2.6);
  vec3 stone=stone_tint.rgb*mix(vec3(.70,.735,.86),vec3(1.03,.96,.86),band+.28*(grain-.5));
  stone*=.87+.21*bed;
  cliff=mix(cliff,smoothstep(.12,.78,cliff+.19*ribs+.46*(bed-.5)),.58);
  lawn*=1.+.099*(bed-.53)+.048*ribs*meadow;
  vec3 proper=mix(lawn,stone,cliff);
  float foreshore=1.-smoothstep(.16,1.05,height+.18*(grain-.5)+.24*warp.x);
  vec3 grit=mix(stone_tint.rgb*vec3(.82,.88,.94),vec3(.86,.73,.48),.25+.57*bed+.18*grain);
  grit*=mix(.65,1.,smoothstep(-.11,.48,height));
  proper=mix(proper,grit,foreshore*(1.-cliff*.65));
  rock=mix(rock,mix(COLOR.rgb,proper,.92)*light,weathered);
 }
 vec3 glint=vec3(0.);
 film=vec3(0.);
 if(proximity>.0){
  float detail=texture(eddies,rock_uv*vec2(.52,.69)+grain*.057).r;
  float shade=1.-texture(occlusion,p*shade_scale+.5).r;
  float dapple=smoothstep(.52,.70,grain+.25*(detail-.45));
  float close=1.-smoothstep(9.,52.,length(VERTEX));
  if(slope>.01){
   vec2 side=vec2(rock_uv3.x,span)*vec2(.022,.046);
   vec2 front=vec2(rock_uv3.z,span)*vec2(.022,.046);
   float blend=smoothstep(.22,.8,abs(n.x));
   float joint=mix(texture(pebbles,side).r,texture(pebbles,front).r,blend);
   float crack=1.-smoothstep(.004,.071,joint);
   float rim=smoothstep(.062,.09,joint)*(1.-smoothstep(.09,.15,joint));
   rock*=1.+slope*proximity*(.19*rim-.41*crack+.17*(detail-.5)+.17*(ledge-.61));
  }
  if(close>.0 && light_detail>0){
   vec2 r=mat2(vec2(.8,.6),vec2(-.6,.8))*rock_uv;
   float fleck=texture(eddies,r*vec2(.46,1.38)+bed*.14+grain*.03).r;
   float leaf=smoothstep(.63,.79,fleck+.14*(detail-.5));
   rock*=1.+close*flatness*(vec3(.29,.23,.12)*leaf-.115*(1.-smoothstep(.24,.46,fleck)));
  }
  rock*=1.+proximity*(bog?.12:.16)*(detail-.5);
  if(bog){
   // Shallow standing water follows the low, level patches on each shelf.
   // Only the water sheen moves. The boundaries and the foot surface stay put.
   float basin=bed*.75+grain*.19+detail*.06;
   float lane=smoothstep(12.,20.,length(p-vec2(-30.,48.)));
   float shoal=lane*smoothstep(.89,.993,n.y)*proximity;
   // Mudflats follow the tide. Keep deep pools and peat in the cursed bog.
   if(marsh){
    float bank=1.-smoothstep(.1,1.38,stone_pos.y-sea_level+.41*(grain-.52));
    float moss=smoothstep(.28,.68,.51*bed+.35*grain+.14*detail);
    rock=mix(rock,light*mix(vec3(.115,.18,.074),vec3(.52,.56,.19),moss),flatness*.68);
    rock=mix(rock,light*mix(vec3(.23,.165,.098),vec3(.62,.48,.278),grain),bank*.81);
    shoal*=.41*bank;
   }
   float wet=shoal*(1.-smoothstep(.465,.49,basin));
   float rim=shoal*(1.-smoothstep(.003,.026,abs(basin-.48)));
   float rip=texture(eddies,p*vec2(.42,1.86)+TIME*vec2(.019,.04)).r;
   float reflectivity=pow(1.-max(0.,dot(NORMAL,VIEW)),3.);
   vec3 pool=mix(vec3(.009,.032,.045),vec3(.11,.29,.32),reflectivity*(.45+rip));
   rock=mix(rock,pool,wet)+vec3(.075,.108,.076)*rim;
   rock+=vec3(.033,.041,.014)*smoothstep(.40,.79,grain)*flatness;
   glint=wet*vec3(.09,.32,.32)*smoothstep(.68,.83,rip)*reflectivity;
  }
  if(light_detail>0 && !scoria){
   // Wave marks follow the actual waterline, never the underside of the island.
   float height=stone_pos.y-sea_level;
   float tide=UV.x+(grain-.5)*2.7+(bed-.5)*3.1;
   float strand=UV.y*smoothstep(-5.,-1.3,tide)*(1.-smoothstep(1.6,3.6,height));
   float salt=strand*smoothstep(-.32,.05,height)*(1.-smoothstep(.40,1.82,height+.8*(bed-.5)));
   if (strand>.001) {
    // The rock bed replaces turf only at a shoreline, including dry stone
    // higher up the beach. Leave the inland landing apron and paths alone.
    float chips=texture(pebbles,rock_uv*vec2(.32,.51)+vec2(bed,grain)*.18).r;
    float gap=1.-smoothstep(.012,.091,chips);
    float crust=smoothstep(-2.7,-.8,tide+detail*.48);
    vec3 sand=mix(vec3(.32,.218,.135),vec3(.65,.50,.32),grain);
    vec3 slate=mix(stone_tint.rgb,vec3(.29,.28,.31),.54);
    vec3 beach=mix(sand,slate,crust)*light;
    float relief=mix(1.,.48+.55*smoothstep(.0,.26,chips),crust);
    rock=mix(rock,beach*relief*(.4+detail*.83+bed*.45),strand);
    rock*=1.-shade*strand*.64;
    salt*=1.-crust*gap*.73;
    detail=mix(detail,clamp(.47*detail+chips*1.37,0.,1.),crust);
   }
   float seep=bog ? slope*(1.-smoothstep(.38,.65,grain))*.81 : 0.;
   float film_mask=max(max(seep,salt),shower*.69)*smoothstep(-.36,.15,n.y)*proximity;
   if(film_mask>.001){
    // Work in view space until a wet surface actually needs an island-space
    // reflection. Interpolating a second eye vector streaks on GL terrain.
    vec3 eye=normalize(VIEW*mat3(VIEW_MATRIX*MODEL_MATRIX));
    float broken=smoothstep(.24,.68,.68*detail+.32*grain);
    float water=film_mask*(.45+.55*broken);
    float grazing=1.-clamp(dot(eye,n),0.,1.);
    float gloss=grazing*grazing*grazing;
    vec3 polish=n;
    if(light_detail>1){
     float flake=texture(eddies,rock_uv*vec2(2.4,4.7)).r;
     polish=normalize(n+vec3(flake-.5,0.,detail-.5)*.24);
    }
    float reflected=clamp(dot(reflect(-eye,polish),key_direction),0.,1.);
    float sheen=reflected*reflected;
    sheen*=sheen;sheen*=sheen;sheen*=sheen;
    rock*=1.-water*.38;
    // The sky remains in shade. Only the direct glint is blocked by a shadow.
    glint+=vec3(.09,.19,.27)*light_filter*water*(.12+.88*gloss)*(1.-.75*shade);
    film=light_filter*water*(1.-shade)*(.18*sheen+.8*sheen*sheen*sheen)*smoothstep(.0,.25,facing);
   }
  }
  if(scoria){
   glint=vec3(.58,.095,.019)*(1.-smoothstep(.001,.016,abs(grain+detail*.15-.51)))*smoothstep(.48,.71,bed)*proximity;
  }
  rock*=mix(vec3(1.),vec3(.22,.36,.53),shade*proximity*(1.-.54*dapple));
 }
 // Bounce follows the local sky. Preserve the colour of lamps and windows
 // near the ground, even under blue moonlight or a warm evening sky.
 if(weather_front.z>.001 && light_detail>0){
  float dim=cloud_shade(stone_pos,key_direction);
  rock*=1.-.21*dim-.11*shower;
  film*=1.-.54*dim;
 }
 ALBEDO=max(rock,vec3(.0))+mix(vec3(.032,.044,.071),vec3(.021,.023,.017),sun)*(bog?.54:1.);
 EMISSION=ALBEDO*light_filter*vec3(.24,.29,.38)+glint;
}
void light(){
 float incidence=max(0.,dot(NORMAL,LIGHT));
 if(LIGHT_IS_DIRECTIONAL){
  DIFFUSE_LIGHT+=(ALBEDO*LIGHT_COLOR*(.043+.198*incidence)+film)*ATTENUATION;
 }else{
  DIFFUSE_LIGHT+=ALBEDO*LIGHT_COLOR*ATTENUATION*incidence/PI;
 }
}
