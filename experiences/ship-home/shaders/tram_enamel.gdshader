// SPDX-License-Identifier: GPL-3.0-or-later
// Vertex finish byte and baked shelter from the Pier 03 / Frontier forge.
// A fixed cool sky, amber cabin bounce and a long strip of reflected light
// keep the outline readable even with the Source behind the vehicle.
shader_type spatial;
render_mode unshaded, cull_back, fog_disabled;

uniform sampler2D grain : repeat_enable, filter_linear_mipmap;
uniform float clock;
uniform float drive;
varying vec3 point;
varying vec3 ink;
varying vec3 normal_local;
varying flat int finish;

void vertex() {
	point = VERTEX;
	normal_local = NORMAL;
	ink = COLOR.rgb * COLOR.rgb;
	finish = int(round(COLOR.a * 255.));
}

void fragment() {
	vec3 n = normalize(normal_local);
	vec3 v = VIEW * mat3(VIEW_MATRIX) * mat3(MODEL_MATRIX);
	vec3 ray = reflect(-v, n);
	float rim = pow(1. - clamp(dot(VIEW, NORMAL), 0., 1.), 3.);
	float key = max(0., dot(n, vec3(.543, .744, -.384)));
	float back = max(0., dot(n, vec3(-.536, .361, .762)));
	vec3 light = vec3(.158, .196, .306) + key * vec3(1.04, .928, .701);
	light += back * vec3(.347, .563, .758);
	float saloon = (1. - smoothstep(1.07, 1.47, abs(point.x))) * smoothstep(-.9, -.11, point.y);
	light += saloon * vec3(.267, .117, .025);
	vec2 plate = vec2(point.x + .8 * point.y, point.z - .52 * point.y);
	vec4 flecks = texture(grain, plate * .83);
	vec2 wear = flecks.ba - .5;
	vec3 dye = ink * (1. + .18 * wear.x + .16 * wear.y);
	float polish = .16;
	if (finish == 0) {
		dye *= .64 + texture(grain, UV * vec2(.72, .56)).r * .77;
		polish = .06;
	} else if (finish == 1) {
		polish = .76;
		dye *= vec3(.92, .704, .54);
		dye *= 1. + .29 * wear.x;
	} else if (finish == 3) {
		polish = .025;
		dye *= 1. + .25 * wear.y;
	}
	// Polished rails catch a narrow glint between broader horizon bands.
	float line = ray.y + ray.x * .141 + ray.z * .161 + .021 * wear.x;
	float gold = smoothstep(.19, .31, line) * (1. - smoothstep(.31, .67, line));
	float band = pow(max(0., 1. - abs(line - .364)), 37.);
	float silver = pow(max(0., 1. - abs(line + .218)), 23.);
	float sun = pow(max(0., dot(ray, vec3(.432, .766, -.475))), 43.);
	vec3 gloss = vec3(.176, .223, .312) * (rim + silver);
	gloss += mix(dye, vec3(1.), .24) * (.42 * gold + .71 * band + 1.26 * sun);
	vec3 lit = dye * light + gloss * polish + vec3(.042, .084, .158) * rim;
	// Soft shoulder on sun-facing enamel. Leave room for the lamps.
	lit /= 1. + .744 * max(vec3(0.), lit - .46);
	if (finish == 4 || finish == 14 || finish == 17) {
		float power = 1.16 + .301 * drive;
		if (finish == 14) power *= .73 + .37 * sin(clock * 7.1 + point.x * 4.);
		if (finish == 17) power *= .93 + .68 * sin(clock * 4.2);
		lit = ink * power + vec3(.05, .07, .083);
	}
	ALBEDO = OUTPUT_IS_SRGB ? sqrt(max(lit, vec3(.0))) : lit;
}
