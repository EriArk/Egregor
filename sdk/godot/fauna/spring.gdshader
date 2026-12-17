// SPDX-License-Identifier: GPL-3.0-or-later
shader_type spatial;
render_mode diffuse_burley, specular_schlick_ggx;
varying vec2 bed;
void vertex(){
 bed=VERTEX.xz;
}
void fragment(){
 float r=length(bed);
 float ripples=sin(28.*r-3.8*TIME+0.24*sin(12.*bed.y+TIME));
 float rim=smoothstep(0.42,0.92,r);
 vec3 deep=vec3(.009,.107,.174);
 vec3 shore=vec3(.05,.46,.41);
 float glint=smoothstep(.89,1.,ripples)*smoothstep(.16,.85,r);
 ALBEDO=mix(deep,shore,rim)+vec3(.19,.38,.34)*glint;
 EMISSION=ALBEDO*.24;
 ROUGHNESS=.2;
 NORMAL=normalize(NORMAL+VIEW_MATRIX[0].xyz*(.036*ripples));
}
