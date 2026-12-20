// SPDX-License-Identifier: GPL-3.0-or-later
shader_type spatial;
render_mode cull_disabled, diffuse_burley;
uniform sampler2D field : filter_linear, repeat_enable;
varying vec3 cloth;
void vertex() {
 cloth = VERTEX;
 // Pinned to the front, central and rear bows. The weighted edges of the
 // valance and rolled curtains have less travel than the broad roof panels.
 float bow = sin(VERTEX.z * 2.212);
 float free_span = bow * bow;
 float gust = sin(1.92 * TIME + 2.82 * VERTEX.z + 1.73 * VERTEX.x);
 VERTEX.y += .012 * gust * free_span * smoothstep(1.64, 1.89, VERTEX.y);
 VERTEX.x += .009 * gust * free_span * (1. - smoothstep(1.59, 1.78, VERTEX.y));
}
void fragment() {
 vec2 thread = vec2(cloth.x + cloth.y * .69, cloth.z + cloth.y * .53);
 float slub = texture(field, thread * .31).x;
 float grain = texture(field, thread * 1.62).y;
 float seam = pow(abs(cos(cloth.z * 2.212)), 44.);
 vec3 dye = COLOR.rgb * (.93 + .12 * slub + .07 * grain - .12 * seam);
 ALBEDO = dye;
 EMISSION = dye * vec3(.082, .062, .037);
 ROUGHNESS = .87;
}
