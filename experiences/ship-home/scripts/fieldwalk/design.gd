# SPDX-License-Identifier: GPL-3.0-or-later
extends RefCounted
## Orchard field walk. Both banks of the mitred strip are in island space.
## The caller owns the walkable surface and the two continuous rail guards.
const Cut = preload("../folds/metalwork.gd")
const Wharf = preload("../pier03/wharf/wharf.gd")
const Coat = preload("../frontier_art/rainproof.gdshader")
const UP := Vector3.UP
const DEPTH := .108
const RIM := .068
const PITCH := .36
const RAIL_TOP := 1.04
const GRIP := .044

# Pier 03 cedar, with the darker teal and bronze of the Wayfarer engine case.
const CEDAR := [
	Color("b3714c"), Color("bc7b50"), Color("b7774f"), Color("ab6945"),
	Color("b66e48"), Color("b3714c"), Color("ba784e"), Color("ab6742"),
	Color("b7774f"), Color("bc7b50"), Color("b3714c"), Color("a26141"),
	Color("b66e48")
]
const LOG := Color("74412b")
const JADE := Color("2b6a64")
const TEAL := Color("1c5657")
const BRONZE := Color("986540")
const BRASS := Color("d99a4e")
const IVORY := Color("e9ddba")
const HEMP := Color("c59462")
const AMBER := Color("ffbb60")
enum { WOOD, ALLOY, ENAMEL, CLOTH, OPAL = 14 }


# Two ends, stations, spans and boards: 4 + 220*(S+1) + 178*S + 6*B triangles.
static func build(parent: Node3D, left: PackedVector3Array, right: PackedVector3Array, sea: float) -> void:
	var last := left.size() - 1
	if last < 1 or right.size() != left.size():
		return
	var m := Cut.new()
	var board := 0
	for i in range(last + 1):
		var a := left[i]
		var b := right[i]
		var across := a.direction_to(b)
		var marker := i == 0 or i == last or (i % 5 == 0 and last - i >= 3)
		_station(m, a, b, across, sea, marker)
		if i == last:
			break
		var c := left[i + 1]
		var d := right[i + 1]
		var length := ((c - a + d - b) * .5).length()
		var count := maxi(1, roundi(length / PITCH))
		_deck(m, a, b, c, d, count, board)
		board += count
		var next := c.direction_to(d)
		_side(m, a, c, across, next)
		_side(m, b, d, -across, -next)
	var down := UP * DEPTH
	_wood(m, left[0], right[0], right[0] - down, left[0] - down, LOG)
	_wood(m, right[last], left[last], left[last] - down, right[last] - down, LOG)

	var paint := ShaderMaterial.new()
	paint.shader = Coat
	if ResourceLoader.exists(Wharf.ASSETS + "grain.res"):
		paint.set_shader_parameter("grain", Wharf._map("grain"))
	else:
		paint.set_shader_parameter("grain", preload("../field_noise.gd").texture())
	var walk := m.node(parent, "OrchardFieldwalk", paint)
	# Distance is measured to the whole strip's centre, also on Near (x0.5).
	walk.visibility_range_end = 240.
	walk.visibility_range_end_margin = 28.
	walk.visibility_range_fade_mode = GeometryInstance3D.VISIBILITY_RANGE_FADE_SELF


# Metalwork linearises vertex colours. Rainproof expects sRGB and a finish byte.
static func _ink(tint: Color, finish: int) -> Color:
	return Color(tint, finish / 255.).linear_to_srgb()


# Clockwise, grain along AB. Keep the wharf's metres-to-grain scale on bends.
static func _wood(m: Cut, a: Vector3, b: Vector3, c: Vector3, d: Vector3, tint: Color,
		offset := Vector2.ZERO) -> void:
	var i := m.points.size()
	var u := a.direction_to(b)
	var n := (d - a).cross(u).normalized()
	var v := u.cross(n)
	m.face(a, b, c, d, n, _ink(tint, WOOD))
	m.traits[i] = offset
	m.traits[i + 1] = offset + Vector2(a.distance_to(b) * .34, 0.)
	m.traits[i + 2] = offset + Vector2((c - a).dot(u) * .34, (c - a).dot(v) * .64)
	m.traits[i + 3] = offset + Vector2((d - a).dot(u) * .34, (d - a).dot(v) * .64)


static func _deck(m: Cut, a: Vector3, b: Vector3, c: Vector3, d: Vector3, count: int, first: int) -> void:
	var l0 := a.lerp(b, RIM)
	var r0 := b.lerp(a, RIM)
	var l1 := c.lerp(d, RIM)
	var r1 := d.lerp(c, RIM)
	var down := UP * DEPTH
	_wood(m, a, c, l1, l0, Color("98573a"))
	_wood(m, r0, r1, d, b, Color("98573a"))
	# Inner lips close the ends of the recessed seams.
	_wood(m, l0, l1, l1 - down, l0 - down, LOG)
	_wood(m, r1, r0, r0 - down, r1 - down, LOG)
	_wood(m, c, a, a - down, c - down, LOG)
	_wood(m, b, d, d - down, b - down, LOG)
	_wood(m, a - down, b - down, d - down, c - down, Color("623c2e"))

	# Only the V cuts sink below grade. At a mitre both boards end flush on
	# the supplied section, including at the open ends of the walk.
	var step := 1. / count
	var dl := (l1 - l0) * step * .032
	var dr := (r1 - r0) * step * .032
	for j in count:
		var k := first + j
		var dye: Color = CEDAR[k % CEDAR.size()]
		var uv := Vector2(fmod(k * .337, 1.), fmod(k * .619, 1.))
		var l := l0.lerp(l1, j * step)
		var r := r0.lerp(r1, j * step)
		var ll := l0.lerp(l1, (j + 1) * step)
		var rr := r0.lerp(r1, (j + 1) * step)
		var start := UP * (.0 if j == 0 else .008)
		var end := UP * (.0 if j == count - 1 else .008)
		_wood(m, r - start, l - start, l + dl, r + dr, dye.darkened(.29), uv)
		_wood(m, r + dr, l + dl, ll - dl, rr - dr, dye, uv)
		_wood(m, rr - dr, ll - dl, ll - end, rr - end, dye.darkened(.17), uv)


static func _beam(m: Cut, a: Vector3, b: Vector3, width: float, height: float, tint: Color) -> void:
	var axis := a.direction_to(b)
	var x := axis.cross(UP).normalized() * (.5 * width)
	var y := x.cross(axis).normalized() * (.5 * height)
	for sign_x: float in [-1., 1.]:
		var u := x * sign_x
		var v := y * sign_x
		_wood(m, a - u + v, b - u + v, b + u + v, a + u + v, tint)
		_wood(m, a + u + v, b + u + v, b + u - v, a + u - v, tint)
	_wood(m, a - x + y, a + x + y, a + x - y, a - x - y, tint)
	_wood(m, b + x + y, b - x + y, b - x - y, b + x - y, tint)


static func _station(m: Cut, a: Vector3, b: Vector3, across: Vector3, sea: float, marker: bool) -> void:
	var drop := UP * .36
	_beam(m, a + across * .04 - drop, b - across * .04 - drop, .29, .20, LOG)
	for edge: Vector3 in [a, b]:
		var inside := across if edge == a else -across
		var pile := edge + inside * .27
		var tide := Vector3(pile.x, sea + .22, pile.z)
		m.lathe(tide - UP * 1.05, tide, .163, .152, _ink(Color("464139"), ENAMEL), 6)
		m.lathe(tide, pile - drop, .152, .133, _ink(Color("79503a"), ENAMEL), 6)

		var p := edge + inside * .087
		var band := _ink(AMBER, OPAL) if marker else _ink(BRONZE, ALLOY)
		m.lathe(p - UP * .03, p + UP * .125, .086, .056, _ink(TEAL, ENAMEL), 6)
		m.lathe(p + UP * .125, p + UP * .49, .056, .052, _ink(JADE, ENAMEL), 6)
		m.lathe(p + UP * .49, p + UP * .56, .052, .052, band, 6)
		m.lathe(p + UP * .56, p + UP * .95, .052, .044, _ink(IVORY if marker else TEAL, ENAMEL), 6)
		var cap := _ink(BRASS, ALLOY) if marker else _ink(JADE, ENAMEL)
		m.lathe(p + UP * .926, p + UP * RAIL_TOP, .064, .072, cap, 8, 0., 0., true)


static func _side(m: Cut, a: Vector3, b: Vector3, inward: Vector3, next_inward: Vector3) -> void:
	var foot := a + inward * .27
	var toe := b + next_inward * .27
	var drop := UP * .185
	_beam(m, foot - drop, toe - drop, .171, .164, Color("633e31"))
	var reach := minf(.93, foot.distance_to(toe) * .34)
	var run := foot.direction_to(toe) * reach
	_beam(m, foot - UP * 1.23, foot + run - drop, .126, .14, LOG)
	_beam(m, toe - UP * 1.23, toe - run - drop, .126, .14, LOG)

	var p := a + inward * .087
	var q := b + next_inward * .087
	# Vertical profiles keep the crown at grade + 1.04 even on a slope.
	# Run the cedar grain along the grip, between the two cast sockets.
	var x := (q - p).cross(UP).normalized()
	var crown := UP * RAIL_TOP
	var prev := crown
	for i in range(1, 9):
		var angle := TAU * i / 8.
		var rim := crown + (x * sin(angle) + UP * (cos(angle) - 1.)) * GRIP
		_wood(m, p + prev, q + prev, q + rim, p + rim, Color("b7774f"), Vector2(0., i * .022))
		prev = rim
	var cord := UP * .525
	m.cable(p + cord, q + cord, .024 * p.distance_to(q), .016, _ink(HEMP, CLOTH), 0., 3)
