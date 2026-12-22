// SPDX-License-Identifier: GPL-3.0-or-later
shader_type spatial;
render_mode unshaded,cull_disabled;
uniform sampler2D eddies:repeat_enable,filter_linear_mipmap;
uniform vec3 light_filter=vec3(1.);
varying vec3 pos;
varying vec2 grain;
void vertex(){
 pos=VERTEX;
 grain=vec2(VERTEX.x+.48*VERTEX.z,VERTEX.y-.36*VERTEX.z);
}
void fragment(){
 float knots=texture(eddies,grain*vec2(.19,.065)).r;
 float flecks=texture(eddies,grain*.89+knots*.09).r;
 float pulse=.9+.1*sin(TIME*1.78+pos.y*.67+pos.z*.15);
 vec3 tone=COLOR.rgb;
 if(UV.x>.5){
  float foam=texture(eddies,vec2(UV.x*.7,UV.y*.06+TIME*.37)).r;
  ALBEDO=mix(vec3(.015,.27,.34),vec3(.56,.97,.88),smoothstep(.32,.79,foam))*light_filter+vec3(.01,.055,.068);
 }else if(UV.x<-.5){
  float swirl=texture(eddies,UV*vec2(.097,.012)).r;
  float band=sin(UV.x*15.+swirl*8.+knots*1.4);
  float moss=smoothstep(.46,.79,.81*swirl+.19*flecks);
  vec3 timber=tone*(.72+.56*knots+.15*band);
  ALBEDO=mix(timber,vec3(.067,.16,.09)*(.53+flecks),moss)*light_filter;
 }else{
  float bark=.61+knots*.54+flecks*.22;
  ALBEDO=tone*(light_filter*bark+UV.y*pulse);
 }
}
