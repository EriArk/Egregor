// SPDX-License-Identifier: GPL-3.0-or-later
shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, fog_disabled, shadows_disabled;
varying float intensity;
varying vec3 tint;
void vertex(){
    float phase = TIME*INSTANCE_CUSTOM.x+INSTANCE_CUSTOM.y;
    vec3 drift = vec3(.11*sin(phase),.15*cos(phase*.75),.07*cos(phase));
    vec3 p = (MODELVIEW_MATRIX*vec4(drift,1.)).xyz;
    float depth = max(.0,-p.z);
    float radius = max(INSTANCE_CUSTOM.z, depth*.004);
    intensity = (.52+.47*sin(phase*1.3))*smoothstep(.6,1.8,depth)
              *(1.-smoothstep(4.,8.,depth))*min(1.,INSTANCE_CUSTOM.z/radius);
    tint = COLOR.rgb;
    POSITION = PROJECTION_MATRIX*vec4(p+vec3(VERTEX.xy*radius,0.),1.);
}
void fragment(){
    vec2 p = UV*2.-1.;
    float glow = max(0.,1.-dot(p,p));
    ALBEDO = tint;
    ALPHA = intensity*glow*glow;
}
