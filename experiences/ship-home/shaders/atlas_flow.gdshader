// SPDX-License-Identifier: GPL-3.0-or-later
shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, cull_disabled, fog_disabled;
uniform float opacity=1.;
uniform sampler2D eddies:repeat_enable,filter_linear_mipmap;
varying float near_fade;
void vertex(){
 vec3 p=(MODELVIEW_MATRIX*vec4(VERTEX,1.)).xyz;
 vec3 tangent=mat3(MODELVIEW_MATRIX)*NORMAL;
 vec3 side=cross(normalize(p),tangent);
 float extent=length(side);
 p+=UV.y*side/max(.001,extent)*UV2.x;
 near_fade=smoothstep(15.,210.,-p.z)*smoothstep(.01,.32,extent);
 POSITION=PROJECTION_MATRIX*vec4(p,1.);
}
void fragment(){
 float t=UV.x;
 float x=UV.y;
 float n=texture(eddies,vec2(2.4*t-TIME*.003+UV2.y,.27*x)).r;
 float offset=x+.35*(n-.5)+.075*sin(27.*t+UV2.y);
 float veil=exp(-offset*offset*4.)*(.30+1.34*n*n);
 float fold=exp(-abs(offset-.11*sin(t*43.+UV2.y)) * 26.);
 float light=(.055*veil+.066*fold)*(.42+.55*smoothstep(.04,.34,t));
 vec3 dye=COLOR.rgb;
 ALBEDO=OUTPUT_IS_SRGB?sqrt(dye)*2.15:dye;
 ALPHA=light*opacity*near_fade*(1.-smoothstep(.76,1.,abs(x)));
}
