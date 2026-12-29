# SPDX-License-Identifier: GPL-3.0-or-later
extends StaticBody3D
## One stable walking volume for every combination of furniture and vault.
## The pilot's capsule, spring arm and jetpack share these solids. The host
## and anything held by the diners belong to the party, never to the house.

func _fit(label: String, shape: Shape3D, at: Vector3) -> void:
	var contact := CollisionShape3D.new()
	contact.name = label
	contact.position = at
	contact.shape = shape
	add_child(contact)


func _box(label: String, at: Vector3, extent: Vector3) -> void:
	var shape := BoxShape3D.new()
	shape.size = extent
	_fit(label, shape, at)


func _round(label: String, at: Vector3, radius: float, low: float, high: float) -> void:
	var shape := CylinderShape3D.new()
	shape.radius = radius
	shape.height = high-low
	_fit(label, shape, at + Vector3.UP*((high+low)*.5))


func _hull(label: String, vertices: PackedVector3Array, at: Vector3) -> void:
	var shape := ConvexPolygonShape3D.new()
	shape.margin = .001
	shape.points = vertices
	_fit(label, shape, at)


func build(mask: int) -> void:
	name = "WalkingFloor"
	collision_layer = mask
	collision_mask = 0
	_box("Boards", Vector3(0,-.162,0), Vector3(9.48,.324,8.64))
	_box("Ridge", Vector3(0,4.595,0), Vector3(4.08,1.15,8.68))
	for sign_x: float in [-1.,1.]:
		var end := "Hearth" if sign_x < 0. else "Dresser"
		_box(end+"Wall", Vector3(sign_x*4.56,2.4,0), Vector3(.32,5.2,8.68))
		_box(end+"Gable", Vector3(0,2.4,sign_x*4.16), Vector3(9.46,5.2,.32))
		# Solid haunches behind the three alternative rib profiles.
		var arch := PackedVector3Array()
		for z: float in [-4.34,4.34]:
			for xy in [Vector2(2.,4.02),Vector2(4.47,3.052),Vector2(4.47,5.1),Vector2(2.,5.1)]:
				arch.append(Vector3(xy.x*sign_x,xy.y,z))
		_hull(end+"Arch", arch, Vector3.ZERO)
		_box(end+"Braid", Vector3(sign_x*3.635,3.238,0), Vector3(.53,1.13,8.))
		_box(end+"Plinth", Vector3(sign_x*3.74,.4425,.8), Vector3(1.32,.885,2.41))
		_box(end+"Mantel", Vector3(sign_x*4.17,2.2825,.8), Vector3(.46,2.795,2.41))
		_round(end+"Seat", Vector3(sign_x*1.9,0,-1.38), .41, .0, .45)
		_box(end+"Back", Vector3(sign_x*2.18,.722,-1.38), Vector3(.12,.563,.45))
	var outline := PackedVector3Array()
	for i in 40:
		var angle := TAU*i/40.
		for y: float in [.0,.761]:
			outline.append(Vector3(1.48*cos(angle),y,.825*sin(angle)))
	_hull("Oval", outline, Vector3(0,0,-1.38))
	_round("Wheel", Vector3(0,0,-1.38), .578, 2.48, 3.16)
	_round("Chain", Vector3(0,0,-1.38), .119, 3.16, 4.2)
	_round("PorchLamp", Vector3(0,0,2.26), .17, 2.677, 4.2)
