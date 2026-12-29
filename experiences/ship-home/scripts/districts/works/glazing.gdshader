// SPDX-License-Identifier: GPL-3.0-or-later
// Thin glass over an open iron framework. Reflect the local sky colour
// and a narrow strip of sunlight without an extra environment capture.
shader_type spatial;
render_mode unshaded, cull_back, blend_mix, depth_draw_never;
uniform float daylight = 1.0;
uniform vec3 haze : source_color;
uniform sampler2D wood : repeat_enable, filter_linear_mipmap;

void fragment() {
    vec3 ray = mat3(INV_VIEW_MATRIX) * reflect(-VIEW, NORMAL);
    float rim = pow(1.0 - clamp(dot(VIEW, NORMAL), 0., 1.), 3.);
    float wave = texture(wood, UV * 2.).b - .5;
    float sky = smoothstep(-.16, .5, ray.y + wave * .08);
    float glint = smoothstep(.92, .998, cos(14. * ray.x + 7. * ray.y + .38 * wave));
    vec3 reflection = mix(vec3(.1, .36, .43), mix(haze, vec3(.67, .96, 1.), .56), sky);
    ALBEDO = mix(vec3(.33, .46, .64), reflection, daylight) + glint * (.14 + .19 * daylight);
    float film = .13 + .17 * daylight + .34 * rim + .1 * glint;
    ALPHA = film * (1. - smoothstep(51., 69., length(VERTEX)));
}
