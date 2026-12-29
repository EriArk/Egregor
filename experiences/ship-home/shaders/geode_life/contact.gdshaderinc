// SPDX-License-Identifier: GPL-3.0-or-later
// Seconds of local movement, stone, spring and linked response.
// Negative ages are dormant. Eight seconds is the stable return state.
uniform vec4 clock = vec4(0.,-1.,-1.,-1.);
uniform mat4 local_from_world = mat4(1.);
uniform vec3 quartz;
uniform vec3 basin;
uniform vec3 source;
uniform vec3 crest;
uniform vec3 pool;

vec3 light_space(vec3 ink) {
	return OUTPUT_IS_SRGB ? ink : ink*ink;
}

float open_at(float age) {
	return smoothstep(.0,1.12,age);
}

// A front from each contact brightens nearby creatures and gardens.
// The second continues up both banks and reaches the roof.
vec3 arrival(vec3 p) {
	float stone = length(p-quartz);
	float spring = length(p-basin);
	float at = clock.w - length(p-source)*.102;
	float linked = open_at(at);
	float local = open_at(clock.y-.083*stone) * (1.-smoothstep(2.,9.,stone))
		+ open_at(clock.z-.083*spring) * (1.-smoothstep(2.,9.,spring));
	float surge = (1. - smoothstep(.0,.79,abs(at-.81))) * step(.0,clock.w);
	return vec3(local,linked,surge);
}
