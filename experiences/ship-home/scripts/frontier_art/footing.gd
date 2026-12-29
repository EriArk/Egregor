# SPDX-License-Identifier: GPL-3.0-or-later
extends StaticBody3D
## One local static body. Keep clear space inside the stall, between the
## turntables, on the entire west face and in front of the survey screen.
const Porter := preload("porter.gd")

func _put(at: Vector3, shape: Shape3D) -> void:
	var fixture := CollisionShape3D.new()
	fixture.shape = shape
	fixture.position = at
	add_child(fixture)

func _box(at: Vector3, size: Vector3) -> void:
	var shape := BoxShape3D.new()
	shape.size = size
	_put(at, shape)

func _drum(x: float, z: float, radius: float, height: float) -> void:
	var shape := CylinderShape3D.new()
	shape.radius = radius
	shape.height = height
	_put(Vector3(x, height * .5, z), shape)

func install(stage: int, layer: int, console: Vector3) -> void:
	name = "Footing"
	collision_layer = layer
	collision_mask = 0
	_box(Vector3(5.5, -.11, 0), Vector3(11, .22, 9))
	_drum(console.x, console.z, .394, 1.36)
	if stage == 0:
		return
	for side in [-1., 1.]:
		_box(Vector3(6.06, .384, 4.39 * side), Vector3(9.8, .768, .115))
	_box(Vector3(10.9, .384, 0), Vector3(.115, .768, 8.78))
	if stage == 1:
		_camp()
	else:
		_exchange()

func _camp() -> void:
	for centre in [Vector3(5.06, 0, 2.97), Vector3(7.40, 0, -2.97)]:
		_box(centre + Vector3.UP * .86, Vector3(2.56, 1.72, 2.15))
	_box(Vector3(2.302, .438, 2.983), Vector3(.944, .876, 1.693))
	_box(Vector3(8.012, .454, 3.329), Vector3(1.944, .908, 1.637))
	_box(Vector3(9.632, .332, -3.191), Vector3(.87, .664, 1.354))
	_drum(3.38, -2.94, .452, 3.14)
	_box(Vector3(2.61, .30, -2.94), Vector3(.517, .60, .682))
	_box(Vector3(4.047, .33, -2.94), Vector3(.406, .66, .74))
	_drum(4.424, -2.94, .254, 1.21)

func _exchange() -> void:
	_box(Vector3(4.1, 1.147, -2.95), Vector3(1.92, 2.294, 1.912))
	_box(Vector3(2.776, 1.221, -2.95), Vector3(.113, 2.442, .591))
	_box(Vector3(4.13, 3.147, -2.95), Vector3(2.493, 1.864, 2.493))
	_box(Vector3(1.953, .36, -2.981), Vector3(.83, .72, 1.46))
	_box(Vector3(2.033, .39, 3.239), Vector3(1.076, .78, 1.542))
	for x: float in [3.054, 7.19]:
		for z: float in [1.98, 4.032]:
			_drum(x, z, .10, 2.377)
	_box(Vector3(5.105, 2.434, 2.94), Vector3(4.83, .177, 2.826))
	_box(Vector3(6.114, .31, 2.19), Vector3(1.854, .62, .81))
	_box(Vector3(5.124, .69, 3.835), Vector3(3.61, 1.38, .472))
	_drum(6.114, 2.84, .247, 1.21)
	_drum(6.538, -2.699, .251, 1.21)
	_box(Vector3(6.538, .327, -2.324), Vector3(.813, .654, .372))
	for side in [-1., 1.]:
		# Reserve the swept disc. The suspended load stays above head height
		# whenever it is not on one of these guarded loading tables.
		_drum(Porter.AXIS, side * Porter.STOP, 1.2, 1.592)
		_drum(Porter.LINE, side * 4.248, .127, 3.5)
