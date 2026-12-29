// SPDX-License-Identifier: GPL-3.0-or-later
// Baked contact colour and a finish number in vertex alpha, as in Frontier.
// One opaque material for frame, desk and both moving parts.
shader_type spatial;
render_mode cull_disabled, diffuse_burley, specular_schlick_ggx;

uniform vec3 enamel : source_color = vec3(.12, .42, .43);
uniform vec3 velvet : source_color = vec3(.9, .42, .24);
varying vec3 point;
varying flat int finish;

void vertex() {
	point = VERTEX;
	finish = int(round(COLOR.a * 255.));
}

void fragment() {
	if (!FRONT_FACING) NORMAL = -NORMAL;
	vec3 paint = COLOR.rgb;
	float metal = 0.;
	float rough = .71;
	float cloth = .0;
	float grain = 1. - smoothstep(.001, .0045, length(fwidth(point)));
	if (finish == 1) {
		metal = .49;
		rough = .32;
	} else if (finish == 9) {
		paint *= OUTPUT_IS_SRGB ? enamel : sqrt(enamel);
		rough = .33;
	} else if (finish == 2 || finish == 8) {
		rough = .37;
	} else if (finish == 10) {
		paint *= OUTPUT_IS_SRGB ? velvet : sqrt(velvet);
		cloth = .32;
		paint *= 1. + grain * .086 * cos(point.x * 1170.) * cos((point.y + point.z) * 888.);
	} else if (finish == 13) {
		vec2 weave = abs(fract(point.xz * 52.) - .5);
		vec2 edge = clamp(fwidth(point.xz) * 26., vec2(.01), vec2(.24));
		vec2 stripes = smoothstep(.25 - edge, .25 + edge, weave);
		paint *= mix(vec3(1.), vec3(.92, .15, .1), dot(stripes, vec2(.48)));
	} else if (finish == 0) {
		paint *= 1. + .078 * grain * sin(point.z * 520. + point.y * 107. + sin(point.x * 44.));
	}
	ALBEDO = OUTPUT_IS_SRGB ? paint : paint * paint;
	METALLIC = metal;
	ROUGHNESS = rough;
	SPECULAR = .31 + metal * .51;
	RIM = .1 + cloth;
	RIM_TINT = .58;
	EMISSION = ALBEDO * (finish == 4 ? .93 : .045);
}
