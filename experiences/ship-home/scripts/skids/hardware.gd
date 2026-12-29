# SPDX-License-Identifier: GPL-3.0-or-later
extends RefCounted
## A single landing owns all parts. Repeated parts share a draw, the opaque
## finish and the existing Pier 03 grain map. No clock, rig or per-frame bake.
const Wharf := preload("res://scripts/pier03/wharf/wharf.gd")
const LAYER := 1 << 15
const WALK := 1 << 19
const ROOT := "res://assets/skids/skid_"
const PARTS := [&"socket", &"sleeve", &"guide", &"damper", &"ankle", &"link", &"shoe"]
var paint := ShaderMaterial.new()
var body := StaticBody3D.new()
var pieces: Dictionary[StringName, MultiMesh] = {}
var _parent: Node3D
var _distant: MultiMeshInstance3D


func _init(parent: Node3D, industrial: bool) -> void:
	_parent = parent
	paint.shader = preload("res://shaders/skids/field_metal.gdshader")
	paint.set_shader_parameter(&"grain", Wharf._map("grain"))
	paint.set_shader_parameter(&"industrial", industrial)
	# Match the hull's distance switch. Keep all four load paths in a
	# single draw when the pilot walks out of sight of the instruments.
	_distant = _row(&"distant", 4)
	_distant.visibility_range_begin = 115.
	_distant.visibility_range_end = 550.
	for key: StringName in PARTS:
		_row(key, 8 if key == &"link" else 4)
	_row(&"cable", 4)
	body.name = "Footing"
	body.collision_mask = 0
	body.collision_layer = 0
	parent.add_child(body)


func _fit(node: GeometryInstance3D, key: StringName) -> void:
	node.name = String(key).to_pascal_case()
	node.material_override = paint
	node.layers = LAYER
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	node.visibility_range_end = 160.
	node.lod_bias = 1.15
	_parent.add_child(node)
	if _distant:
		node.visibility_parent = node.get_path_to(_distant)


func _row(key: StringName, count: int) -> MultiMeshInstance3D:
	var row := MultiMesh.new()
	row.transform_format = MultiMesh.TRANSFORM_3D
	# In GL compatibility, an empty instance tint with custom data
	# can multiply both the mesh dye and its finish byte by zero.
	row.use_colors = true
	row.use_custom_data = true
	row.mesh = load(ROOT + String(key) + ".res")
	row.instance_count = count
	for i in count:
		row.set_instance_color(i, Color.WHITE)
	pieces[key] = row
	var node := MultiMeshInstance3D.new()
	node.multimesh = row
	_fit(node, key)
	return node


func pose(key: StringName, index: int, frame: Transform3D, pressure: float) -> void:
	var row := pieces[key]
	row.set_instance_transform(index, frame)
	row.set_instance_custom_data(index, Color(pressure, 0., 0., 1.))


func single(key: StringName) -> MeshInstance3D:
	var part := MeshInstance3D.new()
	part.mesh = load(ROOT + String(key) + ".res")
	_fit(part, key)
	return part


func _shape(key: String, frame: Transform3D, shape: Shape3D) -> void:
	var unit := CollisionShape3D.new()
	unit.name = key
	unit.transform = frame
	unit.shape = shape
	body.add_child(unit)


func drum(key: String, frame: Transform3D, radius: float, height: float) -> void:
	var shape := CylinderShape3D.new()
	shape.radius = radius
	shape.height = height
	_shape(key, frame, shape)


func box(key: String, frame: Transform3D, size: Vector3) -> void:
	var shape := BoxShape3D.new()
	shape.size = size
	_shape(key, frame, shape)


func guard(key: String, at: Transform3D, size: Vector3) -> void:
	# Upright stanchions on an inclined sill make a parallelepiped. Supply
	# its eight corners directly, keeping the physics transform orthonormal.
	var shape := ConvexPolygonShape3D.new()
	var corners := PackedVector3Array()
	for i in 8:
		var p := Vector3(i & 1, (i >> 1) & 1, (i >> 2) & 1) - Vector3.ONE * .5
		corners.append(at.basis * (size * p))
	shape.points = corners
	shape.margin = .003
	_shape(key, Transform3D(Basis.IDENTITY, at.origin), shape)


func imprint(feet: Array, gate: Vector3, normal: Vector3, toe: Vector3) -> MultiMeshInstance3D:
	# Match the survey stakes. One tangent patch per shoe follows its own
	# triangle, so no horizontal apron projects through the hillside.
	var mask := PlaneMesh.new()
	mask.size = Vector2(2.13, 2.13)
	var row := MultiMesh.new()
	row.transform_format = MultiMesh.TRANSFORM_3D
	row.mesh = mask
	row.instance_count = 6
	for i in 4:
		var shoe: Transform3D = feet[i].shoe
		row.set_instance_transform(i, shoe.translated(Vector3.UP * .005))
	var flat := Basis.looking_at((gate - toe).slide(normal), normal)
	var plate := flat.scaled_local(Vector3(1.38, 1., 1.38))
	row.set_instance_transform(4, Transform3D(plate, gate + Vector3.UP * .005))
	var lip := flat.scaled_local(Vector3(.74, 1., .26))
	row.set_instance_transform(5, Transform3D(lip, toe + Vector3.UP * .005 - flat.z * .062))
	var mark := MultiMeshInstance3D.new()
	mark.multimesh = row
	mark.name = "Imprints"
	mark.layers = LAYER
	mark.visibility_range_end = 27.
	mark.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var ink := ShaderMaterial.new()
	ink.shader = preload("res://shaders/pad_footing.gdshader")
	mark.material_override = ink
	_parent.add_child(mark)
	return mark
