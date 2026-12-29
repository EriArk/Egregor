// SPDX-License-Identifier: GPL-3.0-or-later
shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, cull_disabled, shadows_disabled;

uniform vec3 light_tint : source_color;
uniform float age;
uniform float rush;
varying float intensity;

void vertex() {
	// A small lens halo at each moving body. The opaque geometry
	// underneath still catches sunlight and occludes other glints.
	float size = length(MODELVIEW_MATRIX[0].xyz);
	MODELVIEW_MATRIX[0].xyz = vec3(size,0.,0.);
	MODELVIEW_MATRIX[1].xyz = vec3(0.,size,0.);
	MODELVIEW_MATRIX[2].xyz = vec3(0.,0.,size);
	float glint = .5+.5*sin(age*7.43+INSTANCE_CUSTOM.x*62.);
	intensity = INSTANCE_CUSTOM.y*(.16+.21*glint+.23*rush);
}

void fragment() {
	vec2 q = UV*2.-1.;
	float d = max(0., 1.-dot(q,q));
	float bloom = d*d*d;
	ALBEDO = light_tint;
	ALPHA = intensity * bloom * (.27 + 1.13*bloom*bloom);
}
