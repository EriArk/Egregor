// SPDX-License-Identifier: GPL-3.0-or-later
shader_type spatial;
render_mode unshaded, cull_disabled;
uniform vec3 light_filter=vec3(1.);
uniform sampler2D eddies:repeat_enable,filter_linear_mipmap;
varying vec2 pos;
varying vec3 dye;
void vertex(){
 vec3 base=MODEL_MATRIX[3].xyz;
 float t=TIME*1.36+base.x*.9+VERTEX.x*.41;
 VERTEX.x+=UV.x*.13*sin(t);VERTEX.z+=UV.x*.08*cos(t*.79);
 pos=vec2(VERTEX.x+VERTEX.z*.57,VERTEX.y*.48-VERTEX.z*.22);
 dye=COLOR.rgb*(.96+.17*sin(base.z*.77)+.1*sin(base.x*.67));
}
void fragment(){
 float wood=texture(eddies,pos*vec2(.53,.31)).r;
 vec3 pigment=mix(dye,sqrt(max(dye,vec3(.0))),.47);
 ALBEDO=pigment*(light_filter*(.68+wood*.62)+UV.y);
}
