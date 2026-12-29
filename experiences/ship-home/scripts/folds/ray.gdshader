// SPDX-License-Identifier: GPL-3.0-or-later
shader_type spatial;
render_mode unshaded,blend_add,cull_disabled,shadows_disabled,depth_draw_never;
uniform vec3 tint=vec3(1.,.39,.05);
uniform float time=0.;
uniform float tuned=0.;
uniform float pitch=0.;
void vertex(){
 if(pitch>0.){
  float beat=time*(3.1+pitch*.46);
  float lobe=sin(UV.x*3.141593*floor(pitch+.5))*sin(3.141593*UV.x);
  VERTEX.y+=lobe*cos(beat)*.79;
  VERTEX.x+=lobe*sin(beat)*.24;
 }
}
void fragment(){
 float pulse=pow(.5+.5*cos(UV.x*37.699-time*6.),4.);
 float edge=abs(UV.y);
 float halo=pow(max(0.,1.-edge),2.);
 float core=1.-smoothstep(.016,.21,edge);
 vec3 dye=mix(tint,vec3(.18,1.,.86),tuned);
 ALBEDO=mix(dye,vec3(1.),core*(.41+.32*pulse));
 if(OUTPUT_IS_SRGB)ALBEDO=sqrt(ALBEDO);
 ALPHA=clamp(.38*halo+.71*core+.24*pulse*halo,0.,1.);
}
