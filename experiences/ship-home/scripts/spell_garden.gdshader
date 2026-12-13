// SPDX-License-Identifier: GPL-3.0-or-later
shader_type spatial;
render_mode unshaded, cull_disabled;

// Root vertices have zero amplitude. Motion is cosmetic and consumes no RNG.
void vertex() {
 float phase = TIME * 2.9 + UV.y;
 VERTEX.xz += vec2(sin(phase),cos(phase*.91)) * UV.x * .085;
 VERTEX.y += UV.x * (.09 + .08 * sin(phase*1.67));
 COLOR.rgb *= .91 + .14 * sin(phase) * UV.x;
}

void fragment() {
 ALBEDO = pow(COLOR.rgb, vec3(2.2)) * .87;
}
