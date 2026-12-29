// SPDX-License-Identifier: GPL-3.0-or-later
// Soft contact beneath beams, rooftops and garden crowns on terrain only.
shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, fog_disabled;
uniform sampler2D contacts : repeat_disable, filter_linear;
uniform vec3 sun;
varying vec2 sample_point;
varying float dry;
void vertex() {
    sample_point = (VERTEX.xz - vec2(4.,-14.)) / vec2(40.,24.);
    dry = smoothstep(-.88,-.53,VERTEX.y);
}
void fragment() {
    vec4 at = texture(contacts,sample_point);
    vec4 eave = texture(contacts,sample_point + sun.xy);
    float wide = texture(contacts,sample_point + sun.xy * .52).b;
    float shade = max(max(eave.b,wide),eave.a);
    ALBEDO = vec3(.039,.026,.068);
    ALPHA = max(at.r * .64,shade * .465 * sun.z) * dry;
}
