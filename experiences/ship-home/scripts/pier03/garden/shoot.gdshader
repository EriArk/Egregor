// SPDX-License-Identifier: GPL-3.0-or-later
shader_type spatial;
render_mode cull_disabled,diffuse_burley,specular_disabled;
#include "res://shaders/leaf_wind.gdshaderinc"
uniform sampler2D sprays:filter_linear_mipmap,repeat_disable;
uniform sampler2D shade_map:hint_default_white,filter_linear_mipmap,repeat_disable;
uniform vec3 light_filter=vec3(1.);
varying vec3 normal;
varying vec3 pigment;
varying vec2 mask_uv;

void vertex(){
 float type=UV2.x;
 bool grass=type>1.5&&type<2.5;
 float phase=INSTANCE_CUSTOM.z*6.283185;
 float height=length(MODEL_MATRIX[1].xyz);
 vec3 p=VERTEX*height;
 float gust=sin(p.x*1.62+p.z*.81-TIME*2.12+phase)+.51*sin(p.z*2.84-TIME*1.52+p.y*.43+phase);
 vec2 wind=local_wind(MODEL_MATRIX);
 float flex=1.;
 if(grass){
  // The bottom of tile 2 is at UV.y == 1. Pin and tuck in the roots.
  flex=min(1.,height)*(1.-UV.y);
  VERTEX.xz*=1.-.20*UV.y;
  VERTEX.y=VERTEX.y*.87-.032*UV.y;
 }
 VERTEX.xz+=wind*COLOR.a*flex*(.07+gust*.087)/max(.43,length(MODEL_MATRIX[0].xyz));
 float shade=1.;
 if(INSTANCE_CUSTOM.w>.5){
  shade=textureLod(shade_map,INSTANCE_CUSTOM.xy,0.).r;
  float distance_m=length(MODELVIEW_MATRIX[3].xyz);
  // The camera boom can skim the bank. Sink each clump as a whole so
  // the blades keep their shapes at either end of the visible range.
  float clear=1.-smoothstep(.82,1.83,distance_m);
  VERTEX.y-=grass?.64*max(clear,smoothstep(16.,39.,distance_m)):.94*clear;
 }
 // Store coverage in alpha, veins and varying colour in the other channels.
 mask_uv=type>2.5 ? vec2(.745,.747) : (UV*.982+.009+vec2(mod(type,2.),floor(type*.5)))*.5;
 normal=normalize(MODEL_NORMAL_MATRIX*NORMAL);
 if(grass){
  normal=normalize(MODEL_MATRIX[1].xyz+.30*height*normal);
  // The fan already carries darker roots. Blend in the local turf palette.
  pigment=(COLOR.rgb*.68+vec3(.052,.090,.009))*(.53+.47*shade);
 }else{
  pigment=COLOR.rgb*mix(vec3(.34,.43,.39),vec3(1.),shade);
 }
 // The nursery bakes all shoots in linear light, including the trees
 // and low scrub. Keep the atlas as a separate vein / coverage mask.
 if(OUTPUT_IS_SRGB)pigment=sqrt(pigment);
 pigment*=mix(vec3(.81,.89,1.04),vec3(1.17,1.06,.81),INSTANCE_CUSTOM.z);
}
void fragment(){
 vec4 lobes=texture(sprays,mask_uv);
 if(lobes.a<.38 || dot(VERTEX,VERTEX)<.57)discard;
 vec3 tint=pigment*lobes.rgb*1.67;
 vec3 n=normalize(normal);
 NORMAL=normalize(mat3(VIEW_MATRIX)*n);
 ALBEDO=tint;
 EMISSION=tint*light_filter*vec3(.137,.158,.084)*(.39+.65*max(.0,n.y));
 BACKLIGHT=tint*vec3(.65,.57,.29);
 ROUGHNESS=.75;
}
