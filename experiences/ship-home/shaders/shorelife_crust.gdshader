// SPDX-License-Identifier: GPL-3.0-or-later
shader_type spatial;
render_mode specular_disabled;
uniform sampler2D eddies : repeat_enable, filter_linear_mipmap;
varying vec2 rock;

void vertex() {
	rock = VERTEX.xz + VERTEX.y*vec2(.37,.71);
}

void fragment() {
	float fleck = texture(eddies, rock*.67).r;
	float bed = texture(eddies, rock*.29 + .067*fleck).r;
	float crust = smoothstep(.28,.72, .44*fleck+.56*bed);
	float light = UV2.x * (.61 + .73*crust);
	ALBEDO = COLOR.rgb*(.35+.64*crust);
	EMISSION = vec3(1.,.21,.035)*light;
	ROUGHNESS = .97;
	if (OUTPUT_IS_SRGB) {
		ALBEDO = sqrt(ALBEDO);
		EMISSION = .9*sqrt(EMISSION);
	}
}
