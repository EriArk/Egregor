// SPDX-License-Identifier: GPL-3.0-or-later
shader_type spatial;
render_mode unshaded, blend_add, cull_disabled, depth_draw_never, fog_disabled;
uniform vec3 ray;
uniform vec3 radiance;
uniform float reach;
uniform sampler2D eddies : repeat_enable, filter_linear_mipmap;
varying float gain;
varying float seed;
void vertex(){
 // Ribbons turn about the light ray, never the camera. Start just inside
 // each crown, let real branches and raised ground cut the shafts short.
 float h=INSTANCE_CUSTOM.x;
 seed=INSTANCE_CUSTOM.y;
 vec3 top=MODELVIEW_MATRIX[3].xyz;
 float d=length(top);
 vec3 sun=mat3(MODELVIEW_MATRIX)*ray;
 vec3 side=cross(sun,normalize(top+vec3(.00001)));
 float width=length(side);
 gain=smoothstep(.05,.42,width)*smoothstep(2.,6.,d)*(1.-smoothstep(reach*.58,reach,d));
 float length_m=h*min(1.68,1.04/max(ray.y,.01));
 float spread=h*mix(.28,.095,UV.y)*(1.+.38*seed);
 vec3 point=top-sun*length_m*UV.y+side/max(.0001,width)*VERTEX.x*spread*2.;
 POSITION=PROJECTION_MATRIX*vec4(mix(top,point,smoothstep(0.,.002,gain)),1.);
}
void fragment(){
 float x=UV.x*2.-1.;
 float edge=1.-smoothstep(.06,.98,abs(x));
 float soft=smoothstep(0.,.19,UV.y)*(1.-smoothstep(.37,1.,UV.y));
 float dust=texture(eddies,vec2(x*.095+seed,UV.y*.04+TIME*.004)).r;
 float bands=.63+.37*sin(x*14.+seed*83.+sin(TIME*.72+seed*19.));
 ALBEDO=radiance;
 ALPHA=gain*edge*soft*(.34+dust)*bands;
}
