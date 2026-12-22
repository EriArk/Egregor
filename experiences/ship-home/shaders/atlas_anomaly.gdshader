// SPDX-License-Identifier: GPL-3.0-or-later
shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, cull_disabled, fog_disabled;
uniform float accent=0.;
varying float separation;
void vertex(){
 // Two edges of the same spatial filament. Keep thin cores legible at map distance.
 vec3 at=(MODELVIEW_MATRIX*vec4(VERTEX,1.)).xyz;
 vec3 tangent=normalize(mat3(MODELVIEW_MATRIX)*NORMAL);
 vec3 across=cross(normalize(at),tangent);
 float sin_angle=length(across);
 separation=smoothstep(.01,.32,sin_angle);
 float width=UV2.x*length(MODELVIEW_MATRIX[0].xyz);
 at+=UV.y*max(width,.0035*abs(at.z))*across/max(sin_angle,.0001);
 POSITION=PROJECTION_MATRIX*vec4(at,1.);
}
void fragment(){
 float u=UV.x;
 float phase=UV2.y;
 float v=UV.y;
 float beat=.5+.5*sin(u*17.-TIME*.92+phase);
 float w=abs(v+.055*sin(51.*u+phase));
 float trace=max(.042,.58*fwidth(v));
 float core=exp(-w*w/(trace*trace))*(.05/trace);
 float veil=exp(-3.8*w*w)*(1.-smoothstep(.6,1.,w));
 float thread=exp(-abs(v-.32*sin(u*17.+phase))*24.);
 vec3 glow=mix(COLOR.rgb,vec3(.82,.97,1.),.42*beat)*core;
 glow+=COLOR.rgb*(.21*thread+.82*exp(-w*9.)+.19*veil);
 glow*=separation*(.48+.33*beat+.24*accent);
 ALBEDO=OUTPUT_IS_SRGB?sqrt(glow)*.67:glow;
 ALPHA=.87;
}
