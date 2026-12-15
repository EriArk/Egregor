// SPDX-License-Identifier: GPL-3.0-or-later
shader_type spatial;
render_mode unshaded, fog_disabled, blend_add, depth_draw_never, depth_test_disabled, cull_disabled, shadows_disabled;
uniform sampler2D scene_depth : hint_depth_texture, filter_nearest, repeat_disable;
uniform sampler2D eddies : repeat_enable, filter_linear;
uniform vec2 center;
uniform vec2 radius;
uniform vec3 radiance;
uniform int samples=8;
void vertex() {
    vec2 clip=(center-.5)*vec2(2.,-2.);
    POSITION=vec4(clip+VERTEX.xy*radius*2.,1.,1.);
}
void fragment() {
    vec2 path=SCREEN_UV-center;
    float r=length(path/radius);
    // Reversed Z. The background clears to zero in all three renderers.
    float depth=textureLod(scene_depth,SCREEN_UV,0.).r;
    float far_surface=1.-smoothstep(.0004,.004,depth);
    float falloff=1.-smoothstep(.07,1.,r);
    if (falloff*far_surface<.001) discard;
    // A stable offset softens the steps of the radial integral. Never seed it
    // from TIME, which would visibly shimmer against foliage on a still shot.
    float offset=fract(52.982*fract(dot(FRAGCOORD.xy,vec2(.06711,.00584))));
    float light=0.;
    float clear=0.;
    for (int i=0;i<samples;i++) {
        float t=(float(i)+offset)/float(samples);
        float z=textureLod(scene_depth,center+path*t,0.).r;
        float weight=1.-.62*t;
        light+=weight*(1.-smoothstep(.000001,.00008,z));
        clear+=weight;
    }
    float visible=light/clear;
    // A faint, broken fan from atmospheric dust even over open water.
    // Obstructions mask the entire fan, including its bright core.
    vec2 direction=path/radius;
    direction*=inversesqrt(dot(direction,direction)+.0017);
    float dust=textureLod(eddies,direction*.25+vec2(.0007*TIME,.11),0.).r;
    float veil=mix(.45,1.55,smoothstep(.28,.74,dust));
    ALBEDO=radiance*mix(1.,veil,smoothstep(.04,.22,r));
    ALPHA=falloff*falloff*far_surface*visible*visible*(.32+.68*visible);
}
