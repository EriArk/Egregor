// SPDX-License-Identifier: GPL-3.0-or-later
shader_type spatial;
// Baked colour alpha is a material tag. The surface stays opaque, including
// the illuminated inlays, so the renderer can keep each module in one batch.
varying float height;
varying vec3 grain_pos;
uniform bool coastal = false;
void vertex(){
	height = VERTEX.y;
	grain_pos = VERTEX;
}
void fragment(){
	float strip = 1.0 - step(.25,COLOR.a);
	float metal = step(.25,COLOR.a) * (1.0-step(.8,COLOR.a));
	vec3 pigment = COLOR.rgb;
	if (OUTPUT_IS_SRGB) pigment = pow(max(pigment,vec3(0.)), vec3(.454545));
	if(coastal && strip<.5 && pigment.r>pigment.g*1.18){
		float v=grain_pos.z*41.+grain_pos.x*9.+grain_pos.y*82.;
		float detail=1.-smoothstep(.8,3.2,fwidth(v));
		float fibre=sin(v+sin(grain_pos.x*5.+grain_pos.y*3.)+sin(v*.43));
		pigment*=1.+detail*(.047*fibre+.025*sin(v*2.17));
	}
	float rim = pow(1.0-max(0.0,dot(NORMAL,VIEW)),3.);
	ALBEDO = pigment * mix(.68,1.,smoothstep(0.,.62,height));
	ROUGHNESS = mix(.58,.34,metal);
	METALLIC = metal*.46;
	EMISSION = strip*pigment*(1.14+.07*sin(TIME*1.8+height*3.)) + rim*metal*vec3(.046,.066,.081);
}
