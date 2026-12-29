// SPDX-License-Identifier: GPL-3.0-or-later
// Thin, open-backed rain jars. Their contents, floats, and the tide line
// are on the opaque draw. This coating never samples the screen.
shader_type spatial;
render_mode cull_back, blend_mix, depth_draw_never;

void fragment() {
	float edge = 1. - clamp(dot(VIEW,NORMAL),.0,1.);
	float streak = pow(max(.0,1. - 5.*abs(NORMAL.x-.47)),5.);
	ALBEDO = vec3(.46,.82,.84);
	EMISSION = vec3(.38,.73,.77)*(.23+edge+streak);
	ROUGHNESS = .21;
	SPECULAR = .42;
	ALPHA = .074+.46*edge*edge+.189*streak;
}
