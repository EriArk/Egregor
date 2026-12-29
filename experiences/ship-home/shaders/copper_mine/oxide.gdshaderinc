// SPDX-License-Identifier: GPL-3.0-or-later
// A common kiln palette in display values, independent of project tonemapping.
uniform sampler2D grain : repeat_enable, filter_linear_mipmap;
uniform vec3 ink;
uniform vec3 shale;
uniform vec3 sand;
uniform vec3 lichen;
uniform vec3 ore;
uniform vec3 air;
uniform vec3 stripe;
uniform vec2 fold;
// seconds, water Y, drawdown fraction, shaft load
uniform vec4 cycle;

vec3 pigment(vec3 c) {
	c = max(vec3(0.),c);
	return OUTPUT_IS_SRGB ? c : c*c;
}
float stroke(float d, float width, float feather) {
	return 1.-smoothstep(width,width+feather,abs(d));
}
