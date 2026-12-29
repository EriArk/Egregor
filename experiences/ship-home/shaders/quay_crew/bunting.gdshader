// SPDX-License-Identifier: GPL-3.0-or-later
// One opaque finish for the travelling signal and the dry baggage cradle.
// Motion is supplied by the host, including cloth and the lamp in the finial.
shader_type spatial;
render_mode cull_disabled, diffuse_burley, specular_schlick_ggx;

uniform sampler2D embroidery : source_color, filter_linear_mipmap, repeat_disable;
uniform vec3 motion = vec3(.0, .0, .0); // gust angle, swing strength, signal
varying flat int finish;
varying vec3 rest;

void vertex() {
	finish = int(round(COLOR.a * 255.));
	rest = VERTEX;
	if (finish == 19) {
		// The luff is fixed between the two ferrules. Send a wave
		// down the fly and tilt its normal with the same derivative.
		float d = 1. - UV.x;
		float a = motion.x - 7.8*d + UV.y*.73;
		float h = .014 + motion.y*.012;
		float fold = sin(a);
		float slope = cos(a);
		VERTEX.z += h*d*fold;
		VERTEX.y += d*.008*sin(motion.x - 2.3*d + .65*cos(motion.x));
		NORMAL = normalize(vec3(h*(fold - 7.8*d*slope)/.228, h*d*.73*slope/.146, 1.));
	}
}

void fragment() {
	if (!FRONT_FACING) NORMAL = -NORMAL;
	vec3 dye = OUTPUT_IS_SRGB ? COLOR.rgb : COLOR.rgb * COLOR.rgb;
	float gloss = .0;
	float rough = .65;
	float grain = 1. - smoothstep(.001, .0045, length(fwidth(rest)));
	float light = .065;
	if (finish == 19) {
		dye *= texture(embroidery, UV).rgb;
		dye *= 1. + grain*.08*sin(880.*rest.x)*cos(1110.*rest.y);
		light = .15 + .12*motion.z;
	} else if (finish == 1) {
		gloss = .5;
		rough = .34;
	} else if (finish == 2) {
		rough = .36;
	} else if (finish == 4) {
		light = .59 + 1.42*motion.z;
	} else if (finish == 0 || finish == 6) {
		dye *= 1. + grain*.112*sin(450.*rest.y + 286.*rest.z + 2.*sin(47.*rest.x));
	}
	ALBEDO = dye;
	EMISSION = dye*light;
	ROUGHNESS = rough;
	METALLIC = gloss;
	RIM = finish == 19 ? .27 : .095;
	RIM_TINT = .69;
}
