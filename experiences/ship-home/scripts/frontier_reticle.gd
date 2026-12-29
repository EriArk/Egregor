# SPDX-License-Identifier: GPL-3.0-or-later
extends Node3D
const Traits = preload("res://scripts/pilot_traits/effects.gd")
## FieldLanding-local sight. Ground owns every verdict and contact. The
## caller owns the lens, time, input and the real exterior during descent.
const TraitGround = preload("frontier_ground.gd")
const SKY_LAYER := 1 << 15
const SOCKET := -1.49 # both hulls, relative to site.hull
const TRAVEL := Vector2(2.51, 5.21) # full length at the limits of stroke
const GATE := Vector3(5.85, 0., 3.85)
const STEP := Vector3(7.52, 0., 1.95)
const MAPS := "res://assets/reticle/"
const Plate := preload("res://shaders/reticle/plate.gdshader")
const Drop := preload("res://shaders/reticle/drop.gdshader")
const Shoe := preload("res://shaders/reticle/shoe.gdshader")
const Exit := preload("res://shaders/reticle/exit.gdshader")

var _plate: MeshInstance3D
var _exit: MeshInstance3D
var _drops: MultiMesh
var _shoes: MultiMesh
var _phase := .0


func build(industrial: bool) -> void:
	if _plate:
		return
	name = "TouchdownSight"
	hide()
	var tag := "bison" if industrial else "wayfarer"
	var image := load(MAPS + tag + ".res") as Image
	_plate = _panel("Hull", Plate, 80, Vector2(18., 18.))
	_plate.material_override.set_shader_parameter(&"relief", ImageTexture.create_from_image(image))
	_drops = _batch("Guides", Drop, 81, QuadMesh.new(), 8)
	_exit = _panel("Starboard", Exit, 82, Vector2(2.4, 4.6))
	var disc := PlaneMesh.new()
	disc.size = Vector2.ONE * 3.4
	# The fifth instance is an upright cross, only over the rejected foot.
	# Even an edge-on contact plane must leave the fault legible.
	_shoes = _batch("Contacts", Shoe, 83, disc, 5)


func _attach(piece: GeometryInstance3D, label: String, program: Shader, priority: int) -> void:
	var ink := ShaderMaterial.new()
	ink.shader = program
	ink.render_priority = priority
	piece.name = label
	piece.layers = SKY_LAYER
	piece.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	piece.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
	piece.ignore_occlusion_culling = true
	piece.material_override = ink
	add_child(piece)


func _panel(label: String, program: Shader, priority: int, size: Vector2) -> MeshInstance3D:
	var sheet := PlaneMesh.new()
	sheet.size = size
	if program == Plate:
		sheet.subdivide_width = 31
		sheet.subdivide_depth = 31
	var piece := MeshInstance3D.new()
	piece.mesh = sheet
	piece.extra_cull_margin = 1.2
	_attach(piece, label, program, priority)
	return piece


func _batch(label: String, program: Shader, priority: int, shape: Mesh, count: int) -> MultiMesh:
	var row := MultiMesh.new()
	row.transform_format = MultiMesh.TRANSFORM_3D
	row.use_custom_data = true
	row.mesh = shape
	row.instance_count = count
	var piece := MultiMeshInstance3D.new()
	piece.multimesh = row
	piece.extra_cull_margin = 1.7
	_attach(piece, label, program, priority)
	return row


func aim(site: Dictionary, book: Traits.Career = null) -> void:
	if not _plate or site.is_empty():
		hide()
		return
	transform = Transform3D(Basis(Vector3.UP, site.yaw), site.center)
	var local := transform.inverse()
	var feet: PackedVector3Array = local * site.feet
	var normals: PackedVector3Array = site.normals
	var ceiling: float = site.hull.y - site.center.y + SOCKET
	_plate.position.y = ceiling
	_plate.material_override.set_shader_parameter(&"accepted", site.ok)
	var fault: int = -1 if site.ok else site.foot
	for i in 4:
		var up := (local.basis * normals[i]).normalized()
		var point := feet[i]
		var span := ceiling - point.y
		var travel := clampf(inverse_lerp(TRAVEL.x, TRAVEL.y, span), 0., 1.)
		var code := Color(travel, 1. if i == fault else (.5 if site.ok else 0.), 0.)
		var shoe := Basis(Quaternion(Vector3.UP, up))
		if book and site.ok:
			var size := Traits.shoe_scale(book, up.y, -point.y, TraitGround.Footprint.MIN_NORMAL_Y, TraitGround.STROKE)
			if size != 1.0: shoe = shoe.scaled(Vector3.ONE * size)
		_shoes.set_instance_transform(i, Transform3D(shoe, point))
		_shoes.set_instance_custom_data(i, code)
		# A rejected site can put the rock through or above a socket.
		var mid := Vector3(point.x, (ceiling + point.y) * .5, point.z)
		var rod := Basis(Vector3.RIGHT, Vector3.UP * maxf(.001, absf(span)), Vector3.BACK)
		_drops.set_instance_transform(i, Transform3D(rod, mid))
		_drops.set_instance_custom_data(i, code)
		# Same draw, with a light at each upper joint.
		var mount := Vector3(point.x, ceiling, point.z)
		_drops.set_instance_transform(i+4, Transform3D(Basis.IDENTITY, mount))
		_drops.set_instance_custom_data(i+4, Color(travel, code.g, 1.))
	if fault >= 0:
		_shoes.set_instance_transform(4, Transform3D(Basis.IDENTITY, feet[fault]))
		# A cliff can put the failed contact outside the lens. Preserve
		# the full signed height back to its socket for the fault glyph.
		_shoes.set_instance_custom_data(4, Color(0., 1., 1., ceiling - feet[fault].y))
	_shoes.visible_instance_count = 5 if fault >= 0 else 4

	# Ground supplies real walking points only on success. Else retain
	# the nominal direction as a hollow or barred exit, never a route.
	var gate: Vector3 = local * site.gate if site.ok else GATE
	var step: Vector3 = local * (site.spawn - Vector3.UP * .1) if site.ok else STEP
	_exit.transform = Transform3D(Basis.looking_at(step - gate), (step + gate) * .5)
	_exit.material_override.set_shader_parameter(&"span", gate.distance_to(step))
	_exit.material_override.set_shader_parameter(&"available", site.ok)
	_exit.material_override.set_shader_parameter(&"blocked", site.reason == "access")
	show()


func tick(dt: float) -> void:
	if visible and _plate and dt > 0.:
		_phase = fposmod(_phase + dt * .24, 1.)
		_plate.material_override.set_shader_parameter(&"phase", _phase)
