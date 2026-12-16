// SPDX-License-Identifier: GPL-3.0-or-later
shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, shadows_disabled, fog_disabled, cull_disabled;
uniform float visibility = 1.;
uniform vec3 offset;
uniform float local_angle;
varying float brightness;
varying float scatter;
void vertex(){
 // The angular catalogue is stable on a turn. Only the closer concentrations
 // move on a long trip. Keep each core sampled even at a reduced render scale.
 vec3 dir=MODEL_MATRIX[3].xyz;
 if(INSTANCE_CUSTOM.y>0.){
  vec3 local=transpose(mat3(MODEL_MATRIX))*dir/1600.;
  float a=local_angle*(1.+INSTANCE_CUSTOM.y);
  local.xz=mat2(vec2(cos(a),sin(a)),vec2(-sin(a),cos(a)))*local.xz;
  dir=mat3(MODEL_MATRIX)*(local-offset*INSTANCE_CUSTOM.y);
 }
 dir=normalize(dir);
 vec3 eye=mat3(VIEW_MATRIX)*dir;
 brightness=INSTANCE_CUSTOM.x;
 scatter=INSTANCE_CUSTOM.z;
 float diameter=(7.+12.*brightness)*max(1.,VIEWPORT_SIZE.y/1040.);
 POSITION=PROJECTION_MATRIX*vec4(eye,1.);
 POSITION.xy+=VERTEX.xy*2.*diameter*POSITION.w/VIEWPORT_SIZE;
 POSITION.z=CLIP_SPACE_FAR*POSITION.w;
}
void fragment(){
 vec2 p=abs(UV*2.-1.);
 float r=dot(p,p);
 float rays=max(0.,1.-min(p.x,p.y)*18.)*pow(max(0.,1.-r),3.);
 float bloom=.045*exp2(-7.*r)+.24*rays*smoothstep(.78,.97,brightness);
 float energy=.039+.32*scatter*scatter+1.34*brightness*brightness;
 ALBEDO=COLOR.rgb*energy*(1.46*exp2(-53.*r)+bloom);
 ALPHA=visibility;
}
