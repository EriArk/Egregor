// SPDX-License-Identifier: GPL-3.0-or-later
shader_type spatial;
render_mode unshaded, blend_mix, depth_draw_never;
void fragment() {
	// A cool enamel reflection near the edge. Keep the pupil visible
	// under either the open-air sky or the warm lights of the ship.
	float edge = 1.-clamp(dot(NORMAL,VIEW),0.,1.);
	float diagonal = NORMAL.y + .55*NORMAL.x;
	float streak = 1.-smoothstep(.015,.043,abs(diagonal-.09));
	ALBEDO = mix(vec3(.32,.38,.44), vec3(.86,.96,1.),streak);
	ALPHA = .024+.098*edge+.042*streak;
}
