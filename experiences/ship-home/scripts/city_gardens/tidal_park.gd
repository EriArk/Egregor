# SPDX-License-Identifier: GPL-3.0-or-later
extends "plantings.gd"
## The public terrace is one walkable grade. Paths are inlays on the same
## footing. The two raised beds and tree boles alone have upright contacts.
const Green = preload("green.gd")
const Survey = preload("survey.gd")
const RUN := Color("b85a42")
const TREAD := Color("dbbb89")
const SHALE := Color("41535a")
const INLAY := Color("8ce2c3")
const LEVEL := Green.LEVEL

func _init(layer: int) -> void:
	super(layer, "TidalPark")

func crowns(first: int, count: int) -> void:
	for i in range(first, mini(first + count, Green.SPECIMENS.size())):
		var row: Array = Green.SPECIMENS[i]
		tree(Survey.point(row[0], LEVEL), row[1], row[2], .63 + i * 2.4)

func beds() -> void:
	for i in Green.BEDS.size():
		_crescent(Green.BEDS[i], i)

func drifts() -> void:
	# Soft drifts and the flush surface are not flight obstacles. Keep their
	# geometry out of the individually sealed tree and masonry bounds.
	for i in range(1, Green.SPECIMENS.size()):
		var row: Array = Green.SPECIMENS[i]
		var p: Vector2 = row[0]
		var side := Vector2.from_angle(i * 2.4)
		for j in 2:
			var q := p + side.rotated(1.55 * j) * (1.31 + .39 * j)
			if Green.LOT.grow(-1.).has_point(q) and Green.clear(q, Green.avenue(), .82):
				drift(Survey.point(q, LEVEL), .75 * i, PEARL if i % 2 else STRAW, .8)

func pavement() -> void:
	_lawn()
	_walk()
	_track()

# A low floor with an uninterrupted collision surface. The lawn's cut runs
# across the entire site. Vertex shade remains visible below the far trees
# when grass density, distance and hardware shadows are reduced.
func _lawn() -> void:
	var lot := Green.LOT
	k.place()
	k.use(K.FRAME)
	var centre := Survey.point(lot.get_center(), LEVEL)
	k.solid(centre - UP * .23, Vector3(lot.size.x, .46, lot.size.y))
	k.box(centre - UP * .26, Vector3(lot.size.x, .48, lot.size.y), SHALE, K.STONE)
	var data := k.sheet
	var first := data.vertices.size()
	var nx := ceili(lot.size.x / 1.35)
	var nz := ceili(lot.size.y / 1.35)
	for z in nz + 1:
		for x in nx + 1:
			var p := lot.position + lot.size * Vector2(float(x) / nx, float(z) / nz)
			var stripe := .44 + .13 * cos(.97 * p.x + .58 * p.y) + .11 * sin(.25 * p.y)
			var pigment := Color("388155").lerp(Color("96c551"), stripe)
			var shade := 0.
			for plant: Array in Green.SPECIMENS:
				var radius := float(plant[1]) * (.24 if plant[2] == "spire" else .49)
				var d := p.distance_to(plant[0])
				shade = maxf(shade, 1. - smoothstep(.21, radius, d))
			pigment = pigment.lerp(Color("154f47"), shade * .82)
			data.vertices.append(Survey.point(p, LEVEL))
			data.normals.append(UP)
			data.pigments.append(pigment)
			data.grain.append(p * .49)
			data.codes.append(Vector2(K.LEAF, .0))
			if x < nx and z < nz:
				var a := first + z * (nx + 1) + x
				var b := a + nx + 1
				data.indices.append_array(PackedInt32Array([a, a + 1, b, b, a + 1, b + 1]))

func _inlay(area: Rect2, height: float, dye: Color, finish: int) -> void:
	var o := Survey.point(area.position, LEVEL + height)
	var x := X * area.size.x
	var z := Z * area.size.y
	k.face(o, o + z, o + x + z, o + x, dye, finish)

func _walk() -> void:
	k.place()
	var avenue := Green.avenue()
	# The lift disk and its lever belong to Transit. Leave the last four
	# metres as a quiet, level landing without luminous seams or furniture.
	var landing := Rect2(avenue.position.x, Green.STOP.y - 2., avenue.size.x, 4.)
	avenue.end = Vector2(avenue.end.x, landing.position.y)
	k.use(K.FRAME)
	_inlay(landing, .006, PEARL, K.TILE)
	var west := Green.ENTRY
	var east := west
	west.end = Vector2(avenue.position.x, west.end.y)
	east = Rect2(avenue.end.x, east.position.y, east.end.x - avenue.end.x, east.size.y)
	for path: Rect2 in [avenue, west, east, Green.RETURN]:
		var along_z := path == avenue
		var direction := Vector2.DOWN if along_z else Vector2.RIGHT
		var cross := direction.orthogonal().abs()
		var width := path.size.dot(cross)
		var length := path.size.dot(direction)
		var steps := ceili(length / 1.28)
		k.use(K.FRAME)
		_inlay(path, .006, JADE, K.ENAMEL)
		for i in steps:
			var a := path.position + direction * (length * i / steps + .009)
			var size := direction * (length / steps - .018)
			var top := TREAD.lerp(PEARL, .075 * (i % 3))
			_inlay(Rect2(a + cross * .21, size + cross * (width - .42)), .012, top, K.TILE)
			k.use(K.CARVING)
			for edge: float in [.071, width - .129]:
				var band := Rect2(a + cross * edge, size + cross * .058)
				_inlay(band, .014, BRONZE if i % 4 else INLAY, K.METAL if i % 4 else K.LIT)
			k.use(K.FRAME)

func _arc(a: float, b: float, inside: Vector2, outside: Vector2, y: float, dye: Color, finish: int) -> void:
	var u := Vector2.from_angle(a)
	var v := Vector2.from_angle(b)
	k.face(Survey.point(u * inside, y), Survey.point(v * inside, y),
		Survey.point(v * outside, y), Survey.point(u * outside, y), dye, finish)

func _track() -> void:
	k.place(Survey.point(Green.HUB, LEVEL))
	var inner := Green.AXES - Vector2.ONE * Green.HALF_TRACK
	var outer := Green.AXES + Vector2.ONE * Green.HALF_TRACK
	for i in 64:
		var a := i * TAU / 64.
		var b := (i + 1) * TAU / 64.
		k.use(K.FRAME)
		_arc(a, b, inner, outer, .022, RUN.lightened(.013 * (i % 4)), K.TILE)
		_arc(a, b, inner, inner + Vector2.ONE * .097, .027, PEARL, K.TILE)
		_arc(a, b, outer - Vector2.ONE * .11, outer, .027, JADE, K.ENAMEL)
		k.use(K.CARVING)
		_arc(a, a + .048, Green.AXES, Green.AXES + Vector2.ONE * .075, .028, PEARL, K.TILE)
		if i % 8 == 0:
			_arc(a, a + .012, inner + Vector2.ONE * .16, outer - Vector2.ONE * .19, .029, PEARL, K.TILE)
			_arc(a + .019, a + .035, inner + Vector2.ONE * .16, inner + Vector2.ONE * .55, .029, INLAY, K.LIT)
	k.place()

func _curb(a: float, b: float, radius: float, bottom: float, top: float, dye: Color, finish: int) -> void:
	var h := UP * (top - bottom)
	var left := ray(a) * radius + UP * bottom
	var right := ray(b) * radius + UP * bottom
	k.face(left, left + h, right + h, right, dye, finish)

func _crescent(arc: Array, index: int) -> void:
	k.place(Survey.point(Green.HUB, LEVEL))
	var start: float = arc[0]
	var end: float = arc[1]
	var pitch := (end - start) / 12.
	for j in 12:
		var a := start + pitch * j
		var b := a + pitch
		k.use(K.FRAME)
		_curb(a, b, Green.RIM, -.036, .385, JADE, K.ENAMEL)
		_curb(b, a, 4.1, -.036, .385, PEARL, K.STONE)
		_arc(a, b, Vector2.ONE * 4.10, Vector2.ONE * 4.27, .385, PEARL, K.STONE)
		_arc(a, b, Vector2.ONE * 4.27, Vector2.ONE * 5.84, .324, Color("425a32"), K.LEAF)
		_arc(a, b, Vector2.ONE * 5.84, Vector2.ONE * Green.RIM, .385, BRONZE, K.METAL)
		_curb(a, b, 4.27, .32, .385, SHALE, K.STONE)
		_curb(b, a, 5.84, .32, .385, SHALE, K.STONE)
		k.use(K.CARVING)
		_arc(a + .002, b - .002, Vector2.ONE * 5.91, Vector2.ONE * 6.34, .398, K.HONEY, K.WOOD)
		_curb(a + .02, b - .02, Green.RIM + .007, .244, .279, INLAY if j % 3 == 1 else BRONZE, K.LIT if j % 3 == 1 else K.METAL)
		if j % 2 == 0:
			var yaw := a + pitch
			k.solid(ray(yaw) * 5.205 + UP * .17, Vector3(2.34, .432, 1.87), Basis(UP, -yaw))
		var position := ray((a + b) * .5) * (4.98 + .19 * sin(j * 1.73)) + UP * .321
		var green := PINE.lerp(FERN, .34 + .24 * sin(j * .67))
		lobe(position + UP * .195, Vector3(.51,.36,.48), green, a, 6)
		k.use(K.INSIDE)
		fan(position + UP * .38, .39, green, b, 5)
		var stalk := position - ray(a) * .32
		spike(stalk, .94 + .23 * sin(j * .61), a, Color("b49bfa") if index else STRAW)
		flower(position + ray(b) * .39 + UP * .12, .94, "clinic" if index else "reception", b, j % 3 == 0)
	for angle: float in [start, end]:
		var p := ray(angle) * 4.1 - UP * .036
		var q := ray(angle) * Green.RIM - UP * .036
		k.use(K.FRAME)
		k.face(p, q, q + UP * .421, p + UP * .421, PEARL, K.STONE)
	k.seal()
	k.place()
