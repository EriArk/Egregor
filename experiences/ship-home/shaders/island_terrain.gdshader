// SPDX-License-Identifier: GPL-3.0-or-later
shader_type spatial;
render_mode ambient_light_disabled, specular_disabled;
uniform sampler2D eddies : filter_linear_mipmap, repeat_enable;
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
varying vec3 local_eye;
varying vec3 film;
varying float proximity;
varying vec3 face;
void vertex(){
 stone_pos=VERTEX;face=NORMAL;
 // Eye, sun and surface normal must all be in island coordinates, even
 // when the whole sector rotates around the cockpit.
 local_eye=-(MODELVIEW_MATRIX*vec4(VERTEX,1.)).xyz*mat3(MODELVIEW_MATRIX);
 proximity=1.-smoothstep(65.,225.,length((MODELVIEW_MATRIX*vec4(VERTEX,1.)).xyz));
}
void fragment(){
 vec3 n=normalize(face);
 vec2 p=stone_pos.xz;
 float slope=1.0-smoothstep(0.53,0.91,n.y);
 vec2 rock_uv=p+stone_pos.y*vec2(.37,.92)*slope;
 float bed=texture(eddies,rock_uv*.021).r;
 float grain=texture(eddies,rock_uv*.13).r;
 float flatness=smoothstep(.64,.95,n.y);
 vec3 pigment=mix(COLOR.rgb,mix(stone_tint.rgb,turf_tint.rgb,flatness),bog?.94:.78);
 float facing=dot(n,key_direction);
 vec3 light=mix(vec3(.29,.38,.57),vec3(1.32,1.15,.94),smoothstep(-.09,.83,facing));
 vec3 rock=pigment*light*(.25+.91*bed+.42*grain);
 float ledge=sin(stone_pos.y*2.3+bed*8.);
 rock*=1.+.18*slope*ledge;
 vec3 glint=vec3(0.);
 film=vec3(0.);
 if(proximity>.0){
  float detail=texture(eddies,rock_uv*vec2(.85,1.65)+grain*.075).r;
  float shade=1.-texture(occlusion,p*shade_scale+.5).r;
  float dapple=smoothstep(.31,.8,detail+.24*(grain-.45));
  rock*=1.+proximity*(bog?.34:1.)*(.31*(detail-.5)+.36*(dapple-.5));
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
   float film_mask=max(seep,salt)*smoothstep(-.36,.15,n.y)*proximity;
   if(film_mask>.001){
    vec3 eye=normalize(local_eye);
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
  rock*=mix(vec3(1.),vec3(.17,.29,.40),shade*proximity*(1.-.35*dapple));
 }
 // Keep the painted indirect light in shade. Dynamic shadows only cut
 // the direct part. Emissive seams and wet moss keep their own light.
 vec3 diffuse=rock*light_filter;
 ALBEDO=diffuse*.62;
 EMISSION=diffuse*vec3(.31,.38,.47)+glint;
}
void light(){
 if(LIGHT_IS_DIRECTIONAL) DIFFUSE_LIGHT+=(ALBEDO+film)*ATTENUATION;
}
