// SPDX-License-Identifier: GPL-3.0-or-later
// Bronze solar glass. Reflection vectors follow the curved brow of the tram.
shader_type spatial;
render_mode cull_disabled, blend_mix, depth_draw_never, diffuse_burley, specular_schlick_ggx;
varying vec3 local_coord;
void vertex(){
 local_coord=VERTEX;
}
void fragment() {
 vec3 p=local_coord;
 bool front=p.z> -2.451;
 vec3 r=(INV_VIEW_MATRIX*vec4(reflect(-VIEW,NORMAL),0.)).xyz;
 float edge=pow(1.0-clamp(abs(dot(NORMAL,VIEW)),.0,1.),3.);
 float sky=smoothstep(-.045,.26,r.y);
 float spire=1.-smoothstep(.0,.25,2.78-p.y);
 float curtain=smoothstep(2.1,2.53,p.x)*(1.-smoothstep(-2.73,-2.44,p.z));
 float facing=1.-abs(dot(NORMAL,VIEW));
 float arc=smoothstep(.026,.325,facing);
 ALBEDO=front?mix(vec3(.069,.061,.042),vec3(.255,.353,.394),arc):vec3(.083,.079,.068);
 METALLIC=.922;
 ROUGHNESS=.031;
 CLEARCOAT=.54;
 CLEARCOAT_ROUGHNESS=.048;
 EMISSION=mix(vec3(.004,.002,.0),vec3(.011,.026,.050),sky*arc);
 ALPHA=min(.92,(front?.685:.25)+edge*.29+spire*.13+curtain*.42);
}
void light() {
 float soft=pow(max(dot(reflect(-LIGHT,NORMAL),VIEW),0.0),28.);
 SPECULAR_LIGHT+=LIGHT_COLOR*ATTENUATION*.004*soft;
}
