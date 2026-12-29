// SPDX-License-Identifier: GPL-3.0-or-later
shader_type spatial;
render_mode unshaded,cull_disabled,shadows_disabled;
uniform sampler2D waves : filter_linear_mipmap,repeat_enable;
uniform bool tear=false;
uniform float time=0.;
uniform float signal=0.;
uniform float focus=0.;
varying vec3 ink;

void vertex(){ink=COLOR.rgb;}
void fragment(){
 vec2 uv=UV;
 vec3 base=ink;
 if(tear){
  // A cool dark recess, narrow hot lips, a second sky inside the cut.
  float fleck=texture(waves,uv*vec2(2.9,.27)+vec2(-time*.014,time*.021)).r;
  float gauze=texture(waves,vec2(uv.x*1.71+.073*fleck,uv.y*.17-time*.034)).r;
  float edge=abs(uv.y);
  float plume=smoothstep(.32,.76,gauze)*smoothstep(.26,.91,edge);
  vec3 tint=mix(vec3(.26,.051,.74),vec3(.086,.83,1.),focus);
  base=vec3(.004,.004,.028)+tint*(.41*plume+.08*fleck*fleck);
  base+=ink*(.16+pow(edge,7.))*(.63+fleck*.42);
  base+=vec3(.92,.72,.58)*smoothstep(.894,.995,edge);
 }else{
  vec2 s=vec2(uv.x*6.-time*.21,uv.y);
  float fibre=texture(waves,s*vec2(.41,.81)).r;
  float stripe=.5+.5*cos(uv.y*31.416+uv.x*75.398+fibre*2.-time*1.23);
  float rim=pow(1.-clamp(abs(dot(NORMAL,VIEW)),0.,1.),1.78);
  float pulse=pow(.5+.5*cos(s.x*6.283),3.);
  base=ink*(.22+.5*stripe+.38*pulse+.68*rim)*(.43+.81*fibre);
  base+=vec3(.34,.51,.59)*(.43*rim+.26*pulse*stripe);
 }
 ALBEDO=mix(base,base.gbr*vec3(.77,1.08,1.14),.39*focus)*(1.+.16*signal);
 if(OUTPUT_IS_SRGB)ALBEDO=sqrt(max(vec3(.0),ALBEDO));
}
