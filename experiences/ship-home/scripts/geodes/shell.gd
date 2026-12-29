# SPDX-License-Identifier: GPL-3.0-or-later
extends RefCounted
## Continuous stone shell. The roof has two real cuts with a weathered lip,
## a short shaft and a sky cap. The rear lip also feeds the plunge pool.
const Cut = preload("cut.gd")
const Surface = preload("surface.gd")
const SPAN := 24
const RIDGE := SPAN / 2
const STONE := 0.
const FLOOR := 1.
const GEM := 2.
const SKY := 3.

var cut: Cut
var stone := Surface.new()
var water := Surface.new()
var windows: Array[Vector4] = []
var ceiling := PackedVector3Array()
var wall_sockets: Array[Transform3D] = []
var lip: Vector3
var fall: Vector3
var pool: Vector3
var mouth: Vector3
var ore: Vector3
var inward: Vector3
var rng := RandomNumberGenerator.new()
var _roof := 0


func _init(survey: Cut) -> void:
	cut = survey
	rng.seed = int(cut.sample("arch") * 268435456.)
	_floor()
	_arch()
	_cap(0)
	_cap(Cut.ROWS)
	# Orient the seam across the local bend. A fixed world-X offset
	# would let the outer crystals crowd the path around a dogleg.
	var line := cut.tread[cut.seam-1] - cut.tread[cut.seam+1]
	inward = Vector3(line.z, 0., -line.x).normalized() * cut.side
	ore = cut.tread[cut.seam] - 3.02 * inward
	ore.y = cut.ground(Vector2(ore.x, ore.z))
	if not ore.is_finite():
		inward = Vector3.RIGHT * cut.side
		ore = cut.floor_point(cut.seam, -3.02 * cut.side)
	var center := cut.nave[Cut.SPRING]
	fall = Vector3(center.x + cut.side * cut.width[Cut.SPRING] * .22, 0., center.z)
	var row := 20 if cut.layout == "lagoon" else 26
	var span := cut.width[row] + cut.side * (cut.nave[row].x - cut.tread[row].x)
	var wet := cut.tread[row] + Vector3.RIGHT * cut.side * span * .57
	pool = Vector3(wet.x, 0., wet.z)


func _floor() -> void:
	for i in Cut.ROWS + 1:
		for j in Cut.WIDTH:
			var p := cut.at(i, j)
			var ao := .41 + .59 * smoothstep(0., 3.1, cut.width[i] - absf(p.x - cut.nave[i].x))
			stone.vertex(p, Vector2(FLOOR, p.x - cut.tread[i].x), Vector2(ao, 0.))
			water.vertex(Vector3(p.x, 0., p.z), Vector2(0., -p.y), Vector2(ao, 0.))
	for i in Cut.ROWS:
		for j in Cut.WIDTH - 1:
			var a := i * Cut.WIDTH + j
			var d := a + Cut.WIDTH
			stone.quad(a, d, d + 1, a + 1, true)
			if minf(minf(cut.bed[a].y, cut.bed[a+1].y), minf(cut.bed[d].y, cut.bed[d+1].y)) < 0.:
				water.quad(a, d, d + 1, a + 1, false)


func _index(i: int, j: int) -> int:
	return _roof + i * (SPAN + 1) + j


func _vault(i: int, j: int) -> Vector3:
	var edge := mini(j, SPAN - j)
	var s := -1. if j < RIDGE else 1.
	var foot := cut.at(i, 0 if s < 0. else Cut.WIDTH - 1)
	if edge == 0:
		return foot
	var center := cut.nave[i]
	var w := cut.width[i]
	var joint := sin(i * 1.31 + s * 2.6 + cut.phase)
	var flute := .58 * joint + .31 * sin(.73 * i + cut.phase)
	var u := float(j - RIDGE) / 8.
	var taper := .82 if cut.layout != "rift" else .68
	var x := u * taper * w
	var y := 1. - .31 * u * u
	match edge:
		1:
			x = s * (w + .17 + .58 * flute)
			y = .11
		2:
			x = s * (w + .44 + 1.32 * flute)
			y = .32
		3:
			x = s * (w * .91 + 1.48 * flute)
			y = .51
		_:
			# Horizontal order stays monotone through the window patches.
			x += .46 * flute * absf(u)
			y += .044 * sin(i * .83 + j * .77 + cut.phase)
	y += rng.randf_range(-.041, .041)
	# Cross joints run obliquely. Keep the contact seam exact at the bed,
	# but never point a lateral physics ray straight down a full row edge.
	var z := center.z + .13 * sin(i * 1.21 + .81 * j + cut.phase) + .057 * cos(j * 1.43 - i)
	return Vector3(center.x + x, lerpf(foot.y, center.y, y), z)


func _arch() -> void:
	var hand := int(cut.side)
	var a := Vector2i(RIDGE, 12)
	var size := Vector2i(5, 4)
	match cut.layout:
		"lagoon":
			a = Vector2i(RIDGE - hand, 15)
			size = Vector2i(6, 6)
		"rift":
			a = Vector2i(RIDGE - hand, 15)
			size = Vector2i(3, 7)
	var b := Vector2i(RIDGE + hand * 2, Cut.SPRING)
	var front := Rect2i(a - size, size * 2)
	var rear := Rect2i(b - Vector2i(3, 3), Vector2i(6, 6))
	_roof = stone.points.size()
	for i in Cut.ROWS + 1:
		for j in SPAN + 1:
			var p := _vault(i, j)
			var distance := mini(j, SPAN - j)
			var ao := .46 if distance == 0 else rng.randf_range(.78, 1.)
			stone.vertex(p, Vector2(STONE, 0.), Vector2(ao, 0.))
	for i in Cut.ROWS:
		for j in SPAN:
			var cell := Vector2i(j, i)
			if front.has_point(cell) or rear.has_point(cell):
				continue
			var k := _index(i, j)
			stone.quad(k, k + 1, k + SPAN + 2, k + SPAN + 1, true)
			if j >= 4 and j < SPAN - 4 and i % 2 == 1 and j % 2 == 0:
				ceiling.append(stone.points[k].lerp(stone.points[k + SPAN + 2], .5))
		if i % 2 == 1:
			for j in [0, SPAN]:
				var s := 1. if j == 0 else -1.
				var k := _index(i, j)
				var low := stone.points[k]
				var shoulder := stone.points[k + int(s)]
				var high := stone.points[k + int(s) * 2]
				var y := low.y + 1.34
				if shoulder.y > y:
					high = shoulder
				else:
					low = shoulder
				var origin := low.lerp(high, clampf((y - low.y) / (high.y - low.y), .0, 1.))
				var inward := Vector3.RIGHT * s
				wall_sockets.append(Transform3D(Basis(Vector3.UP.cross(inward), Vector3.UP, inward), origin))
	_window(front, false)
	_window(rear, true)


## Cut around the existing indexed border. Contract it towards an ellipse in
## section coordinates, then raise the cut rim. No overlapping ceiling cards.
func _window(patch: Rect2i, feeds: bool) -> void:
	var outline := PackedVector2Array()
	var left := patch.position.x
	var right := patch.end.x
	var near := patch.position.y
	var far := patch.end.y
	for j in range(left, right):
		outline.append(Vector2(j, near))
	for i in range(near, far):
		outline.append(Vector2(right, i))
	for j in range(right, left, -1):
		outline.append(Vector2(j, far))
	for i in range(far, near, -1):
		outline.append(Vector2(left, i))
	var mid := patch.get_center()
	var eye := stone.points[_index(mid.y, mid.x)]
	var across := stone.points[_index(mid.y, right)].x - stone.points[_index(mid.y, left)].x
	var radius := .36 * minf(across, patch.size.y * cut.step)
	windows.append(Vector4(eye.x, eye.y, eye.z, radius))
	var start := stone.points.size()
	for grid in outline:
		stone.vertex(stone.points[_index(int(grid.y), int(grid.x))], Vector2(STONE, 0.))
	var n := outline.size()
	var height := rng.randf_range(2.82, 4.24)
	var anchor := 0
	for level in 3:
		var next := stone.points.size()
		for k in n:
			var g := outline[k]
			var uv := (g - Vector2(mid)) * 2. / Vector2(patch.size)
			var rim := .74 + .077 * sin(.84 * k + cut.phase) + rng.randf_range(-.05, .045)
			var p := eye.lerp(stone.points[start + k], (rim - .076 * level) / uv.length())
			p.y = lerpf(p.y, eye.y, .54) + height * [.0, .32, 1.][level] + rng.randf_range(-.35, .35)
			p += Vector3(.07, .0, -.04) * level * height
			stone.vertex(p, Vector2(STONE, .19 * level), Vector2(.92, .21 + .24 * level))
			if feeds and level == 0 and g == Vector2(mid.x, far):
				anchor = k
				lip = p
		stone.join(next - n, next, n, true)
	# The sky is a separate face but still a solid limit for a jet pack.
	_sky(stone.points.size() - n, n, eye + Vector3.UP * (height + 1.2))
	if feeds:
		# A short wet tongue bridges the upper spring and the brink.
		var low := start + n + anchor
		var high := low + n
		var ridge := stone.points[high]
		var ledge := stone.points[low]
		_spill(ridge, ledge)


func _spill(upper: Vector3, lower: Vector3) -> void:
	var w := .51 if cut.layout == "rift" else .74
	for p: Vector3 in [upper, upper.lerp(lower, .57), lower]:
		var v := (p.y - lower.y) / (upper.y - lower.y)
		for hand in [-1., 1.]:
			water.vertex(p + Vector3(hand * w, .04, .09), Vector2(1., 0.), Vector2(hand, -v * .1))
	var i := water.points.size() - 6
	water.quad(i, i + 1, i + 3, i + 2, false)
	water.quad(i + 2, i + 3, i + 5, i + 4, false)


func _sky(first: int, n: int, center: Vector3) -> void:
	var hub := stone.vertex(center, Vector2(SKY, 0.))
	for j in n:
		stone.vertex(stone.points[first + j], Vector2(SKY, 0.))
	for j in n:
		stone.triangle(hub, hub + 1 + j, hub + 1 + (j + 1) % n, true)


func _cap(i: int) -> void:
	var center := cut.tread[i]
	var back := i == Cut.ROWS
	var begin := stone.points.size()
	for j in Cut.WIDTH:
		stone.vertex(cut.at(i, j), Vector2(STONE, 0.), Vector2(.48, 0.))
	for j in range(SPAN - 1, 0, -1):
		stone.vertex(stone.points[_index(i, j)], Vector2(STONE, 0.))
	var n := stone.points.size() - begin
	if back:
		var ridge := center + Vector3(0., 2.95, -1.27)
		var start := stone.points.size()
		for k in n:
			var p := stone.points[begin + k].lerp(ridge, rng.randf_range(.28, .62))
			p.z += rng.randf_range(-1.47, .52)
			stone.vertex(p, Vector2(STONE, 0.))
		stone.join(begin, start, n, true)
		var end := stone.vertex(ridge, Vector2(STONE, 0.))
		for k in n:
			stone.triangle(end, start + k, start + (k + 1) % n, true)
		return
	# A rising daylight cleft framed at foot level. Its small rear opening
	# stays inside the exit interaction zone even if the pilot keeps walking.
	mouth = center + Vector3(.0, .12, .38)
	var eye := center + Vector3(0., 1.87, 0.)
	for level in 2:
		var start := stone.points.size()
		for k in n:
			var v := (stone.points[begin + k] - eye).normalized()
			var p := eye + v * Vector3(1.81, 2.1, 0.) * rng.randf_range(.88, 1.08) * (1. - .23 * level)
			p.y = maxf(p.y, center.y + .12) + .84 * level
			p.x += .38 * level + .29 * v.y
			p.z += .31 + .34 * level + rng.randf_range(-.25, .21)
			stone.vertex(p, Vector2(STONE, .12), Vector2(.95, .5 + .38 * level))
		stone.join(start - n, start, n, true)
	_sky(stone.points.size() - n, n, eye + Vector3(.31, 1., 1.18))
