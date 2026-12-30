# SPDX-License-Identifier: GPL-3.0-or-later
extends Node3D
## From Ors’s lost property drawer. Origin on the counter, latch towards +Z.
const Punch = preload("../bazaar_stamp/keepsake.gd")
const FOCUS := Vector3(0, .045, 0)
static var _open: ArrayMesh


func _init() -> void:
	name = "OrsGlassesCase"
	if not _open:
		_open = Saddler.new().make()
	var piece := MeshInstance3D.new()
	piece.name = "ShellAndCuff"
	piece.mesh = _open
	piece.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	piece.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
	add_child(piece)


# Rook's bench works in millimetres. Both halves are drawn looking into the
# case, with the lip at local z = 0 and the outside of the shell behind it.
class Saddler extends Punch:
	const HINGE := Vector3(0, 21, -23)
	const HIDE := Color("562a24")
	const EDGE := Color("934d30")
	const RUB := Color("ca8651")
	const WELT := Color("371b1c")
	const FLAX := Color("e3b67d")
	const VELVET := Color("562835")
	const LINEN := Color("fff0ce")
	const BLUE := Color("568499")
	const CORD := Color("204657")

	func make() -> ArrayMesh:
		_brass = Color("c68a42")
		_edge = Color("ffda8b")
		_casting = Color("784128")
		_paint.begin(Mesh.PRIMITIVE_TRIANGLES)
		_metal.begin(Mesh.PRIMITIVE_TRIANGLES)

		_frame = Transform3D(Basis(Vector3.RIGHT, Vector3.FORWARD, Vector3.UP), Vector3(0, 20, 11.5))
		_shell(20., 13.)
		_frame = Transform3D(Basis(Vector3.RIGHT, -.21), HINGE).translated_local(Vector3.UP * 34.5)
		_shell(16.5, 9.)
		_cuff()
		_keeper()
		_frame = Transform3D.IDENTITY
		_fittings()

		var mesh := ArrayMesh.new()
		for pen: SurfaceTool in [_paint, _metal]:
			pen.set_material(Punch._finish(pen == _metal))
			pen.index()
			pen.commit(mesh)
		return mesh

	# Concentric quarter-circles keep the rolled edge and the inset lining
	# parallel even round the tight ends of the case.
	func _outline(inset: float, z: float) -> PackedVector3Array:
		var rim := PackedVector3Array()
		for q in 4:
			var centre := Vector3(94 if q == 0 or q == 3 else -94, 8.5 if q < 2 else -8.5, z)
			for i in 6:
				var a := (q + i / 5.) * PI * .5
				rim.append(centre + Vector3(cos(a), sin(a), 0) * (26. - inset))
		return rim

	func _shell(depth: float, recess: float) -> void:
		# From the flat foot across the burnished shoulder, over the welt and
		# back down into the wine-coloured bed. The lid is shallower.
		var prev := _outline(21., -depth)
		var foot := Vector3(0, 0, -depth)
		for i in prev.size():
			_tri(_paint, foot, prev[i], prev[i-1], WELT)
		for row: Array in [[14., -depth + .62, WELT], [8., -depth + 2.3, Color("47211e")],
				[3., -depth * .72, HIDE], [.8, -depth * .52, Color("693226")],
				[0., -5., HIDE], [0., -2.6, EDGE], [.6, -1.1, WELT],
				[1.8, -.15, RUB], [3., 0., EDGE], [5., 0., HIDE],
				[6.2, -.95, WELT], [7.5, -3., Color("84404a")],
				[9., -recess + 2., VELVET], [13., -recess, Color("391925")]]:
			var rim := _outline(row[0], row[1])
			for i in rim.size():
				var dye: Color = row[2]
				if dye == EDGE and i in [2, 3, 8, 16, 19, 20, 21]:
					dye = RUB
				_quad(_paint, prev[i-1], prev[i], rim[i], rim[i-1], dye)
			prev = rim
		var floor_at := Vector3(0, 0, -recess)
		for i in prev.size():
			_tri(_paint, floor_at, prev[i-1], prev[i], VELVET)
		var seam := _outline(4., .18)
		for i in seam.size():
			_stitches(seam[i-1], seam[i], FLAX, 1.)

	func _stitches(a: Vector3, b: Vector3, tint: Color, width: float) -> void:
		var count := maxi(1, roundi(a.distance_to(b) / 6.5))
		var step := (b - a) / count
		for i in count:
			_stripe(_paint, a + step * (i + .14), a + step * (i + .78), width, tint)

	# Cut the pinstripes into the same surface as the linen. The two halves
	# of the centre stripe stop at the slit, exposing the dark felt below.
	func _cuff() -> void:
		var flip := Vector3(-1, 1, 1)
		var prev := Vector3(96, -24, -3)
		var roll := Vector3(1, 0, -6)
		var hem := Color("b18c68")
		for row: Array in [[-22., hem], [-19., LINEN], [-17., BLUE], [-16., LINEN],
				[-15., BLUE], [-10., LINEN], [-8., BLUE], [-7., LINEN], [-6., BLUE],
				[-1.8, LINEN], [1.8, LINEN], [6., LINEN], [7., BLUE], [8., LINEN],
				[10., BLUE], [15., LINEN], [16., BLUE], [17., LINEN], [19., BLUE],
				[22., LINEN], [24., hem]]:
			var y: float = row[0]
			var fold := maxf(0., absf(y) - 12.)
			var p := Vector3(108. - fold, y, -5. + fold / 6.)
			if prev.y < 0. and y > 0.:
				_quad(_paint, prev*flip, Vector3(66,-1.8,-5), Vector3(66,1.8,-5), p*flip, LINEN)
				_quad(_paint, Vector3(92,-1.8,-5), prev, p, Vector3(92,1.8,-5), LINEN)
			else:
				_quad(_paint, prev*flip, prev, p, p*flip, row[1])
			_quad(_paint, prev+roll, p+roll, p, prev, hem)
			_quad(_paint, prev*flip, p*flip, (p+roll)*flip, (prev+roll)*flip, hem)
			prev = p
		var saved := _frame
		for i in 2:
			_frame = saved * Transform3D(Basis(Vector3.BACK, i*PI), Vector3.ZERO)
			var corner := Vector3(96,24,-3)
			var tuck := Vector3(96,25,-9)
			_quad(_paint, corner*flip, corner, tuck, tuck*flip, hem)
			_tri(_paint, corner, corner+roll, tuck, hem)
			_tri(_paint, corner*flip, tuck*flip, (corner+roll)*flip, hem)
			var a := Vector3(95,20.5,-3.36)
			var b := Vector3(104,11.5,-4.78)
			_stitches(a*flip, a, CORD, .85)
			_stitches(a, b, CORD, .85)
			_stitches(b, Vector3(104,-11.5,-4.78), CORD, .85)
		_frame = saved.translated_local(Vector3(79, 0, -5))
		_buttonhole()
		_frame = saved.translated_local(Vector3(-82, 0, -5))
		_button()
		_frame = saved

	func _buttonhole() -> void:
		var saved := _frame
		for i in 2:
			_frame = saved * Transform3D(Basis(Vector3.BACK, i*PI), Vector3.ZERO)
			# The bound edge turns down into the cut. Short, slanted stitches
			# wrap each lip and a bar tack closes each end.
			_quad(_paint, Vector3(-13,1.8,-4), Vector3(13,1.8,-4),
					Vector3(13,1.8,.7), Vector3(-13,1.8,.7), INK)
			_quad(_paint, Vector3(-13,1.8,.7), Vector3(13,1.8,.7),
					Vector3(13,4.8,.15), Vector3(-13,4.8,.15), CORD)
			_quad(_paint, Vector3(13,1.8,-4), Vector3(13,-1.8,-4),
					Vector3(13,-1.8,.7), Vector3(13,1.8,.7), INK)
			for x in range(-12, 13, 2):
				_stripe(_paint, Vector3(x,1.8,.91), Vector3(x+.6,4.65,.39), .85, BLUE)
			_stripe(_paint, Vector3(13.7,-5,.86), Vector3(13.7,5,.86), 3.1, CORD)
			_stripe(_paint, Vector3(14.2,-4.7,1.1), Vector3(14.2,4.7,1.1), .85, BLUE)
		_frame = saved

	func _disc(at: Vector3, radius: float, dye: Color, sides: int) -> void:
		var last := at + Vector3.RIGHT * radius
		for i in range(1, sides + 1):
			var a := TAU * i / sides
			var p := at + Vector3(cos(a), sin(a), 0) * radius
			_tri(_paint, at, last, p, dye)
			last = p

	func _button() -> void:
		_pin(Vector3(0,0,-.3), Vector3(0,0,2), 9., Color("c99161"), 20)
		var cap := Vector3(0,0,2.15)
		_ring(_paint, cap, Vector2(9,9), 2., IVORY, 20)
		_disc(cap, 7., Color("edd3a6"), 20)
		for x: float in [-2.5, 2.5]:
			for y: float in [-2.5, 2.5]:
				_disc(Vector3(x,y,2.4), 1.55, INK, 8)
			var z := 2.7 + x * .03
			_stripe(_paint, Vector3(x,-2.5,z), Vector3(-x,2.5,z), 1.3, CORD)

	func _keeper() -> void:
		_cast([-10,30, -8,28, 8,28, 10,30, 10,34, 8,36, -8,36, -10,34],
				-.8, 1.6, .5, _brass)
		_stripe(_paint, Vector3(-5,32,1), Vector3(5,32,1), 2.6, WELT)

	func _fittings() -> void:
		# The soft spine bridges the gap behind both knuckles.
		_quad(_paint, Vector3(-91,17,-22), Vector3(91,17,-22),
				Vector3(91,23,-26.5), Vector3(-91,23,-26.5), WELT)
		for x: float in [-66., 66.]:
			var axis := HINGE + Vector3.RIGHT * x
			_pin(axis - Vector3.RIGHT*16, axis + Vector3.RIGHT*16, 1.8, _casting)
			for i in range(-1, 2):
				var knuckle := axis + Vector3.RIGHT * (10*i)
				_pin(knuckle - Vector3.RIGHT*4.6, knuckle + Vector3.RIGHT*4.6,
						3., _brass if i != 0 else _edge)
		_cast([-15,11, -12,8, 12,8, 15,11, 15,16, 12,19, -12,19, -15,16],
				45.65, 2., .65, _brass)
		_screw(Vector3(-10,13.5,47.55), 1.9, .38)
		_screw(Vector3(10,13.5,47.55), 1.9, -.7)
		_cast([-6,13, -4,11, 4,11, 6,13, 6,19, 4,21, -4,21, -6,19],
				48.35, 1., .45, _edge)
		_stripe(_metal, Vector3(-4,16,49.55), Vector3(4,16,49.55), 1.4, _casting)

		# Exposed grain on the front shoulder, along the actual slope of the hide.
		_frame = Transform3D(Basis(Vector3.RIGHT, atan(.8/5.4)), Vector3(0,9.6,45.2))
		_face(_paint, _path([-94,1, -80,1.7, -77,.8, -59,3, -75,2.6, -83,4, -94,3]), .21, EDGE)
		_face(_paint, _path([-90,1.8, -75,2.2, -84,3.2]), .37, RUB)
		_face(_paint, _path([42,4, 55,1, 61,1, 57,2.3]), .21, EDGE)
