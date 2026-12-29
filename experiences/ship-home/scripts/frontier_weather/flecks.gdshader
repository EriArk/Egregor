// SPDX-License-Identifier: GPL-3.0-or-later
shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never;

uniform vec4 air;
uniform vec4 sun;
uniform vec3 pale : source_color;
uniform vec3 dark : source_color;
uniform float reach;
uniform bool ash;
uniform bool chaff;
varying vec4 fleck;

mat2 turn(float a) {
	float c = cos(a), s = sin(a);
	return mat2(vec2(c,s), vec2(-s,c));
}

void vertex() {
	vec4 seed = INSTANCE_CUSTOM;
	float phase = fract(seed.x + air.z * (.125 + .025*step(.55, seed.y)));
	float a = TAU*seed.z;
	float sway = sin(a + air.w*TAU*.375);
	float wake = sin(phase*PI);
	// The lightest fragments ride the eddy. Heavier ones drop and
	// turn back up briefly in the last part of the gust.
	float run = (phase - .5) * 11.;
	float crosswind = (seed.y - .5)*5.1 + .39*sway;
	vec2 slide = air.xy*run + vec2(-air.y,air.x)*crosswind;
	float lift = .25 + (1.-phase)*(.8 + seed.z*3.) + .39*wake;
	if (ash) lift = .33 + phase*(1.5 + 2.3*seed.z);
	if (chaff) lift = .17 + abs(sway)*(.22 + .87*seed.z);
	lift += (seed.a-.5)*run + .17*sway;
	vec3 drift = vec3(slide.x, lift, slide.y);
	float range = length(CAMERA_POSITION_WORLD - MODEL_MATRIX[3].xyz - drift);
	float fade = smoothstep(1.85, 3.8, range) * (1.-smoothstep(reach*.66,reach,range));
	// Most cells are outside the useful radius. Skip their tumble and
	// collapse the triangles before rasterisation, including invalid slopes.
	if (fade < .001 || seed.a < .01) {
		VERTEX = vec3(0.);
		fleck = vec4(0.);
	} else {
		float size = (.66 + .66*seed.y) * min(1., .13 + range*.16);
		VERTEX.yz = turn(.9*sway + seed.y*1.6) * VERTEX.yz;
		VERTEX.xy = turn(air.w*TAU*.375 + a + sway) * VERTEX.xy;
		VERTEX.xz = turn(air.w*TAU*.25 + seed.y*TAU) * VERTEX.xz;
		VERTEX = drift + size * VERTEX;
		vec3 tint = mix(dark,pale,smoothstep(.16,.87,seed.z));
		vec3 lit = tint * sun.rgb;
		if (ash) lit = mix(lit, pale, step(.84,seed.z)*(1.-phase));
		fleck.rgb = lit * (.68 + .46*UV.x + .16*sway);
		fleck.a = sun.a * fade * smoothstep(.0,.42,wake);
	}
}

void fragment() {
	ALBEDO = fleck.rgb;
	ALPHA = fleck.a;
}
