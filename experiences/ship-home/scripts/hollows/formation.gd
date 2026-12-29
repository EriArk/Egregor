# SPDX-License-Identifier: GPL-3.0-or-later
extends RefCounted
## One continuous folded roof over a real recess. In this frame +Z points
## out of the hillside, X across it. The existing island is the walking floor.
const Surface := preload("../geodes/surface.gd")
const Site := preload("site.gd")
const N := 14
const ROCK := 0.
const INNER := 1.
const SAND := 2.
const ORE := 3.
const LEAF := 4.
const PETAL := 5.
const PAINT := 6.
const CHALK := 7.
const SHALE := 8.
const RIM := Site.RADIUS - .055
const UP := Vector3.UP
var stone := Surface.new()
var rng := RandomNumberGenerator.new()
var phase: float
var biome: String
var form: String
var split: bool
var table: bool
var height: float
var lean: float
var side: float
var summit: Vector3
var perches := PackedVector3Array()

func _init(entry: Dictionary) -> void:
	biome = entry.habitat.biome
	form = entry.land.form
	rng.seed = (entry.key + "/upper-spring/1").hash()
	phase = rng.randf_range(0., TAU)
	side = 1. if rng.randf() > .5 else -1.
	lean = side * rng.randf_range(.11, .25)
	split = form in ["spurs", "rift", "summit"]
	table = form in ["mesa", "delta"]
	height = rng.randf_range(3.46, 3.88) + (.26 if split else -.23 if table else 0.)
	_roof()
	_beds()
	_outcrops()
	_paving()

# An absolute limit, including tilted peaks. The survey can protect this
# silhouette with one small disc regardless of island, heading or stage.
static func fit(p: Vector3) -> Vector3:
	var foot := Vector2(p.x, p.z).limit_length(RIM)
	return Vector3(foot.x, p.y, foot.y)

func _arch(z: float, width: float, h: float, offset: float, code: float, value: float) -> int:
	var start := stone.points.size()
	var outside := code == ROCK
	for j in N + 1:
		var angle := j * PI / N
		var u := -cos(angle)
		var rise := pow(maxf(0., sin(angle)), .57 if table and outside else .81)
		var w := u * width + offset
		var joint := sin(angle * 5. + phase + z) * .054 + rng.randf_range(-.038, .038)
		var y := -.14 + (h + .14) * rise
		if outside:
			w += lean * rise + joint
			y += (joint * 2.1 + .26 * u * side) * rise
			if split:
				y -= .29 * exp(-u*u*18.)
		else:
			w += .31 * lean * rise + .59 * joint
			y += (.13 * side * u + joint) * rise
		var p := fit(Vector3(w, y, z + joint + .061 * sin(3. * angle + phase)))
		stone.vertex(p, Vector2(code, value), Vector2(rise, joint))
	return start

func _cap(row: int, at: Vector3, code: float) -> void:
	var centre := stone.vertex(at, Vector2(code, .25))
	for i in N:
		stone.triangle(row + i, row + i + 1, centre, true)
	stone.triangle(row + N, row, centre, true)

func _roof() -> void:
	# Cross the crest, turn under the brow, follow the passage inwards,
	# then round the first bend into shadow. No billboard over the opening.
	var rows: Array[int] = [
		_arch(-2.26, .48, height * .28, .0, ROCK, .60),
		_arch(-1.86, 1.28, height * .66, .05, ROCK, .82),
		_arch(-1.37, 1.76, height * .88, .0, ROCK, .99),
		_arch(-.78, 2.14, height * .96, .0, ROCK, .92),
		_arch(-.14, 2.21, height, .0, ROCK, 1.),
		_arch(.55, 2.16, height * .93, -.06, ROCK, .98),
		_arch(1.10, 1.91, 3.01, .0, ROCK, .84),
		_arch(1.49, 1.56, 2.71, -.02, ROCK, .81),
		_arch(1.62, 1.18, 2.36, -.04, INNER, .61),
		_arch(1.23, 1.16, 2.33, -.04, INNER, .43),
		_arch(.57, 1.13, 2.32, .01, INNER, .26),
		_arch(-.07, 1.03, 2.08, -.03, INNER, .13),
		_arch(-.73, .80, 1.83, -.18, INNER, .056),
		_arch(-1.23, .62, 1.51, -.34, INNER, .03),
		_arch(-1.57, .46, 1.20, -.51, INNER, .015),
	]
	for i in rows.size() - 1:
		for j in N:
			var a := rows[i] + j
			var b := rows[i + 1] + j
			stone.quad(a, a + 1, b + 1, b, true)
	_cap(rows.front(), Vector3(0., .32, -2.31), ROCK)
	_cap(rows.back(), Vector3(-.51, .47, -1.61), INNER)
	summit = stone.points[rows[4] + N / 2]

# Strata share a strike, but the ends shear and crumble independently.
# The broad contact faces belong to the actual visible stones.
func block(base: Vector3, size: Vector3, tilt: Vector2, code: float, solid: bool,
		tip := .73, edges := 7, fin := false) -> Vector3:
	var turn := rng.randf_range(-.44, .44)
	var tone := rng.randf_range(.84, 1.16)
	var corners := PackedVector2Array()
	for j in edges:
		var a := TAU * j / edges + turn + rng.randf_range(-.082, .082)
		corners.append(Vector2.from_angle(a) * rng.randf_range(.85, 1.04))
	var start := stone.points.size()
	var sharp := code == ORE
	# The pebble rim and thin ledges only need one ring at each end.
	var last := 1 if size.y < .23 or tip > .91 else 2
	for k in last + 1:
		var f := .0 if k == 0 else 1. if k == last else .71 if sharp else .61
		var scale := 1. if k == 0 else tip if k == last else .95
		for j in edges:
			var q := corners[j] * scale
			var w := q.x * size.x + tilt.x * f
			var d := q.y * size.z + tilt.y * f
			var y := size.y * f + (.06 * q.x * side + rng.randf_range(-.036, .036)) * size.y * f
			var p := fit(base + Vector3(w, y, d))
			# These veins continue down through the roof. Give the
			# exposed tips inside the same shade as the arch below.
			var pigment := Vector2(code, tone)
			if fin:
				var exposure := smoothstep(1.81, 2.83, p.y)
				var twilight := .12 + .16 * smoothstep(-.34, .85, p.z)
				pigment = Vector2(INNER, twilight).lerp(pigment, exposure)
			stone.vertex(p, pigment, Vector2(f, turn))
		if k > 0:
			stone.join(start + (k - 1) * edges, start + k * edges, edges, solid)
	var top := fit(base + Vector3(tilt.x, size.y, tilt.y))
	var centre := stone.vertex(top, Vector2(code, tone), Vector2(1., turn))
	for j in edges:
		stone.triangle(start + last * edges + j, centre, start + last * edges + (j + 1) % edges, solid)
	if base.y > .0:
		for j in range(2, edges):
			stone.triangle(start, start + j - 1, start + j, solid)
	return top

func _beds() -> void:
	for direction: float in [-1., 1.]:
		var tall := side == direction
		for i in 4:
			var z := -1.29 + .66 * i
			var x := direction * (1.57 if i == 0 else 1.85)
			var y := rng.randf_range(1.7, 2.64) + (.41 if tall else 0.)
			var base := Vector3(x, -.15, z)
			var skew := Vector2(direction * -.25, -.066)
			if table:
				for k in 3:
					var cap := block(base + UP * (k * y * .29),
							Vector3(.5 - .046 * k, y * .36, .63), skew, ROCK, true, .93)
					if k == 2:
						perches.append(cap)
			else:
				perches.append(block(base, Vector3(.49, y, .56), skew, ROCK, true))
		var point := Vector3(1.51 * direction, -.18, 1.12)
		var pillar := 2.42 if direction < 0. else 1.32
		perches.append(block(point, Vector3(.48, pillar, .52), Vector2(.11 * direction, -.02),
				ROCK, true, .9))
		# Roof fins, worn benches or split summits change the silhouette.
		for i in (4 if split else 2):
			var d := -.82 + .43 * i
			var crest := height * (.98 if tall else .81) + rng.randf_range(-.1, .2)
			if split:
				crest += .87 - .26 * absf(i - 1.)
			var w := direction * (1.16 + d * .33)
			var origin := Vector3(w, .61, d)
			var size := Vector3(.52, crest - origin.y, .53)
			perches.append(block(origin, size, Vector2(lean * 1.32, .08),
					ROCK, true, .44 if split else .86, 7, true))
	for i in 8:
		var a := rng.randf_range(.0, TAU)
		var foot := Vector3(cos(a) * 2.09, -.16, sin(a) * 2.09)
		if foot.z > .75:
			continue
		block(foot, Vector3(.36, rng.randf_range(.45, 1.13), .53), Vector2.ZERO, ROCK, true)

func _outcrops() -> void:
	for i in (9 if biome == "prism" else 5):
		var a := TAU * i / 5.
		var base := summit + Vector3(.37 * cos(a), -.39, .36 * sin(a))
		var h := rng.randf_range(.67, .94) * (1.53 if biome == "prism" else 1.)
		block(base, Vector3(.16, h, .14), Vector2(.21 * cos(a), .22 * sin(a)),
				ORE, false, .083, 5)
	for bank: float in [-1., 1.]:
		for i in 5:
			var h := rng.randf_range(.30, .76)
			var p := Vector3(bank * rng.randf_range(1., 1.44), .05, rng.randf_range(.58, 1.27))
			block(p - UP * .16, Vector3(.12, h, .105), Vector2(-bank * .125, .09),
					ORE, false, .14, 5)
	# Naturally lit seams recede around the turn, beyond the standing point.
	for i in 12:
		var r := rng.randf_range(.036, .084)
		var q := Vector3(rng.randf_range(-.81, -.18), -.12, rng.randf_range(-1.47, -1.17))
		block(q, Vector3(r, r * rng.randf_range(3., 7.), r), Vector2(.056, .0),
				ORE, false, .1, 4)

func _paving() -> void:
	# Lower the visible threshold into the same 28 mm reveal as the pad.
	# The motor still walks the original level island collider throughout.
	# Carry the dark silt up to the side walls inside the arch.
	var rows := [Vector3(-.47, .87, -1.51), Vector3(-.14, 1.17, -.57),
			Vector3(-.07, 1.39, .31), Vector3(-.12, 1.38, 1.38),
			Vector3(-.07, .78, 2.79), Vector3(.0, .84, 4.06),
			Vector3(-.84, .81, 5.40), Vector3(-2.23, .73, 6.17),
			Vector3(-3.88, .69, 6.56)]
	var before := -1
	for i in rows.size():
		var q: Vector3 = rows[i]
		var next: Vector3 = rows[mini(i + 1, rows.size() - 1)]
		var prev: Vector3 = rows[maxi(0, i - 1)]
		var across := Vector2(next.z - prev.z, prev.x - next.x).normalized()
		var row := stone.points.size()
		for j in range(-2, 3):
			var t := j * .5
			var p := Vector2(q.x, q.z) + across * (q.y * t + rng.randf_range(-.07, .07))
			var h := (-.022 if i <= 3 else -.034) if absi(j) == 2 else -.018
			stone.vertex(Vector3(p.x, h, p.y), Vector2(SAND, t), Vector2(minf(1., .08 + i * .22), .0))
			if before >= 0 and j < 2:
				var k := j + 2
				stone.quad(before + k, before + k + 1, row + k + 1, row + k, false)
		before = row
