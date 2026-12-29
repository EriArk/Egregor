// SPDX-License-Identifier: GPL-3.0-or-later
shader_type spatial;
render_mode cull_disabled, specular_disabled;
uniform sampler2D shade_map : hint_default_white, filter_linear_mipmap, repeat_disable;
uniform vec3 light_filter = vec3(1.);
#include "res://shaders/leaf_wind.gdshaderinc"
varying vec3 leaf;
void vertex() {
	vec2 wind = local_wind(MODEL_MATRIX);
	float tip = UV.y;
	float wake = sin(1.86 * TIME + INSTANCE_CUSTOM.z * 6.283 + VERTEX.x);
	float distance_to_eye = length(MODELVIEW_MATRIX[3].xyz);
	// The longer blades on exposed ground carry a negative flag in UV.x.
	float bank = step(.5, -UV.x);
	float fade = 1. - smoothstep(13. + INSTANCE_CUSTOM.w * 7. + bank * 23., 39. + bank * 34., distance_to_eye);
	VERTEX.xz += wind * (.024 + .049 * wake) * tip * tip * fade;
	VERTEX.y = mix(-.055, VERTEX.y, fade);
	float sun = textureLod(shade_map, INSTANCE_CUSTOM.xy, 0.).r;
	vec3 dye = OUTPUT_IS_SRGB ? COLOR.rgb : pow(COLOR.rgb, vec3(1.86));
	leaf = dye * mix(vec3(.24,.34,.32), vec3(1.36,1.26,.91), tip);
	leaf *= mix(vec3(.32,.48,.62), vec3(1.), sun);
}
void fragment() {
	ALBEDO = leaf;
	EMISSION = leaf * light_filter * vec3(.075,.095,.105);
}
void light() {
	float d = abs(dot(LIGHT,NORMAL));
	DIFFUSE_LIGHT += ALBEDO * LIGHT_COLOR * ATTENUATION * (.119 + .141 * d);
}
