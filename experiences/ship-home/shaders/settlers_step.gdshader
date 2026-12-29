// SPDX-License-Identifier: GPL-3.0-or-later
shader_type spatial;
render_mode unshaded, depth_draw_never, cull_disabled, shadows_disabled;

uniform vec2 left;
uniform vec2 right;

void fragment() {
	vec2 p = (UV-.5) * vec2(.858,.666);
	float body = 1. - smoothstep(.10, .48, length(p * vec2(1.11,1.45)));
	vec2 size = vec2(.109, .183);
	float sole = 1. - smoothstep(.22, 1., min(length((p-left)/size), length((p-right)/size)));
	ALBEDO = vec3(.018,.021,.048);
	ALPHA = .37 * body + .42 * sole;
}
