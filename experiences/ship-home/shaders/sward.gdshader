// SPDX-License-Identifier: GPL-3.0-or-later
shader_type spatial;
render_mode cull_disabled, specular_disabled;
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
 growth=COLOR.rgb*mix(vec3(.59,.66,.53),vec3(1.12,1.06,.82),UV.y);
}
void fragment(){
 ALBEDO=growth;
}
void light(){
 if(LIGHT_IS_DIRECTIONAL){
  DIFFUSE_LIGHT+=ALBEDO*LIGHT_COLOR*ATTENUATION*(.103+.134*abs(dot(LIGHT,NORMAL)));
 }else{
  DIFFUSE_LIGHT+=ALBEDO*LIGHT_COLOR*ATTENUATION*abs(dot(LIGHT,NORMAL))/PI;
 }
}
