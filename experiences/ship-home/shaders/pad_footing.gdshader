// SPDX-License-Identifier: GPL-3.0-or-later
// A small contact falloff on the graded terrain under each keyed socket.
// Keep the seal on the ground plane. No camera-facing geometry or depth writes.
shader_type spatial;
render_mode unshaded, blend_mix, depth_draw_never, shadows_disabled;

void fragment() {
    float r = length(UV-.5);
    float seal = 1.-smoothstep(.18,.256,r);
    float shelter = 1.-smoothstep(.165,.496,r);
    ALBEDO = OUTPUT_IS_SRGB ? vec3(.044,.038,.046) : vec3(.003,.002,.004);
    ALPHA = (.46*seal+.416*shelter)*(1.-smoothstep(16.,25.,-VERTEX.z));
}
