// SPDX-License-Identifier: GPL-3.0-or-later
shader_type spatial;
render_mode unshaded, cull_disabled, blend_add, depth_draw_never, fog_disabled;
uniform float fade=1.;
float line(float d,float width){
 return 1.-smoothstep(0.,max(.01,width),abs(d));
}
void fragment(){
 vec2 p=(UV-.5)*70.;
 float r=length(p);
 float edge=max(.01,fwidth(r));
 float theta=atan(p.x+.00001,p.y);
 float band=abs(mod(r+5.,10.)-5.);
 float arc=line(band,edge*1.12);
 float ticks=line(sin(theta*60.),.27)*line(r-30.,.73);
 float major=line(sin(theta*12.),.09)*line(r-30.,1.3);
 float spoke=line(min(abs(p.x),abs(p.y)),edge);
 float ink=.054+.07*(1.-r/32.)+.37*arc+.25*ticks+.56*major+.16*spoke;
 vec3 tint=vec3(.042,.27,.37);
 ALBEDO=OUTPUT_IS_SRGB?sqrt(tint):tint;
 ALPHA=ink*fade*(1.-smoothstep(30.6,33.,r));
}
