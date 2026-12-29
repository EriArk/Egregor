# SPDX-License-Identifier: GPL-3.0-or-later
extends RefCounted
## Keep a single painted face and iris atlas. Red and blue are the pack's
## actual skin and iris masks. Leave the pupil, catchlights and shading in
## place. The inset around the eye uses the same tint on vertex colours.
const Patterns = preload("patterns.gd")
const INK := """
shader_type spatial;
render_mode cull_disabled;
uniform sampler2D painted : source_color, filter_linear_mipmap;
uniform sampler2D zones : filter_linear_mipmap;
uniform vec3 complexion;
uniform vec3 iris;
uniform vec3 bottom;
uniform bool inset;
void fragment() {
	vec3 rgb = inset ? COLOR.rgb : texture(painted,UV).rgb;
	vec3 mask = inset ? vec3(1.0,0.0,0.0) : texture(zones,UV).rgb;
	if (OUTPUT_IS_SRGB) {
		rgb = pow(rgb,vec3(2.2));
	}
	float light = dot(rgb,vec3(0.2126,0.7152,0.0722));
	rgb *= mix(vec3(1.0),complexion/vec3(0.87137,0.55201,0.37626),mask.r);
	rgb = mix(rgb,bottom*clamp(light*5.0,0.35,1.30),mask.g);
	rgb = mix(rgb,iris*clamp(light*10.0,0.18,1.65),mask.b);
	rgb = clamp(rgb,vec3(0.0),vec3(1.0));
	ALBEDO = OUTPUT_IS_SRGB ? pow(rgb,vec3(1.0/2.2)) : rgb;
	ROUGHNESS = mix(0.83,0.37,mask.b);
}
"""
var _skin := Shader.new()
var _face: Texture2D
var _eyes: Texture2D
var _face_mask: Texture2D
var _eyes_mask: Texture2D
var _paints := {}
var _uniforms := {}
var _roles := {}

func setup(pack: Patterns) -> bool:
	_face = pack.image("face-round.png",1024)
	_face_mask = pack.image("mask-round.png",1024)
	_eyes = pack.image("iris.png",512)
	_eyes_mask = pack.image("mask-iris.png",512)
	if not _face or not _face_mask or not _eyes or not _eyes_mask:
		return false
	_skin.code = INK
	_roles = pack.surfaces
	_uniforms = pack.manifest.wearables
	return true

func _portrait(role: String, look: Dictionary) -> Material:
	var eyes := role == "Original painted iris"
	var bottom: Color = look.fabric.lerp(Color("33405a"),.67)
	var key: String = role + (look.iris.to_html() if eyes else look.skin.to_html())
	if role == "Body":
		key += bottom.to_html()
	if not _paints.has(key):
		var mat := ShaderMaterial.new()
		mat.shader = _skin
		mat.set_shader_parameter("painted",_eyes if eyes else _face)
		mat.set_shader_parameter("zones",_eyes_mask if eyes else _face_mask)
		mat.set_shader_parameter("inset",role == "Face skin transition")
		var skin: Color = look.skin.srgb_to_linear()
		var iris: Color = look.iris.srgb_to_linear()
		mat.set_shader_parameter("complexion",Vector3(skin.r,skin.g,skin.b))
		mat.set_shader_parameter("iris",Vector3(iris.r,iris.g,iris.b))
		bottom = bottom.srgb_to_linear()
		mat.set_shader_parameter("bottom",Vector3(bottom.r,bottom.g,bottom.b))
		_paints[key] = mat
	return _paints[key]

func _dye(role: String, source: BaseMaterial3D, paint: Color) -> Material:
	var key := role + paint.to_html()
	if not _paints.has(key):
		var cloth := source.duplicate() as BaseMaterial3D
		cloth.albedo_color = paint
		_paints[key] = cloth
	return _paints[key]

func dress(part: MeshInstance3D, source: ArrayMesh, id: String, look: Dictionary) -> void:
	var uniform: Dictionary = _uniforms.get(id,{})
	var tint: String = uniform.get("tintMaterial","")
	var skin: Color = look.skin.srgb_to_linear()
	var contrast := clampf(sqrt(skin.get_luminance()/Color("f7d8bf").srgb_to_linear().get_luminance()),.12,1.)
	var slot: String = uniform.get("slot","")
	for i in source.get_surface_count():
		var role: String = _roles[id][i]
		var mat := source.surface_get_material(i) as BaseMaterial3D
		if role in ["Body","Original painted iris","Face skin transition"]:
			part.set_surface_override_material(i,_portrait(role,look))
			continue
		if not mat:
			continue
		var paint: Color
		if id.begins_with("hair-"):
			paint = look.trim if role == "HairClip" else look.dye
		elif role in ["Mouth Contour","Soft warm eyelid","Warm brown eyebrow"]:
			paint = mat.albedo_color
			if role == "Warm brown eyebrow":
				paint = paint.lerp(look.dye,.31)
			paint = paint.srgb_to_linear().darkened(1.-contrast).linear_to_srgb()
		elif slot == "headwear" and role in ["ivory","forest"]:
			paint = look.fabric if role == "ivory" else look.trim
		elif role == tint:
			match slot:
				"top": paint = look.fabric
				"shoes": paint = look.trim.lerp(Color("253744"),.62)
				_: paint = look.fabric.lerp(Color("33405a"),.67)
		elif not uniform.is_empty() and role in ["orange","peach","denim-light","stitch"]:
			paint = look.trim
		else:
			continue
		part.set_surface_override_material(i,_dye(role,mat,paint))
