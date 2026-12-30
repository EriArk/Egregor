// SPDX-License-Identifier: GPL-3.0-or-later
shader_type spatial;
render_mode ambient_light_disabled, specular_disabled, cull_disabled;
uniform vec3 light_filter=vec3(1.);
uniform sampler2D sprays:filter_linear_mipmap,repeat_disable;
uniform sampler2D eddies:repeat_enable,filter_linear_mipmap;
varying vec2 pos;
varying vec3 dye;
#include "res://shaders/leaf_wind.gdshaderinc"
#include "res://shaders/spray_outline.gdshaderinc"
void vertex(){
 vec2 wind=local_wind(MODEL_MATRIX);
 vec3 base=MODEL_MATRIX[3].xyz;
 float t=TIME*1.36+base.x*.9+VERTEX.x*.41;
 VERTEX.xz+=wind*UV.x*(.08+.16*sin(t)+.075*cos(t*.79));
 pos=vec2(VERTEX.x+VERTEX.z*.57,VERTEX.y*.48-VERTEX.z*.22);
 dye=COLOR.rgb*(.96+.17*sin(base.z*.77)+.1*sin(base.x*.67));
}
void fragment(){
 bool bark=UV2.x<-.5;
 vec2 grain=texture(eddies,pos*(bark ? vec2(1.17,.21) : vec2(.53,.31))).rg;
 float wood=grain.r;
 vec3 pigment=mix(dye,sqrt(max(dye,vec3(.0))),.47);
 // Sweep colours were authored in linear space. GL composites in sRGB.
 if(OUTPUT_IS_SRGB)pigment=sqrt(max(pigment,vec3(.0)));
 // 1–2 legacy foliage, 3–4 wet shoots, 5–6 distant folded leaves.
 if(bark){
  pigment*=.77+.38*smoothstep(.25,.68,wood);
  pigment=mix(pigment,pigment*vec3(.56,1.34,.94),smoothstep(.48,.84,grain.g));
 }else if(UV2.x>4.5){
  float folded=spray_outline(vec2(2.*(UV2.x-5.)-1.,1.-UV2.y),grain.g);
  if(folded<0.)discard;
  pigment*=folded*.87;
 }else if(UV2.x>.5){
  bool fen=UV2.x>2.5;
  vec2 tip=UV2-vec2(fen ? 3. : 1.,0.);
  vec4 cut=texture(sprays,tip);
  float filling=0.;
  if(fen){
   vec2 core=spray_core(tip);
   filling=core.x*core.y*.35;
  }
  if(cut.a+filling<.43)discard;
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
