# SPDX-License-Identifier: GPL-3.0-or-later
extends "../armory_art/foundry.gd"
## The socket on a case touches the weapon. The other side of that socket
## belongs to the wearer's webbing, including when the weapon is drawn.
## Author the straps once in chest/hip metres, before the stance and gravity
## offsets. No changes to shared avatar meshes, sockets or worn item patterns.


func build(place: String, sockets: Transform3D, model: Node3D, size: float, partner: bool) -> ArrayMesh:
	palette(Color("315967"), "matte")
	var first: Vector3 = sockets * model.get_node("Mount").position
	if place == "back":
		var second: Vector3 = sockets * model.get_node("Mount2").position
		_yoke(first, second, size, partner)
	else:
		_belt(first, size, partner)
	return bake()


# Orient the broad face of the strap along the surface normal. A strap which
# turns into the garment instead needs its width parallel to the seam.
func _web(a: Vector3, b: Vector3, outside: Vector3, width: float, depth: float, tint: int) -> void:
	var span := b - a
	var length := span.length()
	if length < .002:
		return
	var along := span / length
	var across := outside.cross(along)
	if across.length_squared() < .001:
		across = axis(along).x
	else:
		across = across.normalized()
	frame = Transform3D(Basis(across, along.cross(across), along), (a + b) * .5)
	block(Vector3.ZERO, Vector3(width, depth, length + .005), tint, 0.)
	frame = Transform3D.IDENTITY


func _yoke(a: Vector3, b: Vector3, size: float, partner: bool) -> void:
	# Two flat leather loops turn into the shoulder and waist seams. Both
	# slots of paired equipment clasp the same harness.
	var top := Vector3(.073, .066, .102) * size
	var base := Vector3(-.048, -.080, .108) * size
	if not partner:
		_web(base, top, Vector3.BACK, .092, .024, LEATHER)
		_web(base + Vector3.BACK * .014, top + Vector3.BACK * .014, Vector3.BACK, .068, .011, PAINT)
		for sign_x: float in [-1., 1.]:
			var shoulder := Vector3(.091 * sign_x, .103, .086) * size
			var waist := Vector3(.095 * sign_x, -.089, .088) * size
			for pair: Array in [[top, shoulder], [base, waist]]:
				var to: Vector3 = pair[1]
				_web(pair[0], to, Vector3.BACK, .039, .015, LEATHER)
				var inward := Vector3(.074 * sign_x, to.y / size, .031) * size
				_web(to, inward, Vector3.UP, .030, .022, LEATHER)
				rod(to + Vector3.BACK * .005, to + Vector3.BACK * .010, .006, BRASS, 7)
	# The rigid slide spans both pads of the retained cradle. Short stocks,
	# long poles and mirror-image pairs have different contact spacing.
	var inset := Vector3.FORWARD * .009
	_web(a + inset, b + inset, Vector3.BACK, .038, .014, INK)
	_web(a, b, Vector3.BACK, .020, .005, LEATHER)
	var high := a if a.y > b.y else b
	var low := b if a.y > b.y else a
	for pair: Array in [[high, top], [low, base]]:
		var pad: Vector3 = pair[0]
		_web(pad + inset, pair[1], Vector3.BACK, .030, .015, GUN)
		rod(pad + inset * 1.6, pad + Vector3.BACK * .002, .018, BRASS, 9)


func _belt(pad: Vector3, size: float, partner: bool) -> void:
	var side := signf(pad.x)
	var edge := Vector3(.128 * side, .032, .006) * size
	var seam := Vector3(.066 * side, .032, .018) * size
	var outward := Vector3.RIGHT * side
	if not partner:
		var front := Vector3(.071 * side, .032, -.076) * size
		var aft := Vector3(.067 * side, .032, .089) * size
		_web(front, edge, outward, .041, .016, LEATHER)
		_web(edge, aft, outward, .041, .016, LEATHER)
		_web(seam, edge, Vector3.BACK, .036, .031, GUN)
	_web(edge, pad, Vector3.BACK, .031, .028, LEATHER)
	rod(pad - outward * .017, pad + outward * .002, .025, GUN, 9)
	rod(pad - outward * .008, pad - outward * .003, .026, BRASS, 9)
