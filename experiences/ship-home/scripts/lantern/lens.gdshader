// SPDX-License-Identifier: GPL-3.0-or-later
shader_type spatial;
render_mode blend_add, unshaded, cull_disabled, depth_draw_never, fog_disabled;

// A feathered ring around each real lamp. Its centre sits at the front
// of the diffuser so walls, the pilot's ship and passing ferries occlude it.
varying float gain;
void vertex() {
    vec3 centre=(MODELVIEW_MATRIX*vec4(VERTEX,1.)).xyz;
    float depth=-centre.z;
    float radius=UV2.x;
    gain=smoothstep(radius*1.38,radius*3.65,depth);
    centre.xy+=radius*(UV*2.-1.);
    centre.z+=UV2.y;
    POSITION=PROJECTION_MATRIX*vec4(centre,1.);
}

void fragment() {
    vec2 q=UV*2.-1.;
    float square=dot(q,q);
    float falloff=max(0.,1.-square);
    ALBEDO=COLOR.rgb;
    ALPHA=gain*COLOR.a*falloff*falloff/(1.+11.*square);
}
