// SPDX-License-Identifier: GPL-3.0-or-later
shader_type spatial;
render_mode ambient_light_disabled, specular_disabled, cull_disabled;
uniform vec3 light_filter=vec3(1.);
uniform sampler2D sprays:filter_linear_mipmap,repeat_disable;
uniform sampler2D eddies : filter_linear_mipmap, repeat_enable;
uniform vec4 canopy : source_color=vec4(.63,.8,.4,1.);
varying vec3 dye;
varying vec2 fibre;
varying float crown;
#include "res://shaders/leaf_wind.gdshaderinc"
void vertex(){
 vec2 wind=local_wind(MODEL_MATRIX);
 vec3 base=MODEL_MATRIX[3].xyz;
 float gust=base.x*.42+base.z*.28;
 float h=smoothstep(.42,1.25,VERTEX.y);
 // All wood has UV.y=0, including the highest forks.
 crown=step(.5,UV.y);
 vec3 bark=mix(vec3(.078,.055,.048),COLOR.rgb,.67+.33*smoothstep(-.04,.31,VERTEX.y));
 vec3 green=mix(vec3(.063,.215,.21),canopy.rgb,.35+.65*h);
 green*=mix(vec3(1.08,1.,.85),vec3(.74,.93,1.08),.5+.5*sin(gust));
 bark=bark*(1.21-.38*smoothstep(.29,.73,VERTEX.y))+vec3(.011,.016,.023);
 dye=mix(bark,green*(.25+1.13*COLOR.rgb),crown);
 fibre=vec2(VERTEX.x+.56*VERTEX.z,VERTEX.y-.24*VERTEX.z)*mix(vec2(3.7,.23),vec2(1.18,1.45),crown);
 VERTEX.xz+=wind*(.024*h*(.72+sin(TIME*1.15+gust))+crown*UV.x*.009*sin(TIME*2.3+gust+VERTEX.z*25.));
}
void fragment(){
 float tips=.0;
 vec3 leaf=dye;
 if(UV2.x>.5){
  vec4 cut=texture(sprays,UV2-vec2(1.,0.));
  if(cut.a<.43)discard;
  leaf*=.49+.87*cut.r;
  tips=smoothstep(.73,.99,cut.r)*(1.-UV2.y);
 }else{
  float speck=texture(eddies,fibre).r;
  float rib=texture(eddies,fibre*2.7+speck*.066).r;
  leaf*=.52+.76*speck+.34*smoothstep(.33,.69,rib);
 }
 if(OUTPUT_IS_SRGB)leaf=sqrt(max(vec3(.0),leaf));
 ALBEDO=leaf;
 EMISSION=leaf*light_filter*vec3(.23,.29,.38)+light_filter*vec3(.065,.052,.016)*tips*crown;
}
void light(){
 if(LIGHT_IS_DIRECTIONAL){
  float wrap=smoothstep(-.62,.9,dot(NORMAL,LIGHT));
  DIFFUSE_LIGHT+=ALBEDO*LIGHT_COLOR*ATTENUATION*(.031+.236*wrap);
 }else{
  DIFFUSE_LIGHT+=ALBEDO*LIGHT_COLOR*ATTENUATION*max(.0,dot(NORMAL,LIGHT))/PI;
 }
}
