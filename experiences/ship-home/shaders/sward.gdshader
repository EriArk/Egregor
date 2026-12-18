// SPDX-License-Identifier: GPL-3.0-or-later
shader_type spatial;
render_mode cull_disabled, specular_disabled;
uniform sampler2D blades:filter_linear_mipmap,repeat_disable;
uniform sampler2D shade_map:hint_default_white,filter_linear_mipmap,repeat_disable;
varying vec3 growth;
#include "res://shaders/leaf_wind.gdshaderinc"
void vertex(){
 vec2 wind=local_wind(MODEL_MATRIX);
 vec3 base=MODEL_MATRIX[3].xyz;
 float bend=max(0.,VERTEX.y);
 float d=length(MODELVIEW_MATRIX[3].xyz);
 float gust=sin(TIME*1.74+base.x*.62+base.z*.24+VERTEX.z);
 VERTEX.xz+=bend*(.29*gust+.27)*wind;
 VERTEX.y-=bend*smoothstep(14.,51.,d);
 float shade=1.-textureLod(shade_map,INSTANCE_CUSTOM.xy,0.).r;
 vec3 tint=OUTPUT_IS_SRGB ? COLOR.rgb : pow(COLOR.rgb,vec3(1.68));
 growth=tint*mix(vec3(.26,.36,.32),vec3(1.45,1.28,.89),UV.y);
 growth*=mix(vec3(1.),vec3(.28,.44,.59),shade);
}
void fragment(){
 vec4 fan=texture(blades,vec2(UV.x,1.-UV.y));
 if(fan.a<.3)discard;
 ALBEDO=growth*(.47+.62*fan.r);
}
void light(){
 if(LIGHT_IS_DIRECTIONAL){
  DIFFUSE_LIGHT+=ALBEDO*LIGHT_COLOR*ATTENUATION*(.103+.134*abs(dot(LIGHT,NORMAL)));
 }else{
  DIFFUSE_LIGHT+=ALBEDO*LIGHT_COLOR*ATTENUATION*abs(dot(LIGHT,NORMAL))/PI;
 }
}
