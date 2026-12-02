// SPDX-License-Identifier: GPL-3.0-or-later
shader_type spatial;
render_mode unshaded, blend_add, shadows_disabled, depth_draw_never;
#include "res://shaders/phosphor.gdshaderinc"
void fragment(){
 vec2 p=(UV-0.5)*0.51;
 float r=length(p);
 float d=min(abs(r-0.235),min(abs(r-0.155),abs(r-0.08)));
 float axis=min(abs(p.x),abs(p.y));
 float crosshair=exp(-axis*510.0)*(1.0-smoothstep(.19,.23,r));
 float chevron=exp(-abs(abs(p.x)+p.y*.74)*350.0)*smoothstep(-.034,-.027,p.y)*(1.0-smoothstep(.022,.028,p.y));
 ALBEDO=vec3(.17,.77,.91);
 ALPHA=(.32*phosphor_line(d,420.0,.14)+.12*crosshair+.67*chevron)*(1.0-smoothstep(.241,.25,r));
}
