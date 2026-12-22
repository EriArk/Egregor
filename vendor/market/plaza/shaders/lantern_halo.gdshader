// SPDX-License-Identifier: GPL-3.0-or-later
shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, shadows_disabled, cull_disabled;
varying float fade;
void vertex(){
    vec4 eye=MODELVIEW_MATRIX*vec4(0.,0.,0.,1.);
    fade=smoothstep(1.,2.2,-eye.z)*(1.-smoothstep(12.,27.,-eye.z));
    float pulse=sin(TIME*1.65+MODEL_MATRIX[3].x*.51+MODEL_MATRIX[3].z*.43);
    fade*=1.+.09*pulse;
    eye.xy+=VERTEX.xy*smoothstep(0.,.035,fade);
    eye.z+=.21;
    POSITION=PROJECTION_MATRIX*eye;
}
void fragment(){
    vec2 q=UV*2.-1.;
    ALBEDO=vec3(1.,.53,.16);
    ALPHA=.28*fade*exp2(-5.65*dot(q,q));
}
