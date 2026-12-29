// SPDX-License-Identifier: GPL-3.0-or-later
shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never;

// One draw for all four jets. Local X traverses one sampled track, Y is
// vertical, and Z follows the cross slope. All distances are in metres.
uniform sampler2D eddies : repeat_enable, filter_linear_mipmap;
uniform vec3 root_tint : source_color;
uniform vec3 tip_tint : source_color;
uniform vec4 fines : source_color;
uniform float airtime;
uniform vec4 weather; // field-local wind, day, rain
uniform vec4 playhead; // seconds, last release (-first on ascent), settling, intensity
uniform vec4 pressure;
varying vec4 pigment;
varying vec2 drift;

float ground(float run, vec3 knots) {
	vec3 blend = max(vec3(0.), 1. - abs(vec3(1., 2., 3.) - 4. * run));
	return dot(knots, blend);
}

mat2 turn(float a) {
	float c = cos(a), s = sin(a);
	return mat2(vec2(c, s), vec2(-s, c));
}

void vertex() {
	vec4 track = INSTANCE_CUSTOM;
	int foot = int(track.a);
	bool soil = UV.y < 1.5;
	float kind = soil ? 0. : UV.y - 1.;
	float seed = fract(track.a + .297 * kind);
	float mass = fract(seed * 11.67 + .36);
	// A gust tears several pieces off a clump at slightly different times.
	// Lighter ones ride the flow. Shorter heavy flights skip on impact.
	float period = mix(.75, 1.1, mass) * (kind < 1.5 ? airtime : .63);
	float reverse = step(playhead.y, 0.);
	float cycle = playhead.x / period + seed + .41 * reverse;
	float age = fract(cycle);
	float noise = fract(seed * 29.43 + floor(cycle) * .718);
	float born = playhead.x - age * period;
	float emitted = reverse > .5 ? smoothstep(-playhead.y, .11 - playhead.y, born)
			: 1. - smoothstep(playhead.y - .095, playhead.y, born);
	float push = max(pressure[foot], playhead.z * smoothstep(.03, .23, age));
	float fade = smoothstep(.0, .14, age) * (1. - smoothstep(.76, 1., age));
	float opacity = emitted * push * playhead.w * fade;
	vec3 tint = mix(vec3(.33, .44, .68), vec3(1.), weather.z);
	float side = dot(weather.xy, MODEL_MATRIX[2].xz) * .25 - MODEL_MATRIX[2].y * .42;
	float run = age * (1.87 - .87 * age); // decelerating ground slide
	float shift = run * side + (.39 * noise - .195) * sin(PI * age);
	if (opacity < .001) {
		VERTEX = vec3(0.);
		pigment = vec4(0.);
		drift = vec2(0.);
	} else if (soil) {
		// The moving foot of the eddy is wide and low. A thinner curl
		// peels off to one side, catching light above the surface.
		float curl = VERTEX.y;
		float swell = (.25 + .24 * noise) * (.64 + .36 * push);
		float along = run * (1. - swell) + UV.x * swell;
		float width = (.61 + .57 * seed + .43 * age) * (.68 + .47 * UV.x);
		float peel = sin(PI * (UV.x + age * .55)) * (.53 * noise - .265);
		float offset = shift * along + peel + (UV.y - .5) * width * mix(1., .17, curl);
		float lift = .024 + .037 * sin(PI * UV.x);
		lift += curl * UV.y * (.21 + .43 * seed) * (.65 + .35 * push);
		VERTEX = vec3(along, ground(along, track.xyz) + lift, offset);
		drift = vec2(seed + curl * .14, noise) + vec2(.34 * UV.x - .23 * age, .20 * UV.y + .08 * age);
		// Feather a near edge-on curl before it can read as a hard line.
		vec2 eye = CAMERA_POSITION_WORLD.xz - MODEL_MATRIX[3].xz;
		float broadside = abs(dot(normalize(eye + vec2(.0001)), MODEL_MATRIX[2].xz));
		float damp = (1. - .83 * weather.w) * mix(1., smoothstep(.09, .55, broadside), curl);
		vec3 dye = mix(fines.rgb * .87, fines.rgb * 1.13, curl * UV.y);
		pigment = vec4(tint * dye, opacity * fines.a * damp * mix(.84, .95, curl));
	} else {
		// Gravity acts in field Y, not along the normal of an inclined
		// shelf. A second low hop loses most of the first one's energy.
		float duration = period * .74;
		float t = age * period;
		float hop = max(0., t * (duration - t));
		float bounce = max(0., (t - duration) * (.93 * period - t));
		float height = 4.9 * (hop + bounce);
		float free = 1. - smoothstep(.56, .84, age);
		float wind = sin(TAU * (age + seed));
		shift += .11 * wind * free;
		vec3 piece = VERTEX * (.72 + .67 * noise);
		piece.yz = turn(free * 1.56 * sin(seed * TAU + t * 7.2)) * piece.yz;
		piece.xy = turn(free * (mass - .5) * 4. + .42 * wind * free) * piece.xy;
		piece.xz = turn(TAU * seed + run * (noise * 8. - 4.)) * piece.xz;
		piece.x /= length(MODEL_MATRIX[0].xz);
		VERTEX = vec3(run, ground(run, track.xyz) + .038 + height, shift) + piece;
		vec3 fibre = mix(root_tint, tip_tint, UV.x * UV.x);
		fibre = mix(fibre, fines.rgb, .36 * step(1.5, kind));
		pigment = vec4(tint * fibre * (.84 + .29 * wind + .25 * mass),
				opacity * (.91 - .32 * weather.w));
		drift = vec2(0.);
	}
}

void fragment() {
	float alpha = pigment.a;
	if (UV.y < 1.5) {
		vec2 p = UV * 2. - 1.;
		float eddy = texture(eddies, drift).r;
		float grit = texture(eddies, drift * vec2(2.1, 4.7) + eddy * .09).r;
		float density = smoothstep(.27, .67, eddy * .56 + grit * .44);
		float rim = 1. - smoothstep(.70, 1., max(abs(p.x), abs(p.y)));
		p += vec2(.42, .62) * (vec2(eddy, grit) - .5);
		alpha *= density * rim * smoothstep(.04, .91, 1. - dot(p, p));
	}
	ALBEDO = pigment.rgb;
	ALPHA = alpha;
}
