# SPDX-License-Identifier: GPL-3.0-or-later
extends StaticBody3D
## The same closed hull stops the motor, jet pack and spring probe.

func _box(at: Vector3, size: Vector3, pitch := .0) -> void:
	var volume := BoxShape3D.new()
	volume.size = size
	var collider := CollisionShape3D.new()
	collider.shape = volume
	collider.position = at
	collider.rotation.z = pitch
	add_child(collider)


func fit(walk_layer: int) -> void:
	name = "MillFloor"
	collision_layer = walk_layer
	collision_mask = 0
	_box(Vector3(0,-.14,0), Vector3(7.92,.28,8.82))
	for s: float in [-1.,1.]:
		_box(Vector3(s*3.778,1.538,0), Vector3(.427,3.51,8.85))
		_box(Vector3(0,1.914,s*4.209), Vector3(7.97,4.31,.491))
		_box(Vector3(s*1.889,3.347,0), Vector3(4.298,.539,8.87), -s*atan(.3))
		# The lower plinth and machinery are recessed behind the counter.
		_box(Vector3(s*2.388,.229,-2.921), Vector3(2.402,.463,2.239))
		_box(Vector3(s*2.388,1.271,-2.982), Vector3(2.148,1.648,1.853))
		_box(Vector3(s*3.361,.297,3.026), Vector3(.719,.593,1.388))
		_box(Vector3(s*1.12,2.134,-1.51), Vector3(.472,.428,.472))
		# Reachable tassels and side lanterns are shallow along the wall.
		for z: float in [-1.106,2.197]:
			_box(Vector3(s*3.491,1.79,z), Vector3(.329,.599,.333))
	_box(Vector3(0,2.789,1.164),Vector3(.677,.586,.677))
	_box(Vector3(-3.377,.289,.528), Vector3(.696,.577,2.58))
	_box(Vector3(-3.369,.712,.528), Vector3(.483,.294,1.123))
	_box(Vector3(3.313,.169,.461), Vector3(.551,.341,2.544))
	_box(Vector3(3.528,.501,.461), Vector3(.169,.453,2.544))
	_box(Vector3(1.692,.399,4.015), Vector3(2.439,.817,.467))
	_box(Vector3(0,.435,-3.844), Vector3(2.718,.871,.617))
	_box(Vector3(0,.089,-2.446), Vector3(2.268,.182,1.319))
	_box(Vector3(0,.342,-1.749), Vector3(2.588,.683,.811))
	_box(Vector3(-.329,.773,-1.586), Vector3(.249,.183,.249))
	_box(Vector3(.427,.751,-1.831), Vector3(.457,.145,.392))
	_box(Vector3(.426,.846,-2.237), Vector3(.484,1.331,.42))
