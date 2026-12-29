# SPDX-License-Identifier: GPL-3.0-or-later
extends StaticBody3D
## Match the walking plane, arches and two recesses in tools/copper_port.
## All four marked destinations share a single continuous floor.
const HALF_X := 10.435
const HALF_Z := 10.812


func _box(p: Vector3, size: Vector3, frame := Transform3D.IDENTITY) -> void:
	var panel := CollisionShape3D.new()
	var shape := BoxShape3D.new()
	shape.size = size
	panel.shape = shape
	panel.transform = frame.translated_local(p)
	add_child(panel)


func install(layer: int, board: Transform3D, bench: Transform3D) -> void:
	name = "TransitFloor"
	collision_layer = layer
	collision_mask = 0
	_box(Vector3(.0,-.35,.0),Vector3(21.2,.70,22.))
	# The pressure curtain continues above the handrail for a jumping pilot.
	for s: float in [-1., 1.]:
		_box(Vector3(HALF_X*s,2.55,.0),Vector3(.23,5.1,21.84))
		_box(Vector3(.0,2.55,HALF_Z*s),Vector3(21.,5.1,.23))
		_box(Vector3(6.69*s,1.41,8.348),Vector3(7.21,2.82,.76))
		_box(Vector3(2.93*s,1.59,8.31),Vector3(.773,3.18,1.177))
		_box(Vector3(5.68*s,2.81,-6.62),Vector3(1.36,5.62,1.37))
		_box(Vector3(8.76*s,.9,-8.94),Vector3(1.22,1.8,1.22))
		_box(Vector3(9.87*s,.90,-8.94),Vector3(.52,1.8,1.78))
		_box(Vector3(9.58*s,.9,4.81),Vector3(1.48,1.8,1.78))
		_box(Vector3(10.08*s,2.21,2.32),Vector3(.31,4.42,.32))
		_box(Vector3(7.96*s,4.54,-.42),Vector3(4.63,1.35,5.85))
	_box(Vector3(.0,4.08,8.313),Vector3(5.48,1.08,1.217))
	_box(Vector3(-.33,1.51,.0),Vector3(4.084,3.02,.99),board)
	_box(Vector3(-.16,1.46,.048),Vector3(4.21,2.92,1.407),bench)
	_box(Vector3(-.03,.741,.78),Vector3(1.1,1.482,.763),bench)


static func encloses(point: Vector3) -> bool:
	return point.is_finite() and absf(point.x) <= HALF_X and absf(point.z) <= HALF_Z and \
			point.y >= -.64 and point.y <= 4.16
