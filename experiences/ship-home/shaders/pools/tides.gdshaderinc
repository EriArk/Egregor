// SPDX-License-Identifier: GPL-3.0-or-later
uniform vec4 cycle; // outdoor seconds, day, tide, phase
uniform vec4 weather; // field wind xz, rain, cloud
uniform vec4 visit; // focus ordinal, listening, approach, nearest ordinal
uniform vec3 light_filter = vec3(1.);
uniform vec3 nacre;
uniform vec3 tip;
uniform float reach;
varying vec3 glance;
varying vec3 mood; // cove seed, listening, nearby feet

float level() {
	return .017+.084*cycle.z;
}

vec3 attention(vec4 properties) {
	float ordinal = floor(properties.g*5.);
	return vec3(properties.r,visit.y*(1.-step(.5,abs(ordinal-visit.x))),
		visit.z*(1.-step(.5,abs(ordinal-visit.w))));
}

vec3 daylight(vec3 pigment, float emission) {
	vec3 sky = mix(vec3(.67,.77,1.),vec3(1.),cycle.y);
	vec3 light = mix(sqrt(max(vec3(.0),light_filter))*sky,vec3(1.),clamp(emission,0.,1.));
	vec3 color = pigment*light;
	return OUTPUT_IS_SRGB ? color : color*color;
}

float view_fade(float d) {
	return 1.-smoothstep(reach*.74,reach,d);
}
