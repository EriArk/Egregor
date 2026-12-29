# SPDX-License-Identifier: GPL-3.0-or-later
extends StaticBody3D
## Kept independent of visual LOD. One uninterrupted floor at zero and a
## closed hull for the field motor, its spring arm and the pilot's jet pack.

func _box(at: Vector3, size: Vector3, yaw := .0) -> void:
	var shape := BoxShape3D.new()
	shape.size = size
	var col := CollisionShape3D.new()
	col.position = at
	col.rotation.y = yaw
	col.shape = shape
	add_child(col)


func _round(at: Vector3, radius: float, height: float) -> void:
	var shape := CylinderShape3D.new()
	shape.radius = radius
	shape.height = height
	var col := CollisionShape3D.new()
	col.position = at
	col.shape = shape
	add_child(col)


func fit(layer: int, cart: Vector3) -> void:
	name = "PressureDeck"
	collision_layer = layer
	collision_mask = 0
	_box(Vector3(0,-.186,0), Vector3(13.88,.372,15.22))
	_box(Vector3(0,2.72,-7.173), Vector3(13.86,5.78,.487))
	_box(Vector3(0,2.72,7.247), Vector3(13.86,5.78,.443))
	_box(Vector3(0,4.829,0), Vector3(13.86,1.717,15.24))
	for s: float in [-1.,1.]:
		_box(Vector3(s*6.642,2.602,0), Vector3(.552,5.573,15.24))
		_box(Vector3(s*1.367,1.386,6.896), Vector3(.751,2.794,.393))
		_box(Vector3(s*4.248,.529,6.339), Vector3(2.74,1.058,.841))
		_round(Vector3(s*2.575,.518,4.077), .472, 1.036)
		for z: float in [-.881,2.092,5.064]:
			_round(Vector3(s*2.469,3.319,z), .301, 1.592)
	# Counter face matches the ticket reader, the clerk stands on a real
	# raised tread, and the two canopy posts also shorten the spring arm.
	_box(Vector3(0,.398,-3.69), Vector3(3.067,.796,.821))
	_box(Vector3(0,.064,-4.467), Vector3(2.67,.128,1.029))
	_box(Vector3(0,.133,-4.368), Vector3(2.209,.266,.742))
	_box(Vector3(0,2.135,-3.78), Vector3(3.419,.547,1.646))
	_box(Vector3(0,3.573,-3.45), Vector3(2.236,2.244,1.536))
	_round(Vector3(.289,.843,-4.25), .306, 1.367)
	for s: float in [-1.,1.]:
		_box(Vector3(s*1.196,.372,-4.399), Vector3(.448,.744,.838))
		_round(Vector3(s*1.303,1.317,-3.903), .082, 1.273)
	# The return camera passes over the scale pan. Bound the narrower
	# crossbar separately so the empty space above the pan stays clear.
	_box(Vector3(-1.034,.925,-3.566), Vector3(.644,.31,.292))
	_box(Vector3(-1.034,1.198,-3.566), Vector3(.534,.283,.106))
	_box(Vector3(.852,.975,-3.599), Vector3(.472,.446,.354), -.179)
	# Lounge and work bays. Leave an open promenade at both ends.
	_box(Vector3(4.582,.279,.774), Vector3(1.582,.558,.69))
	for s: float in [-1.,1.]:
		_box(Vector3(4.582,.366,.774+.824*s), Vector3(1.921,.732,.591))
		_round(Vector3(4.43,.783,.774+.601*s), .289, 1.021)
	_round(Vector3(4.582,2.97,.774), .299, 2.196)
	_box(Vector3(-4.626,.466,-.935), Vector3(1.718,.932,1.681))
	_box(Vector3(-4.626,1.013,-2.051), Vector3(1.602,2.026,.823))
	_round(Vector3(-4.626,.804,-.842), .31, 1.409)
	_box(Vector3(-6.153,1.336,2.845), Vector3(.716,2.672,2.234))
	_round(Vector3(5.46,1.04,-3.75), .86, 2.08)
	_box(cart+Vector3.UP*.545, Vector3(1.24,1.09,.76), .11*signf(cart.x))
