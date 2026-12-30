# SPDX-License-Identifier: GPL-3.0-or-later
extends RefCounted
## Mount once on the tabletop after batch_static_props(). Millimetres here,
## metres in the mesh. +Z is the visitor. Only the left end belongs to us.
const K = preload("../nearshore_arch/joinery.gd")
const Pome = preload("../shore_orchard/pome_spray.gd")
const Garment = preload("../fitting_garment.gd")
const X := Vector3.RIGHT
const Y := Vector3.UP
const Z := Vector3.BACK
const JADE := Color("126466")
const DEEP := Color("143444")
const BRASS := Color("d99442")
const WINE := Color("873337")
const WALNUT := Color("59302b")
const SILVER := Color("cae1e5")
static var _samples := {}

var _sheet := K.Sheet.new()
var _far := PackedInt32Array()
var _detail := false


static func set_out(parent: Node3D, service: String) -> void:
	if service not in ["curios", "tailor", "tea", "office"] or parent.has_node("CounterGoods"):
		return
	if not _samples.has(service):
		_samples[service] = new()._build(service)
	var goods := MeshInstance3D.new()
	goods.name = "CounterGoods"
	goods.mesh = _samples[service]
	goods.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	goods.visibility_range_end = 24.
	goods.visibility_range_end_margin = 1.5
	parent.add_child(goods)


func _build(service: String) -> ArrayMesh:
	match service:
		"curios": _curios()
		"tailor": _tailor()
		"tea": _tea()
		"office": _office()
	return _finish_mesh()


func _finish_mesh() -> ArrayMesh:
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = _sheet.vertices
	arrays[Mesh.ARRAY_NORMAL] = _sheet.normals
	arrays[Mesh.ARRAY_COLOR] = _sheet.pigments
	arrays[Mesh.ARRAY_TEX_UV] = _sheet.grain
	arrays[Mesh.ARRAY_TEX_UV2] = _sheet.codes
	arrays[Mesh.ARRAY_INDEX] = _sheet.indices
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays, [], {.016: _far})
	mesh.surface_set_material(0, K.Finish.shared())
	return mesh


func _vertex(p: Vector3, normal: Vector3, dye: Color, trade: int) -> int:
	var index := _sheet.vertices.size()
	_sheet.vertices.append(p * .001)
	_sheet.normals.append(normal)
	_sheet.pigments.append(dye)
	_sheet.grain.append(Vector2(p.x + .42 * p.z, p.y - .81 * p.z) * .003)
	_sheet.codes.append(Vector2(trade, .38))
	return index


func _tri(dst: PackedInt32Array, a: int, b: int, c: int) -> void:
	dst.append(a)
	dst.append(c)
	dst.append(b)


func _face(a: Vector3, b: Vector3, c: Vector3, d: Vector3, dye: Color, trade := K.CLOTH) -> void:
	var n := (b - a).cross(c - a).normalized()
	var i := _vertex(a, n, dye, trade)
	_vertex(b, n, dye, trade)
	_vertex(c, n, dye, trade)
	_tri(_sheet.indices, i, i + 1, i + 2)
	if not _detail:
		_tri(_far, i, i + 1, i + 2)
	if c != d:
		_vertex(d, n, dye, trade)
		_tri(_sheet.indices, i, i + 2, i + 3)
		if not _detail:
			_tri(_far, i, i + 2, i + 3)


func _stroke(a: Vector3, b: Vector3, width: Vector3, dye: Color, trade := K.CLOTH) -> void:
	_face(a - width, a + width, b + width, b - width, dye, trade)


# Revolutions and bent tubes share their vertices with the distant silhouette.
# A zero radius contributes a single pole. Fine engraving has no distant indices.
func _join(low: int, high: int, count: int, foot := false, tip := false) -> void:
	_strip(_sheet.indices, low, high, count, foot, tip, 1)
	if not _detail:
		_strip(_far, low, high, count, foot, tip, 2 if count >= 8 else 1)


func _strip(dst: PackedInt32Array, low: int, high: int, count: int, foot: bool, tip: bool, step: int) -> void:
	for i in range(0, count, step):
		var j := (i + step) % count
		var a := low if foot else low + i
		var c := high if tip else high + j
		if not foot:
			_tri(dst, a, low + j, c)
		if not tip:
			_tri(dst, a, c, high + i)


# Cross section from the foot up and back down the inside. [radius, height, optional dye].
func _turn(o: Vector3, profile: Array, dye: Color, trade: int, count := 16, axis := Y) -> void:
	var basis := K.span(Vector3.ZERO, axis, X)
	var start := 0
	for i in profile.size():
		var row: Array = profile[i]
		var prev: Array = profile[maxi(i - 1, 0)]
		var next: Array = profile[mini(i + 1, profile.size() - 1)]
		var slope := (Vector2(row[0], row[1]) - Vector2(prev[0], prev[1])).normalized()
		slope += (Vector2(next[0], next[1]) - Vector2(row[0], row[1])).normalized()
		var colour: Color = row[2] if row.size() > 2 else dye
		var first := _sheet.vertices.size()
		var centre: Vector3 = o + axis * row[1]
		if row[0] == 0:
			_vertex(centre, -axis if i == 0 else axis, colour, trade)
		else:
			for j in count:
				var angle := TAU * j / count
				var ray := basis.y * cos(angle) + basis.z * sin(angle)
				var n := (ray * slope.y - axis * slope.x).normalized()
				_vertex(centre + ray * row[0], n, colour, trade)
		if i > 0:
			_join(start, first, count, prev[0] == 0, row[0] == 0)
		start = first


func _tube(path: Array, radii: Array, dye: Color, trade := K.METAL, count := 8) -> void:
	var across := K.span(path[0], path[1]).y
	for i in path.size():
		var before: Vector3 = path[maxi(i - 1, 0)]
		var after: Vector3 = path[mini(i + 1, path.size() - 1)]
		var axis := before.direction_to(after)
		across = across.slide(axis).normalized()
		var side := axis.cross(across)
		var start := _sheet.vertices.size()
		for j in count:
			var angle := TAU * j / count
			var ray := across * cos(angle) + side * sin(angle)
			_vertex(path[i] + ray * radii[mini(i, radii.size() - 1)], ray, dye, trade)
		if i > 0:
			_join(start - count, start, count)


func _loop(o: Vector3, u: Vector3, v: Vector3, radius: float, dye: Color, count := 16) -> void:
	var axis := u.cross(v).normalized()
	var first := _sheet.vertices.size()
	for i in count:
		var a := TAU * i / count
		var ray := u * cos(a) + v * sin(a)
		for j in 8:
			var b := TAU * j / 8.
			var n := ray.normalized() * cos(b) + axis * sin(b)
			_vertex(o + ray + n * radius, n, dye, K.METAL)
		var row := first + i * 8
		_strip(_sheet.indices, first + (i + 1) % count * 8, row, 8, false, false, 1)
		if not _detail and i % 2 == 0:
			_strip(_far, first + (i + 2) % count * 8, row, 8, false, false, 2)


# A convex end profile carried along a straight run, e.g. a coffer or a fold.
func _press(rim: Array, length: Vector3, dye: Color, trade: int, sides := []) -> void:
	for i in rim.size():
		var a: Vector3 = rim[i]
		var b: Vector3 = rim[(i + 1) % rim.size()]
		_face(a, b, b + length, a + length, dye if sides.is_empty() else sides[i], trade)
		if i > 0 and i < rim.size() - 1:
			_face(rim[0], b, a, a, dye, trade)
			_face(rim[0] + length, a + length, b + length, b + length, dye, trade)


func _curios() -> void:
	_coffer(Vector3(-1530, 0, -65))
	var dish := Vector3(-808, 0, 63)
	_turn(dish, [[78,0],[83,12],[137,30],[154,50,K.GOLD],[150,55,K.GLINT],[143,53,K.BONE],
		[132,43,K.BONE],[124,39],[89,27],[80,26,BRASS],[76,26,DEEP],[0,26,DEEP]], JADE, K.ENAMEL, 24)
	var bowl := dish + Vector3(-25, 26, 49)
	var along := Vector3(.54, .12, -.83).normalized()
	var across := along.cross(Y).normalized()
	var normal := across.cross(along)
	# The neck lies over the lip. The hollow bowl catches the light in the dish.
	var first := _vertex(bowl, normal, DEEP, K.METAL)
	for i in 16:
		var a := TAU * i / 16.
		var edge := across * (43 * cos(a)) - along * (63 * sin(a))
		_vertex(bowl + edge + normal * 19, (normal - edge * .011).normalized(), SILVER, K.METAL)
	_join(first, first + 1, 16, true)
	_turn(bowl + normal * 18, [[10,54],[12,70,K.GOLD],[8,88],[9,140],[16,199,K.GLINT],[14,209],[0,222]],
		SILVER, K.METAL, 10, along)
	_detail = true
	_loop(bowl + normal * 19, across * 43, along * 63, 3, K.MILK)
	_detail = false

	# Rook's compass reads the spoon itself in the inclined plane of the dial.
	var centre := Vector3(-1137, 164, -35)
	var right := X.rotated(Y, .31)
	var face := Vector3(0, .56, .83).normalized().rotated(Y, .31)
	var up := face.cross(right)
	_turn(Vector3(-1124, 0, 5), [[123,0],[123,14],[115,20,BRASS],[90,26],[81,55],[0,55]],
		WALNUT, K.WOOD)
	_turn(centre, [[0,-43,DEEP],[133,-43],[152,-26],[156,1,K.GLINT],[150,17],
		[143,21,K.GLINT],[131,18],[124,9,WALNUT]], BRASS, K.METAL, 32, face)
	_turn(centre, [[125,9],[119,9,K.BONE],[0,9,K.MILK]], DEEP, K.ENAMEL, 32, face)
	_turn(centre, [[16,143],[20,164],[0,164]], BRASS, K.METAL, 10, up)
	_loop(centre + up * 189, right * 33, up * 31, 8, K.GOLD)
	var pivot := centre + face * 11
	_detail = true
	for i in 32:
		var ray := right.rotated(face, TAU * i / 32.)
		var edge := face.cross(ray)
		_stroke(pivot + ray * (95 if i % 4 == 0 else 105), pivot + ray * 115, edge * 2.6, DEEP)
		if i % 4 == 0:
			var point := pivot + ray * (95 if i % 8 == 0 else 64)
			_face(pivot, pivot - edge * 12, point, point, JADE)
			_face(pivot, point, pivot + edge * 12, pivot + edge * 12, BRASS)
	_detail = false
	var aim := (bowl - pivot).slide(face).normalized()
	var wing := face.cross(aim) * 21
	var hub := pivot + face * 7
	_face(hub - wing, hub + aim * 117, hub + wing, hub + wing, Color("dc3421"), K.ENAMEL)
	_face(hub + wing, hub - aim * 88, hub - wing, hub - wing, DEEP, K.ENAMEL)
	_turn(hub, [[17,0],[15,9],[0,13,K.GLINT]], K.GOLD, K.METAL, 10, face)


func _coffer(o: Vector3) -> void:
	var rim: Array[Vector3] = []
	for p in [[107,0],[115,17],[115,124],[103,160],[64,193],[0,204],
			[-64,193],[-103,160],[-115,124],[-115,17],[-107,0]]:
		rim.append(o + Vector3(-181, p[1], p[0]))
	_press(rim, X * 362, WALNUT, K.WOOD)
	_stroke(o + Vector3(-182,119,116), o + Vector3(182,119,116), Y * 8, DEEP)
	for dx: int in [48, 314]:
		var last := Vector3.ZERO
		for i in range(1, 10):
			var point: Vector3 = rim[i] + X * dx + (rim[i] - o - Y * 95).slide(X).normalized() * 3
			if i > 1:
				_stroke(last, point, X * 14, BRASS, K.METAL)
			last = point
	var lock := o + Vector3(0, 108, 118)
	_turn(lock, [[36,0],[30,9],[0,9]], K.GOLD, K.METAL, 8, Z)
	_turn(lock, [[14,9],[0,14]], JADE, K.ENAMEL, 8, Z)
	# A brass reading glass leaning against the lock, clear through to the wood.
	var lens := o + Vector3(75, 131, 127)
	var up := Vector3(0, .87, -.493).normalized()
	_loop(lens, X * 82, up * 82, 9, K.GOLD, 20)
	var handle := Vector3(-.83, -.535, .16).normalized()
	_turn(lens, [[11,76],[17,102,K.GLINT],[16,111,BRASS],[14,117],
		[21,196],[20,213,BRASS],[10,228],[0,230]], DEEP, K.WOOD, 10, handle)


func _tailor() -> void:
	var block := Vector3(-938, 0, -1)
	_turn(block, [[132,0],[135,13],[132,20,BRASS],[113,27],[81,31],[61,46],
		[41,66],[39,96],[56,119],[62,129]], WALNUT, K.WOOD, 20)
	_turn(block, [[64,119],[66,130],[57,138]], BRASS, K.METAL)
	_turn(block, [[53,132,K.OAK],[78,147],[119,183],[140,225],[140,251],[0,251]],
		Color("e0ab6b"), K.WOOD, 24)
	_beret(block + Y * 245)
	_fold(Vector3(-1509, 0, -37), WINE, 217)
	_fold(Vector3(-1475, 56, -57), JADE, 209)
	_spool(Vector3(-1595, 112, -73), Color("eb9334"), 168)
	_spool(Vector3(-1416, 112, -51), Color("468bb6"), 127)
	_detail = true
	# One turn escaped over the folded cloth.
	_tube([Vector3(-1390,172,0),Vector3(-1345,145,30),Vector3(-1290,115,77),
		Vector3(-1285,104,110),Vector3(-1277,69,129),Vector3(-1268,13,137),
		Vector3(-1246,4,149),Vector3(-1177,4,171),Vector3(-1135,4,151),
		Vector3(-1149,4,129),Vector3(-1182,4,147),Vector3(-1170,4,193),
		Vector3(-1107,4,223),Vector3(-1041,4,211)], [3.5], Color("459ccc"), K.CLOTH, 6)
	_detail = false


# The rigid Merchant/Hat from fitting_garment, with its original normals,
# sash and brooch. Wisp uses the full size, Vale a uniform display scale.
func _beret(seat: Vector3, yaw := .58, ratio := 1.) -> void:
	var model: Node3D = Garment.MODELS["merchant"].instantiate()
	var hat := model.get_node("Hat") as MeshInstance3D
	var turn := Basis(Y, yaw)
	var mm := 1000. * ratio
	var foot := Y * hat.get_aabb().position.y
	for surface in hat.mesh.get_surface_count():
		var values := hat.mesh.surface_get_arrays(surface)
		var positions: PackedVector3Array = values[Mesh.ARRAY_VERTEX]
		var normals: PackedVector3Array = values[Mesh.ARRAY_NORMAL]
		var indices: PackedInt32Array = values[Mesh.ARRAY_INDEX]
		var cloth := hat.get_active_material(surface) as BaseMaterial3D
		var trade := K.METAL if cloth.metallic > .1 else K.CLOTH
		var start := _sheet.vertices.size()
		for i in positions.size():
			_vertex(seat + turn * (positions[i] - foot) * mm, turn * normals[i], cloth.albedo_color, trade)
		# Keep the cap, lower band and sash in the distance. Imported indices
		# already follow Godot winding.
		var keep := trade == K.CLOTH and indices.size() >= 300
		for index in indices:
			_sheet.indices.append(start + index)
			if keep:
				_far.append(start + index)
	model.free()


func _fold(o: Vector3, dye: Color, half: float) -> void:
	var rim: Array[Vector3] = []
	for p in [[-half+22,0],[half-22,0],[half-6,7],[half,27],[half-7,48],[half-22,56],
			[-half+22,56],[-half+7,48],[-half,29],[-half+6,9]]:
		rim.append(o + Vector3(p[0],p[1],-151))
	_press(rim, Z * 302, dye, K.CLOTH)
	var edge := o + Z * 152
	_stroke(edge - X * (half - 22) + Y * 25, edge + X * (half - 5) + Y * 31, Y * 6, dye.darkened(.48))
	_detail = true
	for i in 13:
		var at := edge + X * (28 * i - 174) + Y * 44
		_stroke(at, at + X * 13, Y * 2, K.GLINT)
	_detail = false


func _spool(o: Vector3, dye: Color, h: float) -> void:
	_turn(o, [[71,0],[73,13],[67,18],[40,18],[40,h-19],[69,h-19],[73,h-13],
		[70,h],[24,h],[17,h-6,WALNUT],[17,h-23,DEEP],[0,h-23,DEEP]], K.HONEY, K.WOOD)
	_turn(o, [[54,16],[60,29],[57,h-29],[54,h-18]], dye, K.CLOTH)
	_detail = true
	for i in 6:
		var y := 32. + (h - 68.) * i / 5.
		var lean := Y.rotated(X, .075 if i % 2 else -.07)
		_turn(o + Y * y, [[60,-2],[61,2]], dye.lightened(.29), K.CLOTH, 16, lean)
	_detail = false


func _tea() -> void:
	var pot := Vector3(-1122, 0, -46)
	_turn(pot, [[78,0],[84,13,BRASS],[108,25],[136,57],[151,108],[148,142],
		[130,177],[92,203],[89,213,K.GOLD],[0,213,DEEP]], JADE, K.ENAMEL, 24)
	_turn(pot, [[101,212],[99,224,K.GOLD],[78,234],[30,242],[0,242]], JADE, K.ENAMEL, 20)
	_turn(pot, [[23,241],[16,251],[28,259],[25,271],[0,274,K.GLINT]], BRASS, K.METAL)
	var mouth := pot + Vector3(246, 220, 32)
	var last := pot + Vector3(215, 181, 24)
	var axis := last.direction_to(mouth)
	_tube([pot + Vector3(111,82,0), pot + Vector3(168,104,9),
		pot + Vector3(199,133,18), last, mouth], [55,41,30,21,23], JADE, K.ENAMEL, 12)
	_turn(mouth, [[22,-6],[28,2],[27,9],[19,10],[16,5,DEEP],[0,4,DEEP]], K.GOLD, K.METAL, 12, axis)
	# A bent cane bail, with wrapped grip and two brass pivots.
	var bow := []
	for i in 13:
		var a := PI * i / 12.
		bow.append(pot + Vector3(153 * cos(a), 146 + 211 * sin(a), -49 * sin(a)))
	_tube(bow, [13], WALNUT, K.WOOD)
	_tube(bow.slice(4, 9), [16,20,21,20,16], K.HONEY, K.WOOD)
	for sign_x: float in [-1., 1.]:
		_turn(pot + Y * 146, [[27,129],[25,154],[15,163],[0,164]], K.GOLD, K.METAL, 12, X * sign_x)
	_blossom(pot + Vector3(0,111,151), 1.)

	var cup := Vector3(-811, 0, 92)
	_turn(cup, [[63,0],[74,11],[122,21],[134,33,K.GOLD],[129,36,K.GOLD],[80,20],[0,20]], JADE, K.ENAMEL, 20)
	_turn(cup, [[48,20],[50,33,JADE],[77,59],[87,91],[91,132,K.GOLD],
		[85,134,K.GOLD],[80,113]], K.MILK, K.ENAMEL, 20)
	_turn(cup, [[81,114],[73,114,Color("bf6232")],[0,114]], Color("7c301d"), K.GLASS)
	_loop(cup + Vector3(100,86,0), X * 38, Y * 32, 9, K.GOLD)

	var tin := Vector3(-1544, 0, -111)
	_turn(tin, [[101,0],[108,8,BRASS],[108,191],[103,201],[91,209],[91,222],
		[99,225,BRASS],[98,244,K.GOLD],[84,251],[0,251]], WINE, K.ENAMEL, 20)
	_turn(tin, [[27,251],[18,260],[26,268],[0,272]], K.GOLD, K.METAL, 12)
	_blossom(tin + Vector3(0,126,109), .86)
	var tray := Vector3(-1457, 0, 127)
	_turn(tray, [[89,0],[101,9],[128,29],[126,35,K.GOLD],[104,21],[0,21]], JADE, K.ENAMEL)
	_apricot(tray + Vector3(-53,21,-19), 58, -.6)
	_apricot(tray + Vector3(52,21,25), 53, .7)


# The same plum sections and paired lips along the stone seam as the orchard.
# Shorter cheeks, a honey ground and a warm blush instead of the plum bloom.
func _apricot(foot: Vector3, radius: float, phase: float) -> void:
	var height := Pome.depth(2)
	var socket := foot + Y * (radius * height * .83)
	var start := _vertex(foot + Y * 2, -Y, WALNUT, K.RIND)
	var golden := Color("ffb327")
	for section: Vector2 in Pome.FORMS[2]:
		var t := section.y / height
		var ring := _sheet.vertices.size()
		for i in 12:
			var step := mini(i, 12 - i)
			var arc := .22 + (TAU - .44) * (step - 1) / 10. if step > 0 else .0
			var angle := (arc if i <= 6 else -arc) + .56 * sin(phase) + .19 * sin(PI * t)
			var ray := Z.rotated(Y, angle)
			var width := section.x * radius * (.896 if i == 0 else 1. - .065 * sin(arc) * sin(arc))
			var n := (ray + Y * (1. - 2. * t) * 1.6).normalized()
			var dye := golden.lerp(Color("f04720"), clampf(.44 + n.x * .67 - t * .28, 0., 1.))
			var at := socket - Y * (section.y * radius * .83) + ray * width
			_vertex(at, n, dye.darkened(.26 if i == 0 else .0), K.RIND)
		_join(start, ring, 12, start == ring - 1)
		start = ring
	_join(start, _vertex(socket, Y, WALNUT, K.RIND), 12, false, true)
	var stalk := socket + Y * 19 + X * (phase * 13)
	_tube([socket, stalk], [4, 3], WALNUT, K.WOOD, 6)
	var tip := stalk + Vector3(phase * 96, 17, 12)
	var mid := (stalk + tip) * .5
	_face(stalk, mid + Vector3(0,16,-20), tip, tip, K.APPLE, K.LEAF)
	_face(tip, mid + Vector3(0,-8,22), stalk, stalk, K.MOSS, K.LEAF)


func _blossom(o: Vector3, size: float) -> void:
	_detail = true
	for i in 5:
		var ray := Y.rotated(Z, TAU * i / 5.) * size
		var width := Z.cross(ray) * 15
		var heart := o + ray * 29
		_face(o + ray * 4, heart - width, o + ray * 45, heart + width, K.BONE, K.ENAMEL)
	_turn(o, [[11,1],[0,4]], K.GOLD, K.METAL, 8, Z)
	_detail = false


func _office() -> void:
	# The lectern pitches the two leaves towards the promenade.
	var o := Vector3(-1348, 0, 159)
	var up := Vector3(0, .56, -.83).normalized()
	var n := X.cross(up)
	var end := up * 424
	var edge := o - X * 312
	_press([edge, edge + Z * end.z, edge + end], X * 624, WALNUT, K.WOOD)
	edge = o - X * 354
	_press([edge, edge + X * 708, edge + X * 708 + end, edge + end], n * 18, WINE, K.CLOTH)
	var gutter := o + n * 18 + up * 15
	for side: float in [-1., 1.]:
		var rim: Array[Vector3] = []
		for p in [[2,0],[334,0],[334,29],[310,36],[67,44],[34,42],[2,22]]:
			rim.append(gutter + X * (p[0] * side) + n * p[1])
		_press(rim, up * 394, Color("dca967"), K.CLOTH,
			[WALNUT,K.HONEY,K.BONE,K.MILK,K.BONE,K.BONE,K.HONEY])
		var corner := gutter + X * (347 * side) - up * 13 + n * 1.5
		_face(corner, corner - X * (43 * side), corner + up * 51, corner + up * 51, K.GOLD, K.METAL)
		var across := X * side - n * (8. / 243.)
		var page := rim[4] + n * 1.6
		_detail = true
		if side < 0:
			_stroke(page + up * 346, page + across * 213 + up * 346, up * 6, WINE)
			for j in 9:
				var start := page + up * (33 + 33 * j)
				_stroke(start, start + across * 217, up * 1.6, Color("678f92"))
			for dx: int in [42, 175]:
				var start := page + across * dx + n
				_stroke(start + up * 22, start + up * 318, X * 2, WINE)
		else:
			_plan(page + across * 119 + up * 192, across, up, n)
		_detail = false
	var ribbon := gutter + n * 25
	_stroke(ribbon, ribbon + up * 388, X * 13, WINE)
	_stroke(ribbon, Vector3(ribbon.x, 3, 222), X * 13, WINE)
	_keys(Vector3(-817, 0, -30))


# The actual square has two facing rows of six, split at the fountain.
func _plan(o: Vector3, across: Vector3, up: Vector3, n: Vector3) -> void:
	for dx: int in [-78, 78]:
		for dy: int in [-153,-116,-79,79,116,153]:
			var centre := o + across * dx + up * dy
			var a := across * 16
			var b := up * 16
			_face(centre-a-b, centre+a-b, centre+a+b, centre-a+b, JADE)
			_face(centre-a*.71-b*.71+n, centre+a*.71-b*.71+n,
				centre+a*.71+b*.71+n, centre-a*.71+b*.71+n, K.BONE)
	# Dry side of the cup barely printed. Coffee pooled at the opposite edge.
	_detail = false
	var coffee := Color("914622")
	for i in 32:
		if i in [4, 5, 7, 19]:
			continue
		var edges: Array[Vector3] = []
		for j in range(i, i + 2):
			var a := TAU * j / 32.
			var ray := across * cos(a) + up * sin(a)
			var r := 63. + 2. * sin(a * 5.)
			var width := 6. - 3. * sin(a) + 2. * cos(7. * a)
			edges.append(o + ray * (r - width))
			edges.append(o + ray * (r + width))
		_face(edges[0], edges[1], edges[3], edges[2], coffee.lightened(.06 * (i % 4)))
	_detail = true
	for spot in [[-55,-59,7],[-42,-80,4],[64,46,5]]:
		_turn(o + across * spot[0] + up * spot[1], [[spot[2],0],[0,1]], coffee, K.CLOTH, 8, n)


func _keys(foot: Vector3) -> void:
	_turn(foot, [[91,0],[96,11],[85,19,BRASS],[32,26],[18,44],[13,55],[13,305]],
		DEEP, K.METAL)
	_tube([foot + Y * 300, foot + Vector3(0,342,0), foot + Vector3(0,355,37),
		foot + Vector3(0,335,80), foot + Vector3(0,334,117), foot + Vector3(0,350,129)], [11], BRASS)
	var ring := foot + Vector3(0, 278, 97)
	_loop(ring, X * 74, Y * 74, 7, K.GOLD, 20)
	for i in 3:
		var angle := (i - 1) * .88
		var down := (-Y).rotated(Z, angle * .46)
		var right := X.rotated(Z, angle * .46)
		var eye := ring - Y.rotated(Z, angle) * 74 + down * 15
		var dye: Color = [BRASS, SILVER, K.GOLD][i]
		var length := 149. if i == 1 else 133.
		_loop(eye, right.rotated(Y, .78) * 29, down * 31, 8, dye, 12)
		_turn(eye, [[10,27],[15,43],[15,51],[9,55],[9,length-13],[13,length-9],
			[11,length],[0,length+3]], dye, K.METAL, 8, down)
		var bit := eye + down * (length - 53) - Z * 7
		for tooth: int in [0, 26]:
			var a := bit + down * tooth
			var b := a + right * (33 if tooth == 0 else 42)
			_press([a,b,b+down*17,a+down*17], Z * 14, dye, K.METAL)
