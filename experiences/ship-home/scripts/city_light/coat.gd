# SPDX-License-Identifier: GPL-3.0-or-later
extends RefCounted
## Derive a single opaque shader from the installed joinery finish. Preserve
## the grain, UVs, wear, specular response and lighting of the original cut.
const Finish = preload("../nearshore_arch/finish.gd")
const Field = preload("penumbra.gd")
const PARAMETERS := """
uniform sampler2D contact_map : filter_linear_mipmap, repeat_disable;
uniform vec4 contact_rect;
uniform float contact_level;
varying flat float pavement;
"""
const SELECT := """
	pavement = (NORMAL.y > .9999 && (trade <= 2 || trade == 7 || trade == 8)) ? 1. : 0.;
"""
const ATTENUATE := """
	if (pavement > .5 && point.y >= contact_level-.03 && point.y <= contact_level+.06) {
		vec2 here = (point.xz-contact_rect.xy)*contact_rect.zw;
		if (here.x >= 0. && here.x <= 1. && here.y >= 0. && here.y <= 1.) {
			float loss = texture(contact_map,here).r * (OUTPUT_IS_SRGB ? .68 : 1.);
			vec3 tint = vec3(1.,.91,.79)*loss;
			col *= vec3(1.)-tint;
			shine *= vec3(1.)-.56*tint;
		}
	}
"""
const POINT := "varying vec3 point;"
const LOCAL := "point = VERTEX;"
const PAINT := "ALBEDO = col*shade;"

static func variant() -> Shader:
	var source := Finish.COAT
	# Leave the original finish alone if its interface ever changes.
	for anchor: String in [POINT,LOCAL,PAINT]:
		if source.count(anchor)!=1:
			push_warning("Nearshore paving has a different finish. Skipping contact shading.")
			return null
	var shader := Shader.new()
	shader.code = source.replace(POINT,POINT+PARAMETERS).replace(LOCAL,LOCAL+SELECT).replace(PAINT,ATTENUATE+PAINT)
	return shader

static func bind_field(shader: Shader, base: ShaderMaterial, field: Field,
		offset: Vector3) -> ShaderMaterial:
	var material := ShaderMaterial.new()
	material.resource_name = "Nearshore paving"
	material.shader = shader
	var corner := field.area.position-Vector2(offset.x,offset.z)
	var scale := Vector2.ONE/field.area.size
	material.set_shader_parameter("grain",base.get_shader_parameter("grain"))
	material.set_shader_parameter("contact_map",field.texture())
	material.set_shader_parameter("contact_rect",Vector4(corner.x,corner.y,scale.x,scale.y))
	material.set_shader_parameter("contact_level",field.level-offset.y)
	return material
