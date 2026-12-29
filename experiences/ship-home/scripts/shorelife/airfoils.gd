# SPDX-License-Identifier: GPL-3.0-or-later
extends RefCounted
## Native, closed profiles. Every member of a family shares a single surface.
const Harbour := preload("../pier03/wharf/gulls.gd")
const MODELS := "res://assets/shorelife/"

static func flock(parent: Node3D, biome: String, members: Array[MeshInstance3D]) -> void:
	var shape: ArrayMesh
	var shader: Shader
	var count := 3
	match biome:
		"prism":
			shape = load(MODELS + "ray.res")
			shader = preload("res://shaders/shorelife_mantle.gdshader")
		"steppe", "autumn":
			count = 2 if biome == "steppe" else 5
			shape = load(MODELS + ("kite.res" if biome == "steppe" else "swift.res"))
		_:
			shape = load(MODELS + "gull.res")
	if not shader:
		shader = Shader.new()
		shader.code = Harbour.FLIGHT_SHADER
	_install(parent,members,count,shape,shader)

static func offshore(parent: Node3D, members: Array[MeshInstance3D], source: MeshInstance3D) -> void:
	var paint := source.material_override as ShaderMaterial
	_install(parent,members,2,source.mesh,paint.shader)

static func _install(parent: Node3D, members: Array[MeshInstance3D], count: int,
		shape: Mesh, shader: Shader) -> void:
	for i in count:
		var node := MeshInstance3D.new()
		node.name = shape.resource_name + str(parent.get_child_count())
		node.mesh = shape
		var skin := ShaderMaterial.new()
		skin.shader = shader
		node.material_override = skin
		node.extra_cull_margin = 1.6
		node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		node.visibility_range_end = 158.
		parent.add_child(node)
		members.append(node)
