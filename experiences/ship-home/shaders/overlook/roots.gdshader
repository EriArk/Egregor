// SPDX-License-Identifier: GPL-3.0-or-later
shader_type spatial;
render_mode unshaded, blend_mix, depth_draw_never, cull_disabled, shadows_disabled;

uniform vec2 cast_offset;

void fragment() {
	vec2 q = UV - cast_offset * .43;
	float shade = 1. - smoothstep(.06, .93, dot(q,q));
	ALBEDO = vec3(.024,.016,.039);
	ALPHA = min(.81, COLOR.a * (.83 + shade * (.34 + .52*length(cast_offset))));
}
