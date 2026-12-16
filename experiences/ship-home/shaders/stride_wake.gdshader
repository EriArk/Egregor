// SPDX-License-Identifier: GPL-3.0-or-later
shader_type spatial;
render_mode unshaded, blend_mix, cull_disabled, depth_draw_never, shadows_disabled;

void fragment() {
    // U encodes a transverse wind profile or a two-dimensional soft particle.
    vec2 p = UV * 2.0 - 1.0;
    float falloff = max(0.0, 1.0 - dot(p,p));
    ALBEDO = COLOR.rgb * (0.75 + 0.65 * falloff);
    ALPHA = COLOR.a * falloff * falloff;
}
