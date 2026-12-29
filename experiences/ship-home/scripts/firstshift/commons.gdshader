// SPDX-License-Identifier: GPL-3.0-or-later
// The bakehouse crust has contact light in UV2, not the street's finish
// selector. Keep the baker's brush and let the field light the picnic.
shader_type spatial;
render_mode diffuse_burley, specular_schlick_ggx, cull_disabled;

uniform sampler2D brush : repeat_enable, filter_linear_mipmap;

void fragment() {
	if (!FRONT_FACING) {
		NORMAL = -NORMAL;
	}
	vec2 grain = texture(brush, UV).rg - .5;
	float contact = clamp(UV2.x, 0., 1.);
	vec3 crust = COLOR.rgb * (1. + dot(grain, vec2(.14, .19)));
	crust *= .52 + .48 * contact;
	ALBEDO = OUTPUT_IS_SRGB ? crust : crust * crust;
	EMISSION = ALBEDO * (OUTPUT_IS_SRGB ? .12 : .024);
	ROUGHNESS = .84;
	SPECULAR = .13;
}
