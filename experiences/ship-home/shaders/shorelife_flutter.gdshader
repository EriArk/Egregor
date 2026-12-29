// SPDX-License-Identifier: GPL-3.0-or-later
shader_type spatial;
render_mode specular_schlick_ggx;
uniform vec2 stroke;
uniform float night;
uniform bool skimmer;

void vertex() {
	if (UV2.y > .5) {
		float side = sign(VERTEX.x);
		float radius = abs(VERTEX.x);
		float lift = stroke.x - stroke.y*(radius*.82 + (1.-UV2.y)*1.29);
		float angle = (skimmer ? .05 + .37*lift : .38 + .84*lift) * side;
		float s = sin(angle), c = cos(angle);
		mat2 bend = mat2(vec2(c,s),vec2(-s,c));
		vec2 pivot = vec2(.026*side, .011);
		VERTEX.xy = bend*(VERTEX.xy-pivot) + pivot;
		NORMAL.xy = bend*NORMAL.xy;
	}
}

void fragment() {
	float edge = pow(1. - clamp(dot(NORMAL, VIEW), 0., 1.), 2.);
	ALBEDO = COLOR.rgb;
	EMISSION = COLOR.rgb*(.075+UV2.x*(.47+1.18*night)) + edge*UV2.y*vec3(.05,.21,.31);
	ROUGHNESS = skimmer ? .28 : .61;
	if (OUTPUT_IS_SRGB) {
		ALBEDO = sqrt(ALBEDO);
		EMISSION = .71*sqrt(EMISSION);
	}
}
