// SPDX-License-Identifier: GPL-3.0-or-later
shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never;

uniform vec3 drift;
uniform vec2 wind;
uniform vec4 water : source_color;
uniform vec3 eye;
uniform vec4 roofs[8]; // field-local min and max xz
uniform int covered;
uniform float eaves;
varying float opacity;
varying flat float splash;

void vertex() {
	// The 20 x 12 x 20 m volume follows the active lens, but subtracting
	// its translation before wrapping keeps drops fixed to the island.
	vec3 span = vec3(20.,12.,20.);
	vec3 p = mod(INSTANCE_CUSTOM.xyz*span + drift - eye, span) - .5*span;
	float dist = length(p);
	vec3 at = p + eye;
	float fade = smoothstep(1.65, 3.25, dist) * (1.-smoothstep(6.6,9.9,dist));
	fade *= 1.-smoothstep(4.5,5.98,abs(p.y));
	// Protect the loading bay, awning and the inhabited end of the street.
	if (at.y < 5.8 && abs(at.x)<4.8 && abs(at.z)<5.9) fade = 0.;
	if (at.y < eaves && at.x > 9.) {
		for (int i = 0; i < covered; i++) {
			vec4 rect = roofs[i];
			if (all(greaterThan(at.xz,rect.xy)) && all(lessThan(at.xz,rect.zw))) fade = 0.;
		}
	}
	// Reuse an otherwise buried drop for a ripple at its actual crossing
	// of the flat landing deck. No assumed datum out on the hills.
	float u = -at.y / 1.65;
	vec2 impact = at.xz - wind * (.495*u);
	bool deck = length(impact)<8.63 || (impact.x>7.6 && impact.x<18.4 && abs(impact.y)<4.4);
	splash = .0;
	if (deck && u >= 0. && u < 1.) {
		splash = 1.;
		VERTEX = vec3(impact.x, .017, impact.y) - eye + vec3(VERTEX.x,0.,VERTEX.y) * (.06 + .19*u);
		opacity = fade * (1. - u) * .92;
	} else {
		vec3 fall = vec3(wind.x*3., -10., wind.y*3.);
		vec3 across = cross(fall, p);
		across *= inversesqrt(max(dot(across,across),.00001));
		vec3 streak = across * VERTEX.x * clamp(dist*.0038, .009, .032);
		streak += fall * VERTEX.y * (.014 + .015*INSTANCE_CUSTOM.w);
		VERTEX = p + streak * step(.001, fade);
		opacity = fade * (.64 + .36*INSTANCE_CUSTOM.w);
	}
}

void fragment() {
	float tip = 1. - abs(2.*UV.y-1.);
	if (splash > .5) {
		float r = length(2.*UV - 1.);
		tip = smoothstep(.35,.67,r) * (1. - smoothstep(.67,1.,r));
	}
	ALBEDO = water.rgb;
	ALPHA = water.a * opacity * tip;
}
