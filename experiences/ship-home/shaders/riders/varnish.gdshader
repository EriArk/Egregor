// SPDX-License-Identifier: GPL-3.0-or-later
// A single opaque finish for each passenger's kit, under the same light
// as the Chubrik. Vertex RGB includes the Frontier contact bake.
shader_type spatial;
render_mode cull_disabled, diffuse_burley, specular_schlick_ggx;

varying vec3 point;
varying flat int finish;

void vertex() {
	point = VERTEX;
	finish = int(round(COLOR.a * 255.0));
}

void fragment() {
	if (!FRONT_FACING) NORMAL = -NORMAL;
	vec3 paint = COLOR.rgb;
	float rough = .73;
	float metal = .0;
	float rim = .13;
	float grain = 1. - smoothstep(.0012, .0045, length(fwidth(point)));
	if (finish == 1) {
		metal = .52;
		rough = .32;
	} else if (finish == 2 || finish == 8) {
		rough = .39;
	} else if (finish == 13) {
		// Bias-cut gingham follows the fall of the napkin at the rim.
		vec2 bias = vec2(point.x, point.z - point.y);
		vec2 checks = abs(fract(mat2(vec2(51., 14.), vec2(-14., 51.)) * bias) - .5);
		vec2 edge = clamp(fwidth(bias) * 27., vec2(.014), vec2(.249));
		vec2 stripe = smoothstep(.25 - edge, .25 + edge, checks);
		paint *= mix(vec3(1.), vec3(.86, .13, .13), dot(stripe, vec2(.48)));
		rim = .3;
	} else if (finish == 0 || finish == 3 || finish == 7) {
		float thread = sin(point.y * 1100. + point.z * 270.);
		float nap = sin(point.x * 910. - point.y * 183.);
		paint *= 1. + grain * .081 * thread * nap;
	}
	ALBEDO = OUTPUT_IS_SRGB ? paint : paint * paint;
	METALLIC = metal;
	ROUGHNESS = rough;
	SPECULAR = .32 + metal * .42;
	RIM = rim;
	RIM_TINT = .7;
	// A cold meridian inlay, two warm beads. No lights or transparent shells.
	EMISSION = ALBEDO * (finish == 4 ? .61 : .053);
}
