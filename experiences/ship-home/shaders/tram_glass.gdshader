// SPDX-License-Identifier: GPL-3.0-or-later
shader_type spatial;
render_mode unshaded, cull_back, blend_mix, depth_draw_never, fog_disabled;

uniform sampler2D grain : repeat_enable, filter_linear_mipmap;
varying vec3 point;

void vertex() {
	point = VERTEX;
}

void fragment() {
	vec2 film = texture(grain, (point.xz + point.y * .64) * .85).ba - .5;
	vec3 ray = reflect(-VIEW, NORMAL) * mat3(VIEW_MATRIX) * mat3(MODEL_MATRIX);
	float edge = pow(1. - clamp(dot(VIEW, NORMAL), 0., 1.), 3.);
	float height = ray.y + ray.z * .184 - ray.x * .137 + film.y * .011;
	float shelf = smoothstep(.24, .61, height);
	float halo = pow(max(0., 1. - abs(height - .536)), 7.);
	float glint = pow(max(0., 1. - abs(height - .514)), 43.);
	glint += .48 * pow(max(0., 1. - abs(height - .431)), 112.);
	// Long diagonal reflections across the rolled panes, broken up
	// by the painted brass joints. Preserve contrast on faces at eye level.
	float band = ray.y - .226 * ray.z + .094 * ray.x;
	glint += .52 * pow(max(0., 1. - abs(band - .135)), 47.);
	glint += .28 * pow(max(0., 1. - abs(band - .207)), 73.);
	float seal = smoothstep(.77, 1., UV.y) + 1. - smoothstep(.0, .087, UV.y);
	vec3 glass = mix(vec3(.006, .029, .047), vec3(.036, .183, .296), shelf);
	glass += vec3(.484, .777, 1.) * (.33 * edge + .13 * halo + .87 * glint);
	ALBEDO = OUTPUT_IS_SRGB ? sqrt(glass) : glass;
	ALPHA = clamp(.162 + .26 * seal + .047 * film.x + .548 * edge + .179 * halo + .31 * glint, .09, .79);
}
