# SPDX-License-Identifier: GPL-3.0-or-later
extends RefCounted
## One longitudinal survey, in metres. Cross-sections share a Z plane. The
## middle strip is the dry tread. Its two halves can widen independently
## without shifting the route, the contact triangles or the water table.
const Seed = preload("../region_generator.gd")
const REV := "/lower/bedding-v1/"
const FAMILIES := {
	"fen": "lagoon", "reed": "lagoon", "prism": "rift", "ember": "rift",
	"autumn": "vault", "orchard": "vault", "steppe": "vault"
}
const ROWS := 36
const HALF := 10
const WIDTH := 2 * HALF + 1
const GATE := 1
const START := 5
const SPRING := 29
const TREAD := 1.52

var key: String
var biome: String
var layout: String
var side: float
var step: float
var phase: float
var relief: float
var seam: int
var nave := PackedVector3Array()
var tread := PackedVector3Array()
var width := PackedFloat32Array()
var bed := PackedVector3Array()
var high := .0


func sample(tag: String) -> float:
	return Seed.sample(key + REV + tag)


func _init(entry: Dictionary) -> void:
	key = entry.key
	biome = entry.habitat.biome
	layout = FAMILIES[biome]
	# A second fault can cut a spur or a collapsed summit. Keep the water-
	# collecting deltas, crowns, split cliffs and tablelands characteristic.
	var form: String = entry.land.form
	if form in ["spurs", "summit"] and sample("fault") < .32:
		layout = "vault" if layout == "rift" else "rift"
	side = 1. if sample("bank") < .5 else -1.
	phase = sample("bend") * TAU
	relief = .84 + .32 * sample("relief")
	seam = 14 + floori(5. * sample("lode"))
	step = (1.11 if layout == "lagoon" else 1.36 if layout == "rift" else 1.22) + .24 * sample("stride")
	var breadth := .89 + .25 * sample("breadth")
	var heave := 1. + 1.5 * sample("heave")
	for i in ROWS + 1:
		var t := float(i) / ROWS
		var belly := sin(t * PI)
		var bowl := belly * belly
		var x := heave * sin(t * TAU + phase) + .7 * cos(t * 12. - phase)
		var w := 4.7
		var height := 0.
		var route := .0
		var grade := .34
		match layout:
			"lagoon":
				# An eroded crescent and the long outside bank of a cenote.
				w += breadth * (11. * bowl + 2.2 * belly)
				route = -(.84 * (w - 4.7)) + sin(t * TAU + phase) * belly
				height = 6. + 7.4 * bowl
				grade += 4.35 * (1. - smoothstep(3., 21., i))
			"rift":
				# A tilted joint. Two doglegs open into a deeper plunge pot.
				x += side * (3.2 + .75 * heave) * sin(10.2 * t) * belly
				w += breadth * (2.8 * bowl + 4.8 * _hill(i, 28., 9.))
				route = -2.6 * _hill(i, 28., 9.) - .91 * bowl
				height = 7. + 14.3 * belly
				grade += 3.55 * (1. - smoothstep(4., 15., i)) + 2.72 * (1. - smoothstep(17., 27., i))
			"vault":
				# Two solution chambers with a high dry saddle between them.
				var first := _hill(i, 11., 10.)
				var last := _hill(i, 27., 10.)
				w += breadth * (7.7 * first + 9.6 * last + 1.5 * belly)
				route = 2.86 * first - 4.85 * last
				height = 5.7 + 9.8 * first + 11.2 * last
				grade += 1.16 * (1. - smoothstep(3., 13., i)) + 2.8 * (1. - smoothstep(17., 28., i))
				grade -= 1.04 * _hill(i, 11., 7.)
		w += .72 * sin(t * 16. + phase) + .44 * sin(t * 31. - phase)
		route = clampf(route, 3.88 - w, w - 3.88)
		grade *= relief
		grade += .045 * sin(t * 31. + phase) + .48 * smoothstep(31., 36., i)
		var center := Vector3(x, grade + height * relief, (START - i) * step)
		nave.append(center)
		high = maxf(high, center.y)
		width.append(w)
		tread.append(Vector3(x + route * side, grade, center.z))
		_cross_section(i)


static func _hill(row: float, center: float, extent: float) -> float:
	return 1. - smoothstep(0., extent, absf(row - center))


func _cross_section(i: int) -> void:
	var p := tread[i]
	for j in range(-HALF, HALF + 1):
		if j == 0:
			bed.append(p)
			continue
		var s := signf(j)
		var span := width[i] + s * (nave[i].x - p.x)
		var d := lerpf(TREAD, span, (absi(j) - 1.) / (HALF - 1.))
		var x := p.x + d * s
		var rock := .16 * sin(x * 1.3 + p.z * .83) + .13 * sin(x * .72 - p.z * 1.09 + phase)
		var edge := smoothstep(0., 3.7, d - span + 3.7)
		var y := p.y + .12 * rock
		var bank := smoothstep(TREAD, 4.7, d)
		y += bank * (.29 + .32 * sin(x * .72 + i * .46) + rock)
		if side == s:
			# Even the flooded bed is solid and shallow enough to wade.
			# Ease the grade down into the pool and back up to the far wall.
			var wet := smoothstep(7. if layout == "lagoon" else 19., 25., i)
			wet *= 1. - smoothstep(32., 36., i)
			var shoal := -.51 + .34 * rock + .08 * sin(x * .86 - p.z * .61)
			var drop := maxf(shoal, p.y - .395 * (d - TREAD) + .12 * rock)
			y = lerpf(y, drop, wet)
		y += edge * (.73 + .47 * sin(1.68 * i + phase + s) + .24 * rock)
		bed.append(Vector3(x, y, p.z))


func row(z: float) -> float:
	return START - z / step


func at(i: int, j: int) -> Vector3:
	return bed[i * WIDTH + j]


## Interpolate against the *two triangles*, including the A-C diagonal.
## Bilinear height would leave the feet hovering above a bank on a bend.
func ground(xz: Vector2) -> float:
	if not xz.is_finite():
		return -INF
	var depth := row(xz.y)
	if depth < -.0001 or depth > ROWS + .0001:
		return -INF
	var i := clampi(floori(depth), 0, ROWS - 1)
	var f := clampf(depth - i, 0., 1.)
	var lo := 0
	var hi := WIDTH - 1
	if xz.x < lerpf(at(i, lo).x, at(i + 1, lo).x, f) - .0001 \
			or xz.x > lerpf(at(i, hi).x, at(i + 1, hi).x, f) + .0001:
		return -INF
	while hi - lo > 1:
		var middle := (hi + lo) >> 1
		if xz.x < lerpf(at(i, middle).x, at(i + 1, middle).x, f):
			hi = middle
		else:
			lo = middle
	var a := at(i, lo)
	var c := at(i + 1, hi)
	var diag := a.lerp(c, f)
	var edge := c - at(i + 1, lo) if xz.x < diag.x else at(i, hi) - a
	return diag.y + (xz.x - diag.x) * edge.y / edge.x


func floor_point(i: int, offset: float) -> Vector3:
	var p := tread[i] + Vector3.RIGHT * offset
	p.y = ground(Vector2(p.x, p.z))
	return p


func guide(feet: Vector3, target: String) -> Vector3:
	if not feet.is_finite():
		return Vector3.INF
	var goal: int
	match target:
		"exit": goal = GATE
		"vein": goal = seam
		"spring": goal = SPRING
		_: return Vector3.INF
	# Depth is monotonic even round a hairpin. Give a little lead at a
	# bend without pointing across the lake or through the intervening rib.
	var here := clampi(roundi(row(feet.z)), GATE, SPRING)
	var ahead := 1 if absf(feet.x - tread[here].x) > 2. else 2
	return tread[here + clampi(goal - here, -ahead, ahead)]
