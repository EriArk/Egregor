// SPDX-License-Identifier: GPL-3.0-or-later
shader_type spatial;
render_mode ambient_light_disabled, specular_disabled, cull_disabled;
uniform vec3 light_filter=vec3(1.);
uniform sampler2D sprays:filter_linear_mipmap,repeat_disable;
uniform sampler2D eddies:repeat_enable,filter_linear_mipmap;
varying vec2 pos;
varying vec3 dye;
#include "res://shaders/leaf_wind.gdshaderinc"
void vertex(){
 vec2 wind=local_wind(MODEL_MATRIX);
 vec3 base=MODEL_MATRIX[3].xyz;
 float t=TIME*1.36+base.x*.9+VERTEX.x*.41;
 VERTEX.xz+=wind*UV.x*(.08+.16*sin(t)+.075*cos(t*.79));
 pos=vec2(VERTEX.x+VERTEX.z*.57,VERTEX.y*.48-VERTEX.z*.22);
 dye=COLOR.rgb*(.96+.17*sin(base.z*.77)+.1*sin(base.x*.67));
}
void fragment(){
 float wood=texture(eddies,pos*vec2(.53,.31)).r;
 vec3 pigment=mix(dye,sqrt(max(dye,vec3(.0))),.47);
 // Sweep colours were authored in linear space. GL composites in sRGB.
 if(OUTPUT_IS_SRGB)pigment=sqrt(max(pigment,vec3(.0)));
 if(UV2.x>.5){
  vec4 cut=texture(sprays,UV2-vec2(1.,0.));
  if(cut.a<.43)discard;
  pigment*=.4+.87*cut.r;
 }
 ALBEDO=pigment*(.68+wood*.62);
 EMISSION=ALBEDO*light_filter*vec3(.31,.39,.48)+pigment*UV.y;
}
void light(){
 float facing=dot(NORMAL,LIGHT);
 float wrap=LIGHT_IS_DIRECTIONAL ? .035+.215*smoothstep(-.55,.93,facing) : max(facing,.0)/PI;
 DIFFUSE_LIGHT+=ALBEDO*LIGHT_COLOR*ATTENUATION*wrap;
}
