// SPDX-License-Identifier: GPL-3.0-or-later
// Three streamers per nozzle. Anchor the roots to the two rotating coils,
// turn their width to the lens and feather the light into the star field.
shader_type spatial;
render_mode unshaded, cull_disabled, blend_add, depth_draw_never, fog_disabled;

uniform float clock;
uniform float drive;
varying float strand;

void vertex() {
	float side = sign(VERTEX.x);
	strand = VERTEX.y;
	float u = UV.x;
	float angle = u * 13. - clock * 4.1 + strand * PI;
	float bloom = smoothstep(.0, .25, u);
	float radius = mix(.0, .34 + .62 * bloom, step(.5, strand));
	vec3 pos = vec3(side * (2.565 + radius * cos(angle) + u * u * .91),
					-.191 + radius * sin(angle) + .27 * u * sin(u * 8. - clock * 3.3),
					6.22 + u * mix(1.55, 15., drive));
	vec3 eye = -MODELVIEW_MATRIX[3].xyz * mat3(MODELVIEW_MATRIX);
	vec3 line = vec3(.065 * side, .0, 1.);
	vec3 lateral = normalize(cross(line, eye - pos));
	float width = mix(.882, .243, step(.5, strand));
	VERTEX = pos + lateral * UV.y * width * (1. - .43 * u);
}

void fragment() {
	float u = UV.x;
	float d = UV.y;
	float aa = max(.032, fwidth(d));
	float ridge = exp2(-d * d / (.012 + .251 * aa * aa));
	float haze = exp2(-d * d * 5.3);
	float heat = pow(1. - u, 1.74);
	float pulse = .76 + .24 * sin(u * 42. - clock * 14. + strand * 2.);
	vec3 glow = vec3(.016, .455, .557) * haze + vec3(.47, 1.313, .942) * ridge;
	if (strand > .5) {
		glow *= .466 * pulse;
		if (strand > 1.5) glow *= vec3(1.36, .447, .58);
	}
	ALBEDO = glow;
	ALPHA = heat * (.32 + drive * .68) * mix(.85, 1., pulse);
}
