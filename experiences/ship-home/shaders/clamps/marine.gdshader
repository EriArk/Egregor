// SPDX-License-Identifier: GPL-3.0-or-later
// Enamel, copper, black elastomer and sealed lenses under the yard lights.
// The pilot's clock and the actual inbound run drive all signals.
shader_type spatial;
render_mode unshaded, cull_disabled;

uniform sampler2D grain : repeat_enable, filter_linear_mipmap;
uniform vec3 enamel : source_color;
uniform vec3 inlay : source_color;
uniform vec3 beacon : source_color;
uniform vec3 lamps = vec3(0.);
uniform vec3 pressure = vec3(0.);
uniform vec4 passage = vec4(0.); // inward fraction, transfer pulse, hold, live
uniform float power = 0.;
uniform float seated = 0.;
varying vec3 panel;
varying vec3 lucent;
varying vec3 local;
varying float polished;
varying float wear;

void vertex() {
	int finish = int(round(UV2.x));
	int tag = int(round(COLOR.a * 255.));
	vec3 base = pow(COLOR.rgb, vec3(2.2));
	local = VERTEX;
	if (finish == 8) base *= enamel;
	if (finish == 5) base *= inlay;
	vec3 axis = normalize(MODEL_NORMAL_MATRIX * NORMAL);
	float daylight = max(0., dot(axis, normalize(vec3(.39, .82, -.51))));
	float rim = max(0., dot(axis, normalize(vec3(-.78, .41, .54))));
	vec3 fill = mix(vec3(.12, .117, .175), vec3(.25, .31, .43), .5 + .5 * axis.y);
	panel = base * (fill + daylight * vec3(.92, .805, .66) + rim * vec3(.51, .32, .22));
	polished = finish == 1 ? 1. : (finish == 6 ? 1.28 : (finish == 3 ? .06 : .26));
	wear = finish == 8 || finish == 2 ? 1. : .3;
	lucent = vec3(0.);
	if (finish == 4) {
		// The running chevrons are physically numbered by their Z positions.
		// Follow the ship towards the bow and stop the scan on hold.
		if (tag == 10) {
			float cursor = mix(7.2, -7.55, smoothstep(.12, 1., passage.x));
			float glow = 1. - smoothstep(.12, 2.07, abs(local.z - cursor));
			float trail = smoothstep(-.3, .6, local.z - cursor);
			lucent = mix(base, vec3(1., .38, .09), passage.z) *
				(.31 + .71 * trail + 2.4 * glow * passage.w + passage.y);
		} else if (tag >= 11 && tag <= 13) {
			float lit = tag == 11 ? lamps.x : (tag == 12 ? lamps.y : lamps.z);
			lucent = base * (.105 + lit * 1.39 + passage.y);
		} else if (tag == 14) {
			lucent = mix(beacon, vec3(.57, 1., .77), .56 * seated) *
				(.23 + 1.38 * power + .69 * seated);
		} else if (tag == 15) {
			lucent = mix(vec3(.24, .075, .021), vec3(.55, 1.32, .84), seated);
		} else if (tag >= 16 && tag <= 18) {
			// Only the mechanical take-up can light the pressure rings.
			// A free shoe remains distinct from a loaded one at full power.
			float force = tag == 16 ? pressure.x : (tag == 17 ? pressure.y : pressure.z);
			lucent = mix(vec3(.094, .032, .011), vec3(.48, 1.25, .89), force);
		} else {
			lucent = base * (1.13 + .67 * passage.y);
		}
		panel *= .052;
		polished = .18;
	} else if (finish == 6) {
		lucent = base * (.145 + .30 * max(0., axis.y));
	}
}

void fragment() {
	vec2 sheet = vec2(local.x + .56 * local.z, local.y - .27 * local.z);
	vec3 patina = texture(grain, UV * .37 + sheet * .39).gba - .5;
	vec3 steel = panel * (.935 + .37 * patina.y + .19 * patina.z);
	float scrape = smoothstep(.12, .36, patina.x + .21 * patina.z);
	steel = mix(steel, vec3(.38, .221, .096), .24 * scrape * wear);
	float grazing = pow(1. - clamp(abs(dot(VIEW, NORMAL)), 0., 1.), 3.);
	vec3 reflection = reflect(-VIEW, NORMAL);
	float band = pow(max(0., 1. - abs(reflection.y - .17)), 12.);
	float sun = pow(max(0., dot(reflection, normalize(vec3(.47, .68, .54)))), 24.);
	steel += polished * (vec3(.24, .16, .085) * band + vec3(.53, .45, .30) * sun);
	steel += (.25 + .75 * polished) * grazing * vec3(.072, .165, .26);
	ALBEDO = steel + lucent;
	if (OUTPUT_IS_SRGB) ALBEDO = sqrt(max(vec3(0.), ALBEDO));
}
