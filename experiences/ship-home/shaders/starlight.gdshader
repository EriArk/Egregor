// SPDX-License-Identifier: GPL-3.0-or-later
shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, shadows_disabled, fog_disabled, cull_disabled;
uniform float visibility = 1.;
varying float brightness;
void vertex(){
    vec4 eye = MODELVIEW_MATRIX*vec4(0.,0.,0.,1.);
    brightness = INSTANCE_CUSTOM.r;
    // A soft subpixel core and a faint halo share a single billboard.
    eye.xy += VERTEX.xy * length(MODEL_MATRIX[0].xyz);
    POSITION = PROJECTION_MATRIX*eye;
}
void fragment(){
    vec2 q = abs(UV*2.-1.);
    float r2 = dot(q,q);
    float spike = max(0.,1.-min(q.x,q.y)*16.)*max(0.,1.-r2);
    float halo = .14*exp2(-6.*r2) + .28*spike*step(.93,brightness);
    ALBEDO = COLOR.rgb*(2.9*exp2(-96.*r2)+halo)*(.28+brightness*brightness*1.5);
    ALPHA = visibility;
}
