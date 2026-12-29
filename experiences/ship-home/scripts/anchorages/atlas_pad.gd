# SPDX-License-Identifier: GPL-3.0-or-later
extends RefCounted
## The passenger pier is in the same place in all three outpost profiles.
## Full outboard deck, then a 4.63 m gap in the rail on the ship's right.
const SOCKET := Transform3D(Basis.IDENTITY,Vector3(-112,0,0))
const SPAWN := Vector3(10.15,.08,1.40)
const DESK := Vector3(18.2,.94,1.40)
const SIDES := [-1.,1.]


static func _box(body: StaticBody3D, p: Vector3, size: Vector3) -> void:
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size=size
	shape.shape=box
	shape.position=p
	body.add_child(shape)


static func install(parent: Node3D, walk_layer: int) -> Dictionary:
	var body := parent.get_node_or_null("TransferDeck") as StaticBody3D
	if body:
		body.collision_layer=walk_layer
		return {"desk":DESK,"spawn":SPAWN}
	body=StaticBody3D.new()
	body.name="TransferDeck"
	body.collision_layer=walk_layer
	body.collision_mask=0
	parent.add_child(body)
	_box(body,Vector3(0,-.357,0),Vector3(24.4,.714,27.))
	_box(body,Vector3(16.94,-.277,DESK.z),Vector3(9.56,.554,13.))
	_box(body,Vector3(-12.086,.538,0),Vector3(.15,1.076,26.79))
	_box(body,Vector3(21.572,.538,DESK.z),Vector3(.15,1.076,12.777))
	for side: float in SIDES:
		var joint := DESK.z+side*2.318
		var end := 13.363*side
		_box(body,Vector3(0,.538,end),Vector3(24.24,1.076,.155))
		_box(body,Vector3(12.086,.538,(joint+end)*.5),Vector3(.155,1.076,absf(end-joint)))
		for sx: float in SIDES:
			_box(body,Vector3(sx*11.731,1.335,side*13.026),Vector3(.861,2.67,.861))
		_box(body,Vector3(16.834,1.245,DESK.z+6.358*side),Vector3(9.52,2.49,.166))
		_box(body,Vector3(16.804,.326,DESK.z+5.347*side),Vector3(.759,.652,.767))
		for x: float in [14.609,18.999]:
			_box(body,Vector3(x,.231,DESK.z+4.969*side),Vector3(2.41,.462,.651))
			_box(body,Vector3(x,.676,DESK.z+5.194*side),Vector3(2.41,.56,.174))
		for x: float in [17.806,20.763]:
			_box(body,Vector3(x,1.516,DESK.z+side*2.762),Vector3(.39,3.032,.39))
	_box(body,Vector3(15.92,.19,5.415),Vector3(.413,.38,.529))
	_box(body,Vector3(19.274,3.231,DESK.z),Vector3(3.916,.491,6.781))
	_box(body,Vector3(18.807,.449,DESK.z),Vector3(1.134,.898,3.996))
	_box(body,Vector3(18.357,1.003,DESK.z),Vector3(.314,.381,.96))
	return {"desk":DESK,"spawn":SPAWN}
