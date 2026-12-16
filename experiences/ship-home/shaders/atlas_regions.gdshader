// SPDX-License-Identifier: GPL-3.0-or-later
shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, cull_disabled, fog_disabled;
uniform float focus_distance=1700.;
varying float fade;
varying vec4 style;
varying float proximity;
void vertex(){
 style=INSTANCE_CUSTOM;
 vec4 centre=MODELVIEW_MATRIX[3];
 fade=1.-.92*smoothstep(.28,1.,abs(centre.z+focus_distance)/max(130.,focus_distance));
 proximity=1.-smoothstep(85.,1030.,-centre.z);
 // Constant screen-space minimum with a small depth cue. The point and
 // pointer picker share exactly the same projected centre at every zoom.
 float size=mix(6.8,13.,proximity)+style.y*4.6+style.z*5.;
 vec4 projected=PROJECTION_MATRIX*centre;
 projected.xy+=VERTEX.xy*(size/648.)*2.*vec2(VIEWPORT_SIZE.y/VIEWPORT_SIZE.x,1.)*projected.w;
 POSITION=projected;
}
void fragment(){
 vec2 p=UV*2.-1.;
 float rr=dot(p,p);
 vec3 dye=mix(vec3(.24,.62,.82),vec3(.62,.47,.91),style.x);
 dye=mix(dye,vec3(1.,.60,.21),style.z);
 dye=mix(dye,vec3(.20,1.,.79),style.w);
 float pin=exp(-42.*rr);
 float halo=exp(-6.*rr);
 float settled=style.z*exp(-13.*(abs(p.x)+abs(p.y)));
 float energy=(.27+.31*style.y+.32*proximity)+style.z*.6;
 vec3 light=(dye*(pin+.08*halo+settled)+vec3(.45*pin*pin))*energy;
 ALBEDO=OUTPUT_IS_SRGB?sqrt(light):light;
 ALPHA=fade*(1.-smoothstep(.64,1.,rr));
}
