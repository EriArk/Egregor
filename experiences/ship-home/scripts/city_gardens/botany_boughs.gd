# SPDX-License-Identifier: GPL-3.0-or-later
extends "botany_mesh.gd"
## The old buds and high point set the spread. Each bud now has its own
## raised back, a shaded underside and a deep crotch between its neighbours.
## The long and short shoots share an actual fork in that crotch.
# Along the gap between buds, distance from the crotch, height on the fold.
const CURL := [
	Vector3(.075, .75, .46), Vector3(.13, .91, .74), Vector3(.29, .995, .51),
	Vector3(.46, .92, .62), Vector3(.62, .98, .38), Vector3(.82, .92, .68),
	Vector3(.94, .74, .53)]
var habit: String
var mature: bool
var _along: Vector3
var _across: Vector3


func _init(bench: K) -> void:
	super(bench)


# Slow, local grain following the limb. Keep the Joinery leaf finish,
# interpolated pigments and shared normals across the broad folds.
func _leaf(p: Vector3, normal: Vector3, ink: Color) -> int:
	var i := vertex(p, normal, ink)
	k.sheet.grain[i] = Vector2(p.dot(_along), p.dot(_across))
	return i


func bough(p: Vector3, out: Vector3, size: Vector3, deep: Color,
		light: Color, phase: float, count: int, slope := .0) -> PackedVector3Array:
	var side := Y.cross(out)
	_along = out * .31 + Y * .14
	_across = side * .38 - Y * .19
	var cherry := habit == "bloom"
	var weeping := habit == "cascade"
	var shade := deep.lerp(light, .17 if cherry else .10)
	var warm := light.lerp(Color("ffe1bc") if cherry else TIPS, .18)
	var tips := PackedVector3Array()
	for i in count:
		# Same terminal positions as BotanyMesh.spray. The drooping
		# branches and corollas use these as their attachment points.
		var j := 2 * i + 1
		var a := (j - .76) * PI / count + .09 * cos(j * 2.3 - phase)
		var reach := out * (cos(a) * size.x) + side * (sin(a) * size.z)
		var y := -.11 + .17 * sin(phase + 2. * a) + slope * cos(a)
		tips.append(p + reach * (1. + .067 * sin(3. * a + phase)) + Y * size.y * y)
	var cap := p + Y * size.y - out * size.x * .18 + side * size.z * .08
	var top := _leaf(cap, Y - out * .19, warm)
	var bottom := _leaf(p - Y * size.y * .53 - out * size.x * .12, -Y, shade)
	var first := k.sheet.vertices.size()
	var forks := PackedVector3Array()
	var shoulders := PackedVector3Array()
	for i in count:
		var prev := tips[(i + count - 1) % count]
		var bud := tips[i]
		var radial := (bud - p).slide(Y).normalized()
		var twist := phase * 1.39 + GOLDEN * i
		var wave := sin(twist)
		var exposed := .5 + .5 * cos(twist + 1.61)
		# Offset the crest from its bud. A short upward plane catches
		# sunlight, then a much steeper outside edge rolls into shadow.
		var reach := (.53 if weeping else .63) + .087 * wave
		var shoulder := p.lerp(bud.lerp(prev, .13 + .09 * wave), reach)
		if count < 6:
			# On the short four- and five-way shoots the old intervening
			# scallops can set the flight box. Roll them up at the same XZ.
			var a := (2 * i - .76) * PI / count + .09 * cos(2 * i * 2.3 - phase)
			var rim := out * (cos(a) * size.x) + side * (sin(a) * size.z)
			shoulder = p + rim * (.72 + .067 * sin(3. * a + phase))
		shoulder.y = p.y + size.y * (.59 + .29 * exposed + slope * radial.dot(out) * .24)
		shoulders.append(shoulder)
		var lip := p.lerp(prev.lerp(bud, .53 + .13 * wave), .44 + .21 * exposed)
		lip.y = p.y - size.y * (.19 + .14 * wave)
		forks.append(lip)
		var pocket := (lip - p).slide(Y).normalized()
		var sun := light.lerp(warm, exposed)
		var facing := (shoulder - p).slide(Y).normalized()
		_leaf(shoulder, Y + facing * (.82 - .41 * exposed), shade.lerp(sun, .71 + .27 * exposed))
		_leaf(lip, pocket - Y * .59, shade.lerp(sun, .08 + .13 * exposed))
		_leaf(bud, radial - Y * (.57 if weeping else .24), shade.lerp(sun, .39 + .13 * wave))
	for i in count:
		var a := first + 3 * i
		var b := first + 3 * ((i + 1) % count)
		tri(top, a, b)
		tri(a, b + 1, b)
		tri(a, a + 1, a + 2)
		tri(a, a + 2, b + 1)
		tri(a + 1, b + 1, a + 2)
		tri(bottom, b + 1, a + 1)

	# Every side of a mature leading bough, alternate sides on short
	# shoots. The courtyard trees have room for one fork per leader.
	var leader := k.sheet == k.sheets[K.FRAME]
	if mature or leader:
		var step := (1 if leader else 2) if mature else count
		for i in range(0, count, step):
			var j := (i + 1) % count
			if mature and leader and i % 2 == 1:
				k.use(K.CARVING)
				_crest(cap, shoulders[i], tips[i - 1], tips[i], tips[j], size.y, shade, warm, phase + i)
			_split(p, forks[j], tips[i], tips[j], size.y, shade, warm, phase + i * GOLDEN)
			if cherry and mature and leader and i % 2 == 0:
				# A pair of younger flowers on the two adjacent facets
				# of the same fruit spur as the terminal open corolla.
				var ray := (tips[i] - p).slide(Y).normalized()
				var left := tips[i].lerp(shoulders[i], .31).lerp(forks[i], .29)
				var right := tips[i].lerp(forks[j], .47).lerp(shoulders[i], .08)
				var blush := warm.lerp(Color("ffe0ce"), .57)
				bloom(left, (ray - Y.cross(ray) * .46 + Y * .11).normalized(),
						size.y * .156, blush, Color("d77764"), phase - i, 4, .46)
				bloom(right, (ray + Y.cross(ray) * .42 - Y * .39).normalized(),
						size.y * .128, warm, Color("c76862"), phase + i, 4, .59)
		k.use(K.FRAME if leader else K.CARVING)
	return tips


# A lateral carries a cupped spray above the joint and a pair of smaller
# pendant leaves beneath. Its spread stays between the two terminal buds.
func _split(p: Vector3, root: Vector3, a: Vector3, b: Vector3, unit: float,
		shade: Color, warm: Color, phase: float) -> void:
	var cherry := habit == "bloom"
	var weeping := habit == "cascade"
	var wave := sin(phase * 1.67)
	var mid := .5 + .067 * wave
	var end := a.lerp(b, mid)
	var ray := (end - p).slide(Y).normalized()
	var side := Y.cross(ray)
	var node := p.lerp(end, .75 + .041 * wave)
	node.y = root.y + unit * (.21 + .081 * cos(phase))
	var wood := Color("904855") if cherry else Color("71603b")
	var ink := shade.lerp(warm, .58 + wave * .12)
	k.use(K.CARVING)
	stem(PackedVector3Array([root, node]), PackedFloat32Array([.036 * unit, .019 * unit]), wood, 3, phase)
	var rise := unit * ((.63 if cherry else .51) + .13 * wave)
	var ridge := node.lerp(end, .42)
	ridge.y = node.y + rise * .94
	var roll := (.27 if weeping else .09) * unit
	var centre := _leaf(ridge, Y + ray * .52, warm.lerp(ink, .16))
	var first := _leaf(node, -ray + Y * .17, shade)
	# The two shoulders rise unequally. Bend the rim over the bud, leaving
	# a notch between the tips. The last facet curls back towards the stem.
	for cut: Vector3 in CURL:
		var span := 2. * cut.x - 1.
		var lip := p.lerp(a.lerp(b, cut.x), cut.y)
		var hanging := 1. - absf(span)
		lip.y = node.y + rise * (cut.z + span * wave * .23) - roll * hanging
		var normal := side * span + ray * (.25 + hanging) + Y * (cut.z - .28)
		var colour := ink.lerp(warm, .21 + span * wave * .23)
		_leaf(lip, normal, colour)
	for j in 8:
		tri(centre, first + j, first + (j + 1) % 8)
	k.use(K.INSIDE)
	for sign_x: float in K.SIDES:
		var offset := mid + sign_x * .25
		var tip := a.lerp(b, mid + sign_x * (.33 + .072 * wave))
		tip.y = node.y - unit * ((.72 if weeping else .32) + .15 * wave * sign_x)
		var width := .12 if weeping else .17
		var left := p.lerp(a.lerp(b, offset - width), .94)
		var right := p.lerp(a.lerp(b, offset + width), .94)
		left.y = lerpf(node.y, tip.y, .53 + .12 * sign_x)
		right.y = lerpf(node.y, tip.y, .53 - .12 * sign_x)
		var fold := a.lerp(b, offset)
		fold.y = lerpf(node.y, tip.y, .41)
		var normal := ray + side * sign_x * .46
		var v := _leaf(node, normal + Y * .51, shade)
		_leaf(left, normal - side * .58, ink.lerp(shade, .34))
		_leaf(fold, normal, ink)
		_leaf(right, normal + side * .58, ink.lerp(shade, .21))
		_leaf(tip, normal - Y * .22, ink.lerp(warm, .39))
		tri(v, v + 1, v + 2)
		tri(v, v + 2, v + 3)
		tri(v + 4, v + 2, v + 1)
		tri(v + 4, v + 3, v + 2)


# The upper branch turns over the shoulder, leaving a slit of sky above
# the lower spray. All heights stay below the original leader.
func _crest(cap: Vector3, shoulder: Vector3, prev: Vector3, bud: Vector3,
		after: Vector3, unit: float, shade: Color, warm: Color, phase: float) -> void:
	var ray := (bud - shoulder).slide(Y).normalized()
	var side := Y.cross(ray)
	var drift := sin(phase) * .12
	var roll := .60 if habit == "cascade" else .28 if habit == "fan" else .39
	var dye := shade.lerp(warm, .78 + drift)
	var root := _leaf(cap.lerp(shoulder, .62), Y - ray * .21, dye)
	var end := shoulder.lerp(bud, .84)
	end.y = cap.y - unit * (roll + .27 - drift)
	var tip := _leaf(end, ray - Y * .23, shade.lerp(warm, .54))
	var first := k.sheet.vertices.size()
	for i in 2:
		var width := (.41 if habit == "bloom" else .34) - i * .12
		var mid := shoulder.lerp(bud, .21 + i * .41)
		mid.y = cap.y - unit * (.076 + drift * .46 + i * roll * .45)
		var left := mid.lerp(prev, width - drift * .63)
		var right := mid.lerp(after, width + drift * .63)
		left.y = mid.y - unit * (.22 + drift)
		right.y = mid.y - unit * (.19 - drift)
		var up := Y + ray * (.33 + i * .62)
		_leaf(left, up - side, dye.lerp(shade, .28))
		_leaf(mid, up, warm.lerp(dye, i * .57))
		_leaf(right, up + side, dye.lerp(shade, .15))
	_pleat(root, first, 2, tip)


func _pleat(start: int, first: int, rows: int, tip: int) -> void:
	for i in rows:
		for j in 2:
			var u := first + i * 3 + j
			if i == 0:
				tri(start, u, u + 1)
			else:
				tri(u - 3, u, u + 1)
				tri(u - 3, u + 1, u - 2)
			if i == rows - 1:
				tri(tip, u + 1, u)
