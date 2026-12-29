# SPDX-License-Identifier: GPL-3.0-or-later
extends RefCounted
## A small cast shoe in the paving. The two swept wings pick up the tern
## from the arrival court. Read the same pictogram as the walking chart
## from the fork, with the top of the drawing facing the outgoing street.
const K = preload("../nearshore_arch/joinery.gd")
const Icons = preload("../bridge_symbols.gd")
const Crossings = preload("crossings.gd")
const SIDES := 16
const WELL := .768
const FACE := .018
const INK := .028
const UNIT := .055
const HALF_STROKE := 1.075
const CREAM := Color("fff3cf")
const BLUE := Color("103d41")
const SUN := Color("efb550")
const METAL := Color("c68a46")
const RIM := {
	"portal": Color("27516a"), "reception": Color("9f412c"),
	"academy": Color("096878"), "college": Color("096878"),
	"clinic": Color("176451"), "capsules": Color("176451"),
	"quay": Color("285073"), "yard": Color("914326"), "residence": Color("864439")
}
var sheet := K.Sheet.new()
var _frame: Transform3D
var _radius: float


func stamp(mark: Crossings.Inlay) -> void:
	_frame = mark.pose
	_radius = mark.radius
	_bezel(RIM[mark.destination])
	_symbol(mark.symbol)


func _vertex(p: Vector2, level: float, tone: Color, finish: int, normal := Vector3.UP) -> int:
	var index := sheet.vertices.size()
	var point := _frame * Vector3(p.x * _radius, level, p.y * _radius)
	sheet.vertices.append(point)
	sheet.normals.append(_frame.basis * normal)
	sheet.pigments.append(tone)
	# One common grain plane across the enamel, including stroke crossings.
	sheet.grain.append(Vector2(point.x, point.z) * .77)
	sheet.codes.append(Vector2(finish, .14))
	return index


func _tri(a: int, b: int, c: int) -> void:
	var first := sheet.vertices[b] - sheet.vertices[a]
	var second := sheet.vertices[c] - sheet.vertices[a]
	var clockwise := first.cross(second).y < 0.
	sheet.indices.append(a)
	sheet.indices.append(b if clockwise else c)
	sheet.indices.append(c if clockwise else b)


func _quad(a: Vector2, b: Vector2, c: Vector2, d: Vector2, dye: Color, trade: int) -> void:
	var i := _vertex(a, FACE, dye, trade)
	_vertex(b, FACE, dye, trade)
	_vertex(c, FACE, dye, trade)
	_vertex(d, FACE, dye, trade)
	_tri(i, i + 1, i + 2)
	_tri(i, i + 2, i + 3)


# All the face colours meet edge to edge, including the two amber wings.
# Only the dark pictogram stands proud. The bevel sinks into the
# actual stone or board surface, whose top lies at +.007 to +.0085.
func _bezel(dye: Color) -> void:
	var centre := _vertex(Vector2.ZERO, FACE, CREAM, K.TILE)
	var rays := PackedVector2Array()
	var rim := PackedVector2Array()
	for i in SIDES:
		var a := i * TAU / SIDES
		var radial := Vector2(sin(a), -cos(a))
		rays.append(radial * WELL)
		var outside := radial
		match i:
			0: outside = Vector2(0., -Crossings.POINT)
			1, 15: outside = Vector2(.51 * signf(radial.x), -1.29)
			2, 14: outside = Vector2(.967 * signf(radial.x), -.827)
		rim.append(outside * .936)
		_vertex(rays[i], FACE, CREAM, K.TILE)
	var brass := sheet.vertices.size()
	for i in SIDES:
		var ray := rim[i].normalized()
		var n := Vector3(ray.x * .53, 1., ray.y * .53).normalized()
		_vertex(rim[i] / .936, .002, BLUE, K.METAL, n)
		_vertex(rim[i], FACE, METAL, K.METAL, n)
	for i in SIDES:
		var j := (i + 1) % SIDES
		_tri(centre, centre + 1 + i, centre + 1 + j)
		var a := brass + 2 * i
		var b := brass + 2 * j
		_tri(a, b, b + 1)
		_tri(a, b + 1, a + 1)
		if i in [14, 15, 0, 1]:
			var tail_a := rays[i].lerp(rim[i], .41)
			var tail_b := rays[j].lerp(rim[j], .41)
			var head_a := rays[i].lerp(rim[i], .82)
			var head_b := rays[j].lerp(rim[j], .82)
			_quad(rays[i], rays[j], tail_b, tail_a, dye, K.ENAMEL)
			_quad(tail_a, tail_b, head_b, head_a, SUN, K.LIT)
			_quad(head_a, head_b, rim[j], rim[i], BLUE, K.ENAMEL)
		else:
			_quad(rays[i], rays[j], rim[j], rim[i], dye, K.ENAMEL)


# Bridge line art uses a 24-unit canvas and circular strokes. Thicken the
# ink just enough to survive the shallow viewing angle on the street.
func _symbol(key: String) -> void:
	for row: Array in Icons.STROKES.get(key, []):
		var points := PackedVector2Array()
		for i in range(0, row.size(), 2):
			points.append(Vector2(row[i], row[i + 1]))
		var closed := points[0] == points[-1]
		if closed:
			points.resize(points.size() - 1)
		_stroke(points, closed)
	for arc: Array in Icons.ARCS.get(key, []):
		var points := PackedVector2Array()
		var centre := Vector2(arc[0], arc[1])
		var full := is_equal_approx(float(arc[4]) - float(arc[3]), 360.)
		var count := 16 if arc[2] > 5. else 10
		for i in count + int(not full):
			var angle := deg_to_rad(lerpf(arc[3], arc[4], float(i) / count))
			points.append(centre + Vector2.from_angle(angle) * float(arc[2]))
		_stroke(points, full)


# One indexed ribbon with shared mitres. Open strokes have square cuts;
# close loops on their first pair of indices, with no doubled join.
func _stroke(points: PackedVector2Array, closed: bool) -> void:
	var count := points.size()
	var start := sheet.vertices.size()
	for i in count:
		var before := points[i - 1].direction_to(points[i])
		var after := points[i].direction_to(points[(i + 1) % count])
		if not closed and i == 0:
			before = after
		if not closed and i == count - 1:
			after = before
		var tangent := (before + after).normalized()
		var side := tangent.orthogonal() * (HALF_STROKE / maxf(.65, tangent.dot(after)))
		var p := points[i] - Vector2(12., 12.)
		_vertex((p + side) * UNIT, INK, BLUE, K.TILE)
		_vertex((p - side) * UNIT, INK, BLUE, K.TILE)
	var spans := count if closed else count - 1
	for i in spans:
		var a := start + i * 2
		var b := start + ((i + 1) % count) * 2
		_tri(a, a + 1, b)
		_tri(b, a + 1, b + 1)
