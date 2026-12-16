// SPDX-License-Identifier: GPL-3.0-or-later
shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, cull_disabled, fog_disabled;
uniform float opacity=1.;
uniform sampler2D eddies:repeat_enable,filter_linear_mipmap;
void fragment(){
 vec2 p=UV*2.-1.;
 float r=length(p);
 float a=atan(p.y,p.x+.000001);
 float twist=r*2.2;
 vec2 q=vec2(p.x*cos(twist)-p.y*sin(twist),p.x*sin(twist)+p.y*cos(twist));
 vec2 wave=texture(eddies,q*.61).rg-.5;
 float dust=texture(eddies,2.*q+wave*.32).r;
 float grain=texture(eddies,q*6.+wave*.43).r;
 float warp=r+wave.x*.16+sin(a*5.+2.*r)*.024;
 float ring=smoothstep(.12,.55,warp)*(1.-smoothstep(.64,.95,warp));
 float cloud=pow(clamp(.08+dust*.77+grain*.29,0.,1.),3.);
 float current=.5+.5*cos(3.*a-6.*warp);
 vec3 dye=mix(vec3(.19,.25,.67),vec3(.06,.45,.49),current);
 dye=mix(dye,vec3(.66,.21,.45),smoothstep(.46,.98,sin(2.*a+warp*9.))*.72);
 vec3 light=dye*ring*(.009+.20*cloud);
 light+=vec3(.76,.32,.085)*exp(-r*14.)*(.02+cloud*.22);
 ALBEDO=OUTPUT_IS_SRGB?sqrt(light)*.85:light;
 ALPHA=opacity*smoothstep(.008,.06,r)*(1.-smoothstep(.88,.98,r));
}
