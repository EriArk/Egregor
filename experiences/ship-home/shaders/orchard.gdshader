// SPDX-License-Identifier: GPL-3.0-or-later
shader_type spatial;
render_mode ambient_light_disabled, specular_disabled, cull_disabled;
uniform vec3 light_filter=vec3(1.);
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
 vec3 bark=mix(vec3(.31,.21,.165),sqrt(COLOR.rgb),.52*smoothstep(-.04,.31,VERTEX.y)+.28);
 vec3 green=mix(vec3(.063,.215,.21),canopy.rgb,.35+.65*h);
 green*=mix(vec3(1.08,1.,.85),vec3(.74,.93,1.08),.5+.5*sin(gust));
 dye=mix(bark,green*(.54+.69*COLOR.rgb),crown);
 fibre=vec2(VERTEX.x+.56*VERTEX.z,VERTEX.y-.24*VERTEX.z)*mix(vec2(3.7,.23),vec2(1.18,1.45),crown);
 VERTEX.xz+=wind*(.024*h*(.72+sin(TIME*1.15+gust))+crown*UV.x*.009*sin(TIME*2.3+gust+VERTEX.z*25.));
}
void fragment(){
 float speck=texture(eddies,fibre).r;
 float tips=smoothstep(.56,.74,texture(eddies,fibre*2.7+speck*.066).r);
 vec3 leaf=dye*(.82+.36*speck+.21*tips);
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
