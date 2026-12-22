// SPDX-License-Identifier: GPL-3.0-or-later
shader_type spatial;
render_mode diffuse_burley, specular_schlick_ggx;
// Maps and walking physics are in shore metres, even when the flight rotates.
uniform sampler2D eddies: filter_linear_mipmap,repeat_enable;
#include "res://shaders/cloud_deck.gdshaderinc"
uniform sampler2D sod: source_color,filter_linear_mipmap_anisotropic,repeat_enable;
uniform sampler2D tracks: filter_linear_mipmap,repeat_disable;
uniform sampler2D soil: filter_linear_mipmap_anisotropic,repeat_enable;
uniform sampler2D crag: source_color,filter_linear_mipmap,repeat_enable;
uniform sampler2D veins: filter_linear_mipmap,repeat_enable;
uniform sampler2D occlusion: hint_default_white,filter_linear_mipmap,repeat_disable;
uniform float shade_scale=0.;
uniform vec3 light_filter=vec3(1.);
uniform vec3 key_direction=vec3(-.47,.77,-.42);
uniform int light_detail=1;
varying vec3 p;
varying vec3 face;
varying float near_weight;
void vertex(){
 p=VERTEX;
 face=NORMAL;
 near_weight=1.-smoothstep(21.,114.,length((MODELVIEW_MATRIX*vec4(p,1.)).xyz));
}
float track(vec2 point,vec2 a,vec2 b){
 vec2 reach=b-a;
 return length(point-a-reach*clamp(dot(point-a,reach)/dot(reach,reach),0.,1.));
}
float trail(vec2 point){
 vec2 origin=point-vec2(-30.,48.);
 float t=clamp(-origin.y/56.,0.,1.);
 float route=length(origin-vec2(-17.*t-4.*sin(PI*t),-56.*t));
 float lanes=min(track(origin,vec2(-.2,8.),vec2(0.,13.)),track(origin,vec2(-.55,10.1),vec2(4.,14.5)));
 lanes=min(lanes,track(origin,vec2(-8.,3.),vec2(-12.5,6.))+.22);
 lanes=min(lanes,track(origin,vec2(-.6,9.7),vec2(-4.3,11.))+.26);
 float walks=texture(tracks,(point+vec2(72.,12.))/96.).r*3.;
 return min(min(route*.64,lanes),min(walks*1.35,abs(length(origin)-9.17)+.91));
}
// Cliff faces can be almost vertical even where their vertex normals
// have been smoothed into turf. Project grain in the actual face planes.
vec3 stone_detail(vec3 at,vec3 w){
 if(w.y>.99) return texture(eddies,at.xz).rgb;
 return texture(eddies,at.zy).rgb*w.x+texture(eddies,at.xz).rgb*w.y+texture(eddies,at.xy).rgb*w.z;
}
void fragment(){
 vec3 n=normalize(face);
 vec3 geo=abs(cross(dFdx(p),dFdy(p)));
 geo/=max(1.e-9,length(geo));
 vec3 w=geo*geo;w*=w;w/=max(.001,w.x+w.y+w.z);
 vec3 warp=stone_detail(p*.019,w);
 vec3 noise=stone_detail(p*.089+warp.xzy*.080,w);
 float relief=.43*warp.b+.57*noise.g;
 float micro=stone_detail(p*1.74,w).r;
 float slope=min(n.y,geo.y+.052);
 float rock=1.-smoothstep(.53,.84,slope+.23*(relief-.5));
 vec3 cliff=p*.161;
 vec2 flat_uv=p.xz*.657;
 vec3 tile=texture(sod,flat_uv).rgb;
 vec3 green=mix(vec3(.048,.122,.013),vec3(.302,.372,.023),smoothstep(.21,.86,relief));
 green*=.73+.46*noise.b;
 float footfall=trail(p.xz)+.28*(noise.r-.5)+.162*(micro-.5);
 float path=1.-smoothstep(.86,1.34,footfall);
 green=mix(green,vec3(.59,.321,.111)*(.86+.33*relief),path);
 float low=smoothstep(-.81,-.22,p.y+.5*(noise.g-.48));
 green=mix(vec3(.28,.175,.085),green,low);
 green*=.44+tile*2.65;
 // Granite follows natural strata down to the broken underside. A pocket
 // of turf collects on the upper edge of each exposed face.
 vec3 rockmap=texture(crag,cliff.zy).rgb*w.x+texture(crag,cliff.xz).rgb*w.y+texture(crag,cliff.xy).rgb*w.z;
 float ledges=.5+.5*cos(p.y*2.28+.13*p.z+warp.r*5.4);
 vec3 stone=mix(vec3(.172,.101,.067),vec3(.56,.348,.225),relief+.085*ledges);
 stone*=.25+1.66*rockmap;
 stone=mix(stone,green*.74,.75*smoothstep(.49,.80,slope*.45+.75*noise.b)*smoothstep(.25,.84,slope)*smoothstep(-2.,.4,p.y));
 float stratum=1.-smoothstep(-2.,-.31,p.y);
 rock=max(rock,stratum);
 vec3 base=mix(green,stone,rock);
 float root=texture(occlusion,p.xz*shade_scale+.5).r;
 float wet=max(.62*shower,1.-smoothstep(-.88,-.63,p.y));
 base*=mix(.38,1.,root)*(1.-.28*wet);
 if(light_detail>0){
  float cloud=cloud_shade(p,key_direction);
  base*=1.-.21*cloud;
  if(near_weight>.015){
   vec2 plane=w.x>w.z?cliff.zy:cliff.xy;
   vec3 fissure=texture(veins,w.y>.54?cliff.xz:plane).xyz*2.-1.;
   vec2 indent=texture(soil,flat_uv).rg*2.-1.;
   vec3 detail=mix(vec3(indent.x,0.,-indent.y),vec3(fissure.x,-fissure.y,fissure.x*.59),rock);
   n=normalize(n+near_weight*.87*(detail-n*dot(n,detail)));
  }
 }
 NORMAL=normalize(mat3(VIEW_MATRIX)*MODEL_NORMAL_MATRIX*n);
 ALBEDO=base;
 EMISSION=base*vec3(.066,.094,.124)*light_filter;
 ROUGHNESS=mix(.91,.43,wet);
 SPECULAR=.23+.17*wet;
}
