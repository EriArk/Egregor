// SPDX-License-Identifier: GPL-3.0-or-later
// One finish byte per vertex in the same batches used on the quay.
shader_type spatial;
render_mode cull_disabled, diffuse_burley, specular_schlick_ggx;

uniform sampler2D grain : repeat_enable, filter_linear_mipmap;
uniform vec3 lacquer : source_color;
uniform float thrust = 0.0;
uniform float green = 0.0;

varying vec3 pigment;
varying vec3 point;
varying flat int material_id;

void vertex() {
	material_id = int(round(COLOR.a * 255.0));
	point = VERTEX;
	pigment = COLOR.rgb;
	if (!OUTPUT_IS_SRGB) {
		pigment = pow(pigment, vec3(2.2));
	}
	if (material_id == 9) {
		pigment *= lacquer;
	}
}

void fragment() {
	vec3 n = FRONT_FACING ? NORMAL : -NORMAL;
	NORMAL = n;
	float eye = clamp(dot(n, VIEW), .0, 1.);
	float edge = (1. - eye) * (1. - eye);
	vec3 spec = reflect(-VIEW, n);
	float sky = smoothstep(-.18, .48, spec.y);
	float line = 1. - smoothstep(.0, .14, abs(spec.y - .21));
	vec2 patch = point.xz + vec2(.43, .91) * point.y;
	vec4 noise = texture(grain, patch * .68);
	float tool = noise.b - .5;
	float wear = noise.a - .5;
	vec3 dye = pigment;
	float metal = .09;
	float buff = .10;
	float rough = .43;
	float light = .0;
	if (material_id == 1) {
		// Burnished rails and brushed pistons.
		metal = .70;
		rough = .28 + .19 * tool;
		buff = .52;
		dye *= 1. + .36 * tool + .25 * wear;
	} else if (material_id == 15) {
		dye += vec3(.03, .24, .31) * sky + vec3(.13, .51, .57) * line;
		rough = .18;
		metal = .41;
		buff = .52;
	} else if (material_id == 3 || material_id == 0 || material_id == 5) {
		dye *= 1. + .26 * wear + .14 * tool;
		rough = .78;
		metal = .0;
		buff = .025;
	} else if (material_id == 4 || material_id == 14 || material_id == 17 || material_id == 18) {
		if (material_id == 17) {
			dye = mix(vec3(1., .39, .055), dye, green);
		}
		light = material_id == 18 ? .24 + 2.02 * thrust : (material_id == 4 ? (OUTPUT_IS_SRGB ? .925 : 1.46) : 1.13);
	} else {
		float polish = smoothstep(.31, .59, tool + .62 * wear);
		dye *= 1. + .195 * tool + .09 * wear;
		rough = .39 + .09 * wear - .17 * polish;
		buff += .19 * polish;
	}
	float bounce = OUTPUT_IS_SRGB ? .104 : .18;
	ALBEDO = dye * (light > .0 ? .12 : (OUTPUT_IS_SRGB ? .868 : 1.));
	METALLIC = metal;
	ROUGHNESS = rough;
	SPECULAR = .42;
	EMISSION = dye * (bounce + light * (.57 + .39 * eye))
		+ mix(dye, vec3(1.), .53) * buff * (.24 * edge + .15 * sky + .26 * line);
}
