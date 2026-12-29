# SPDX-License-Identifier: GPL-3.0-or-later
extends RefCounted
## Two local, depth-tested pieces. No screen labels or permanent light.
const Plan = preload("../practice_art/layout.gd")
const GOLD := Color("ffb648")
const LOCK := Color("8afee4")
var _target: MeshInstance3D
var _wire: MeshInstance3D
var _paint: StandardMaterial3D


static func _mesh(parent: Node3D, name: String, shape: Mesh, tint: Color) -> MeshInstance3D:
	var mesh := MeshInstance3D.new()
	mesh.name = name
	mesh.mesh = shape
	mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var paint := StandardMaterial3D.new()
	paint.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	paint.albedo_color = tint
	mesh.material_override = paint
	parent.add_child(mesh)
	return mesh


func show_goal(root: Node3D, id: String, active: bool) -> void:
	if id.is_empty():
		if is_instance_valid(_target):
			_target.hide()
		return
	if not is_instance_valid(_target):
		var ring := TorusMesh.new()
		ring.outer_radius = 1.
		ring.inner_radius = .92
		ring.rings = 32
		ring.ring_segments = 6
		_target = _mesh(root,"PracticeGoal",ring,GOLD)
		_paint = _target.material_override as StandardMaterial3D
	_target.show()
	_paint.albedo_color = LOCK if active else GOLD
	var axes := Basis.IDENTITY
	var radius := .84
	var point: Vector3 = Plan.POINTS[id]
	match id:
		"anchor":
			axes = Basis(Vector3.BACK,PI*.5)
			radius = .39
		"reverse":
			axes = Basis(Vector3.BACK,PI)
			point.x += 1.
		"landing":
			radius = 1.49
		"start":
			radius = 1.09
	_target.transform = Transform3D(axes.scaled(Vector3.ONE*radius),point+axes.y*.082)


func cable(root: Node3D, a: Vector3, b: Vector3) -> void:
	if not b.is_finite() or a.distance_squared_to(b) < .01:
		if is_instance_valid(_wire):
			_wire.hide()
		return
	if not is_instance_valid(_wire):
		var cord := CylinderMesh.new()
		cord.height = 1.
		cord.radial_segments = 8
		cord.top_radius = .014
		cord.bottom_radius = .018
		_wire = _mesh(root,"TautLine",cord,LOCK)
	_wire.show()
	var basis := Basis(Quaternion(Vector3.UP,a.direction_to(b)))
	basis.y *= a.distance_to(b)
	_wire.transform = Transform3D(basis,(a+b)*.5)


func erase() -> void:
	for piece in [_target,_wire]:
		if is_instance_valid(piece):
			piece.queue_free()
			piece.hide()
	_target = null
	_wire = null
	_paint = null
