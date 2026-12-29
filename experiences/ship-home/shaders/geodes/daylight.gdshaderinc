// SPDX-License-Identifier: GPL-3.0-or-later
// All pigments here are specified in sRGB. UV channels are data, independent
// of the renderer's conversion of vertex colours. No screen textures or fog.
uniform sampler2D pigment : repeat_enable, filter_linear_mipmap;
uniform vec3 shadow_ink;
uniform vec3 stone_ink;
uniform vec3 sand_ink;
uniform vec3 moss;
uniform vec3 mineral;
uniform vec3 lake;
uniform vec3 haze;
uniform vec3 sun;
uniform vec4 crown;
uniform vec4 chimney;
uniform vec3 mouth;
uniform vec3 ore;
uniform vec3 fall;
uniform vec3 feet;
uniform vec2 lean;
uniform float day = 1.;
uniform float age = 0.;
uniform float pitch = 1.;
varying vec3 point;
varying vec3 eye;

vec3 print_colour(vec3 c) {
	// Roll off the bright core without desaturating the rest of a pool.
	c = max(c, vec3(.0));
	float peak = max(max(c.r, c.g), c.b);
	float over = max(peak - .78, .0);
	c *= 1. - over*over / ((.24 + over) * max(.01, peak));
	return OUTPUT_IS_SRGB ? c : c*c;
}

vec3 daylight() {
	return mix(vec3(.39, .61, .97), sun, day);
}

// In this sheared space a sunbeam is vertical. Use the very same projection
// for the light patch on stone and the illuminated air above it.
vec2 shaft(vec3 p, vec4 opening) {
	return p.xz - opening.xz + (p.y - opening.y) * lean;
}

float well(vec3 p, vec4 opening, float edge) {
	float d = length(shaft(p, opening)) / (opening.w + .38);
	return (1. - smoothstep(.62, 1.22, d + edge)) + .46 * (1. - smoothstep(.2, 2.46, d));
}

// Approximate the luminous segment along this sight line in the shaft.
// Stops at the first opaque surface. Looking down the shaft has no hard
// billboard seam and the pool and cliffs receive the same skylight.
float scatter(vec3 p, vec4 opening, float dist) {
	vec2 a = shaft(eye, opening);
	vec2 v = shaft(p, opening) - a;
	float vv = dot(v,v) + .001;
	float t = -dot(a,v) / vv;
	vec2 hit = a + clamp(t, .0, 1.) * v;
	float r = opening.w + .33;
	float d = length(hit) / r;
	float blur = 1. - smoothstep(.12, 1.68, d);
	float range = r * inversesqrt(vv);
	float length_in = max(.0, min(1., t + range) - max(.0, t - range));
	float fleck = .0;
	if (blur > 0.) {
		fleck = textureLod(pigment, hit * vec2(.063, .102), 1.).r;
	}
	float volume = .18 + .55 * blur + .61 * fleck;
	return blur * volume * min(1., (length_in + .08 * blur) * dist * .143);
}

vec3 airlight(vec3 base, vec3 p, float dist) {
	float light = scatter(p, crown, dist) + scatter(p, chimney, dist);
	float fog = 1. - exp(-max(.0, dist - 2.4) * .020);
	vec3 air = haze * mix(vec3(.52,.62,.81), vec3(1.), day);
	vec3 c = mix(base, air, fog);
	vec3 glow = daylight() * light * mix(.102,.221,day);
	return c + glow * (1. - .57 * c);
}
