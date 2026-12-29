// SPDX-License-Identifier: GPL-3.0-or-later
// Stroke widths below are in metres with a pixel floor at long range.
// Work in display colours, then hand the renderer its native values.
const vec3 NAVY = vec3(.027, .079, .135);
const vec3 PEARL = vec3(.976, 1., .98);
const vec3 MINT = vec3(.246, 1., .808);
const vec3 ALERT = vec3(1., .36, .207);
const vec3 HONEY = vec3(1., .794, .274);
const vec3 NEUTRAL = vec3(.764, .847, .928);

vec3 native_color(vec3 paint) {
	return OUTPUT_IS_SRGB ? paint : pow(max(paint, vec3(.0)), vec3(2.2));
}

float ink_width(vec2 p) {
	return max(.001, max(length(dFdx(p)), length(dFdy(p))));
}

float brush(float d, float size, float pixel) {
	return 1. - smoothstep(size - .56*pixel, size + .56*pixel, d);
}

float stroke(vec2 p, vec2 a, vec2 b) {
	vec2 v = b - a;
	return length(p - a - v * clamp(dot(p-a, v) / dot(v, v), 0., 1.));
}

// Each detail has its own dark keyline so bright sand and dark rock
// remain readable without sampling the scene or relying on bloom.
vec4 enamel(vec4 base, float d, float width, vec3 paint, float pixel) {
	float border = brush(d, width + max(.058, pixel*1.12), pixel);
	vec3 dye = mix(NAVY, paint, brush(d, width, pixel));
	return mix(base, vec4(dye, 1.), border);
}
