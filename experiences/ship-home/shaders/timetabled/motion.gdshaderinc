// SPDX-License-Identifier: GPL-3.0-or-later
// Phase (radians), tractive effort, clear of the pilot, fine LOD weight.
// All phases come from the simulation clock, including the position lights.
uniform vec4 run;
uniform vec3 tender;

vec2 roll_pair(vec2 p, float a) {
	float c = cos(a);
	float s = sin(a);
	return vec2(p.x*c - p.y*s, p.x*s + p.y*c);
}

float swing() {
	return -.135 * sign(tender.x) + .083 * sin(2. * run.x + 1.);
}
