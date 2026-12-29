# SPDX-License-Identifier: GPL-3.0-or-later
extends RefCounted
## Rooted leaf fans, pendant growth and the painted spring trail. All
## silhouettes, paint and stones share the same local opaque surface.
const Bed := preload("formation.gd")
const X := Vector3.RIGHT
const Y := Vector3.UP
const Z := Vector3.BACK
var bed: Bed
var surface: Bed.Surface
var rng: RandomNumberGenerator

func _init(rock: Bed) -> void:
	bed = rock
	surface = bed.stone
	rng = bed.rng
	_sign()
	_track()
	_ferns()

func _facet(a: Vector3, b: Vector3, c: Vector3, kind: float, tone: float) -> void:
	var tag := Vector2(kind, tone)
	var first := surface.vertex(a, tag)
	surface.vertex(b, tag)
	surface.vertex(c, tag)
	surface.triangle(first, first + 1, first + 2, false)

func _stripe(a: Vector3, b: Vector3, wide: Vector3, tone: float) -> void:
	_facet(a - wide, a + wide, b + wide, Bed.PAINT, tone)
	_facet(b + wide, b - wide, a - wide, Bed.PAINT, tone)

# A simple hand-painted arch over a drop. Repeated in the stone trail, it
# reads from a low follow camera and doesn't require a language setting.
func _blaze(at: Vector3, right: Vector3, up: Vector3) -> void:
	var prev := at - right - up * .69
	for i in 9:
		var a := PI * i / 8.
		var q := at - right * cos(a) + up * sin(a)
		var n := (prev + q) * .5 - at
		_stripe(prev, q, n * .119, .15)
		prev = q
	_stripe(prev, at + right - up * .69, right * .12, .15)
	var bottom := at - up * .44
	for i in 8:
		var a := TAU * i / 8.
		var b := TAU * (i + 1) / 8.
		var p := bottom + (.39 * sin(a)) * right + (.37 * cos(a)) * up
		var q := bottom + (.39 * sin(b)) * right + (.37 * cos(b)) * up
		_facet(bottom, p, q, Bed.PAINT, .92)
	_facet(bottom + right * .39, bottom - right * .39, at + up * .38, Bed.PAINT, .92)

func _sign() -> void:
	var centre := Vector3(-1.26, .63, 1.755)
	var up := Vector3(.084, .97, -.214).normalized()
	var horizontal := up.cross(Z).normalized()
	var front := horizontal.cross(up).normalized()
	var corners := PackedVector2Array([Vector2(-.33,-.85), Vector2(.38,-.77),
			Vector2(.34,.32), Vector2(.15,.59), Vector2(-.28,.48), Vector2(-.34,.27)])
	var a := surface.points.size()
	for side in [0., .30]:
		for p in corners:
			var q := centre + p.x * horizontal + p.y * up - float(side) * front
			surface.vertex(Bed.fit(q), Vector2(Bed.SHALE, .74))
	var n := corners.size()
	surface.join(a, a + n, n, true)
	for i in range(2, n):
		surface.triangle(a, a + i - 1, a + i, true)
	_blaze(centre + front * .009 + up * .09, horizontal * .248, up * .278)
	for i in 6:
		var w := rng.randf_range(.067, .144)
		bed.block(Vector3(-1.03 - i * .093, -.072, 1.91 - i * .061),
				Vector3(w, w * 1.86, w), Vector2.ZERO, Bed.ROCK, false, .60, 5)

func _track() -> void:
	# The local coordinates here are the same Field waypoints expressed
	# in the rotated recess frame. The first flag is outside the metal pad.
	var route := PackedVector3Array([Vector3(-3.23, 0., 6.61), Vector3(-.84, 0., 5.4),
			Vector3(0., 0., 4.06), Vector3(0., 0., 1.22), Vector3(-.15, 0., -.86)])
	var order := 0
	for j in range(1, route.size()):
		var axis := route[j - 1].direction_to(route[j])
		var right := axis.cross(Y).normalized()
		var steps := maxi(2, roundi(route[j].distance_to(route[j - 1]) / .56))
		for i in steps:
			var t := (float(i) + .5) / steps
			var at := route[j - 1].lerp(route[j], t)
			var signed_flag := order == 1 or order == 6
			var w := .43 if signed_flag else rng.randf_range(.26, .44)
			at += right * (.106 if order % 2 == 0 else -.09)
			at.y = rng.randf_range(-.009, -.004)
			_flag(at, right * w, axis * .264, .51 if signed_flag else rng.randf())
			if signed_flag:
				_blaze(at + Y * .006, right * .142, axis * .155)
			for s: float in [-1., 1.]:
				var size := rng.randf_range(.04, .114)
				var chip := at + right * rng.randf_range(.51, .67) * s
				chip.y -= .005
				if chip.z > 2.26:
					_flag(chip, right * size, axis * size * .72, rng.randf())
			order += 1

func _flag(at: Vector3, side: Vector3, along: Vector3, tone: float) -> void:
	var first := surface.points.size()
	for i in 7:
		var a := i * TAU / 7. + .25
		var p := at + (side * cos(a) + along * sin(a)) * rng.randf_range(.79, 1.12)
		surface.vertex(p, Vector2(Bed.CHALK, tone))
	for j in range(2, 7):
		surface.triangle(first, first + j - 1, first + j, false)

func _leaf(root: Vector3, reach: Vector3, width: Vector3, bend: Vector3, flower: bool) -> void:
	var mid := root + reach * .55 + bend
	var tag := Vector2(Bed.PETAL if flower else Bed.LEAF, rng.randf())
	var k := rng.randf()
	var a := surface.vertex(root, tag, Vector2(.0, k))
	surface.vertex(Bed.fit(mid - width), tag, Vector2(.56, k))
	surface.vertex(Bed.fit(mid + Y * width.length() * .26), tag, Vector2(.63, k))
	surface.vertex(Bed.fit(mid + width), tag, Vector2(.56, k))
	surface.vertex(Bed.fit(root + reach), tag, Vector2(1., k))
	surface.quad(a, a + 1, a + 4, a + 2, false)
	surface.quad(a, a + 2, a + 4, a + 3, false)

func _fan(p: Vector3, scale: float, flower: bool) -> void:
	var grass := bed.biome in ["reed", "steppe"]
	var rigid := bed.biome in ["ember", "prism"]
	var spread := .48 if grass else .68 if rigid else 1.
	for i in (9 if grass else 6):
		var a := i * 2.4 + rng.randf_range(-.21, .21)
		var radial := Vector3(cos(a), 0., sin(a))
		var wide := radial.cross(Y) * scale * (.043 if grass else .126)
		var growth := rng.randf_range(.75, 1.23) * scale
		var limb := (radial * .79 * spread + Y * (1.27 if grass else .87 if rigid else .45)) * growth
		_leaf(p, limb, wide, Y * growth * (.04 if rigid else .25), false)
	if flower:
		var top := p + Y * scale * (1.23 if grass else .74)
		_leaf(p, top - p, X * .026, Vector3.ZERO, false)
		for i in 6:
			var radial := Vector3(cos(i * TAU / 6.), 0., sin(i * TAU / 6.))
			var tip := (radial * .33 + Y * .22) * scale
			_leaf(top, tip, radial.cross(Y) * .149 * scale, -.062 * scale * Y, true)

func _ferns() -> void:
	for i in bed.perches.size():
		if i % 2 == 0 or bed.biome in ["reed", "orchard", "fen"]:
			_fan(bed.perches[i] - Y * .064, rng.randf_range(.21, .54), i % 3 == 0)
	for i in 16:
		var a := .91 + i * (TAU - 1.82) / 15.
		_fan(Vector3(sin(a) * 2.20, -.062, cos(a) * 2.20), rng.randf_range(.31, .63), i % 3 == 1)
	# Hanging fronds stay clear of both the spring arm and the gait.
	if bed.biome in ["orchard", "fen", "autumn", "reed"]:
		for i in 11:
			var side := 1. if i % 2 == 0 else -1.
			var x := side * rng.randf_range(.71, 1.37)
			var root := Vector3(x, 2.46 - .44 * absf(x), 1.44)
			var drop := rng.randf_range(.28, .82)
			for j in 5:
				var offset := .044 * cos(i * 1.56 + j * .8)
				var p := root + Vector3(offset, -drop * j * .17, .14)
				var delta := Vector3(.067 if j % 2 == 0 else -.067, -.21, .074)
				_leaf(p, delta, X * .061, -Y * .024, j == 4 and i % 2 == 0)
