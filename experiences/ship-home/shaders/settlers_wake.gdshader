// SPDX-License-Identifier: GPL-3.0-or-later
// A short annulus of airborne grit. The CPU supplies a launch point,
// lifetime and radial travel per fleck. Height follows a ballistic arc.
shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, shadows_disabled;

uniform float clock;
uniform vec3 soil : source_color;
varying float opacity;
varying float fleck;

void vertex() {
	float t = clamp((clock - INSTANCE_CUSTOM.x) / INSTANCE_CUSTOM.y, .0, 1.);
	float flight = t * INSTANCE_CUSTOM.y;
	float height = 1.84 * flight * (INSTANCE_CUSTOM.y - flight);
	float phase = INSTANCE_CUSTOM.w;
	fleck = step(.48, phase);
	float size = mix(.092 + .35 * t, .012 + .018 * phase, fleck);
	float ease = t * (1.73 - .73*t);
	vec3 path = vec3(INSTANCE_CUSTOM.z * ease, height * mix(.57, 1., fleck),
		ease * (.64 + .96 * phase));
	// Camera-facing quads, no particle process, no simulation after braking.
	VERTEX = path + transpose(mat3(MODELVIEW_MATRIX)) * vec3(VERTEX.xy * size, .0);
	opacity = smoothstep(.0, .18, t) * (1. - smoothstep(.34, 1., t));
}

void fragment() {
	vec2 p = UV * 2. - 1.;
	float falloff = 1. - smoothstep(mix(.0, .25, fleck), 1., dot(p,p));
	ALBEDO = soil * mix(.76, 1.14, fleck);
	ALPHA = opacity * falloff * mix(.23, .64, fleck);
}
