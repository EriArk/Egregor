# SPDX-License-Identifier: GPL-3.0-or-later
extends RefCounted
## A drowned bed and rolled stones from its weathered end. One indexed
## surface per distance band, with the same mineral finish as the quay.
const Profile = preload("profile.gd")
const Survey = Profile.Survey
const Land = Profile.Land
const K = preload("../nearshore_arch/joinery.gd")
const Granite = preload("../city_quay/stone.gd")
const Saltbush = preload("saltbush.gd")
const SEA := Profile.SEA
const Y := Vector3.UP
const WET := Color("243c41")
const SLATE := Color("536267")
const SHELL := Color("d4c09d")
# The outline precedes planting. Detail alternates with planting, so
# allow another four sets of leaves on top of those already emitted.
const SPARE_OUTLINE := 7 * Saltbush.SPRAY_FACES
const SPARE_DETAIL := 4 * Saltbush.LEAF_FACES
const RIB := 35 # Five sides, three courses of quads and a fractured cap.
const FLAKE := 15
const COBBLE := 15
const CHIP := 5

static func _point(data: K.Sheet, p: Vector3, n: Vector3, col: Color) -> void:
	data.vertices.append(p)
	data.normals.append(n.normalized())
	data.pigments.append(col)
	data.grain.append(Vector2(p.x + .41 * p.z, p.y - .83 * p.z) * .57)
	data.codes.append(Vector2(K.STONE, .69))

static func _triangle(data: K.Sheet, a: int, b: int, c: int) -> void:
	data.indices.append(a)
	data.indices.append(c)
	data.indices.append(b)

# Keep sharp normals across the joint, bedding plane and chipped upper edge.
static func _facet(data: K.Sheet, a: Vector3, b: Vector3, c: Vector3, d: Vector3, dye: Color) -> void:
	var n := (b - a).cross(c - a).normalized()
	var base := data.vertices.size()
	_point(data, a, n, dye)
	_point(data, b, n, dye)
	_point(data, c, n, dye)
	_triangle(data, base, base + 1, base + 2)
	if c != d:
		_point(data, d, n, dye)
		_triangle(data, base, base + 2, base + 3)

# The straight side at x=0 is the fracture. The other four edges retreat
# unevenly into the rock. All upper courses lie inside the buried footprint.
static func _block(data: K.Sheet, land: Profile, joint: Vector2, run: Vector2,
		side: Vector2, lift: float, key: int, flake := false) -> void:
	var outline := [
		Vector2(0., -.78 + .19 * Survey.grain(key, 0, 22)),
		Vector2(.61 + .19 * Survey.grain(key, 1, 22), -1.),
		Vector2(1., .34 * Survey.grain(key, 2, 22)),
		Vector2(.64 + .22 * Survey.grain(key, 3, 22), .81 + .17 * Survey.grain(key, 4, 22)),
		Vector2(0., .76 + .22 * Survey.grain(key, 5, 22))
	]
	var heart := joint + run * .38 + side * (.14 * Survey.grain(key, 6, 22))
	var bounds := Rect2(heart, Vector2.ZERO)
	var foot := PackedVector3Array()
	for uv: Vector2 in outline:
		var p := joint + run * uv.x + side * uv.y
		bounds = bounds.expand(p)
		foot.append(Land.point(p, SEA - 4.7))
	if not land.clear(bounds.grow(.01)):
		return
	var dip := .58 + .42 * Survey.grain(key, 1, 15)
	var cant := .26 * Survey.grain(key, 2, 15)
	var peak := Land.point(heart, SEA + lift * (.99 - .27 * dip))
	var lip := PackedVector3Array()
	var shelf := PackedVector3Array()
	var rim := PackedVector3Array()
	for i in 5:
		var uv: Vector2 = outline[i]
		var p := Land.xz(foot[i])
		var chip := Survey.grain(key, i, 23)
		var top := SEA + lift * minf(1., .86 - dip * uv.x + cant * uv.y + .11 * chip)
		# A recessed dark seam beneath a sunlit step. At the freshly split
		# face the step pinches out, leaving the two sides of the cleft steep.
		var inset := .07 if uv.x == 0. else .29 + .13 * chip
		if not flake:
			lip.append(Land.point(p.lerp(heart, inset * .18), top - lift * (.58 + .09 * chip)))
			shelf.append(Land.point(p.lerp(heart, inset * .78), top - lift * (.44 + .08 * chip)))
		rim.append(Land.point(p.lerp(heart, inset), top))
	var mineral: Color = Granite.GNEISS[key % Granite.GNEISS.size()]
	var bed := SLATE.lerp(mineral, .54 + .24 * cant)
	var cap := mineral.lerp(SHELL, .28 + .16 * Survey.grain(key, 3, 15))
	for i in 5:
		var k := (i + 1) % 5
		var dry := smoothstep(.04, .55, (rim[i].y + rim[k].y) * .5 - SEA)
		var face := WET.lerp(bed, .26 if i == 4 else .33 + .65 * dry)
		if flake:
			_facet(data, foot[i], foot[k], rim[k], rim[i], face)
		else:
			_facet(data, foot[i], foot[k], lip[k], lip[i], WET)
			_facet(data, lip[i], lip[k], shelf[k], shelf[i], bed.lerp(cap, .51 * dry))
			_facet(data, shelf[i], shelf[k], rim[k], rim[i], face)
		var light := cap.lightened(.08 + .08 * Survey.grain(key, i, 24))
		_facet(data, peak, rim[i], rim[k], rim[k], bed.lerp(light, .31 + .69 * dry))

static func tongues(data: K.Sheet, land: Profile, cut: Profile.Cut, j: int, limit: int) -> void:
	var stop := limit - 3 * SPARE_OUTLINE
	if data.indices.size() + 3 * RIB > stop:
		return
	var exposed := 1. - smoothstep(.04, .55, cut.shelter)
	var strike := cut.wet.rotated(.73 * Survey.grain(j, 20, 4) + .29 * cut.drift)
	var side := strike.orthogonal() + strike * (.38 * Survey.grain(j, 1, 5))
	var scale := clampf(cut.span * .117, .62, 1.48) * (.87 + .19 * exposed)
	var lift := minf(.84, .48 + .24 * exposed + .14 * Survey.grain(j, 2, 5))
	var shore := cut.a.lerp(cut.b, .5 + .26 * Survey.grain(j, 3, 5))
	# A joint may be buried by the beach, washed through, or isolated as
	# a skerry. The oblique break is shared by the two differently tilted beds.
	var joint := shore + cut.wet * scale * (.62 + 1.21 * Survey.grain(j, 4, 5))
	var gap := .038 + .47 * smoothstep(-.48, .94, Survey.grain(j, 5, 5))
	var key := j * 5
	var back := scale * (1.52 + .53 * Survey.grain(j, 6, 5))
	_block(data, land, joint - strike * gap, -strike * back, -side * scale, lift, key)
	if data.indices.size() + 3 * RIB > stop:
		return
	var length_m := scale * (1.18 + .51 * Survey.grain(j, 7, 5))
	var width := scale * (.79 + .21 * Survey.grain(j, 8, 5))
	var outer := joint + strike * gap + side * (.41 * scale * Survey.grain(j, 9, 5))
	_block(data, land, outer, strike * length_m, side * width,
			lift * (.75 + .22 * Survey.grain(j, 10, 5)), key + 1)
	# A shed flake can sit against the shoulder or just clear of it.
	if cut.span > 7. and data.indices.size() + 3 * FLAKE <= stop:
		var flank := 1. if cut.drift > 0. else -1.
		var chip := joint + side * (flank * scale * (1.17 + .36 * Survey.grain(j, 11, 5)))
		chip += strike * (scale * Survey.grain(j, 12, 5))
		var axis := strike.rotated(.58 * Survey.grain(j, 13, 5))
		_block(data, land, chip, axis * scale, axis.orthogonal() * (.43 * scale), lift * .48, key + 2, true)

# The parent cobble has a worn shoulder. Small fragments keep just the
# broken rim and an off-centre crown, with the same buried contact.
static func _stone(data: K.Sheet, p: Vector3, up: Vector3, radius: float,
		yaw: float, colour: Color, key: int, chip: bool) -> void:
	var long := Vector3(cos(yaw), 0., sin(yaw)).slide(up).normalized()
	var short := up.cross(long)
	var ratio := .69 + .23 * Survey.grain(key, 1, 31)
	var rise := minf(.38, radius * (.49 + .16 * Survey.grain(key, 2, 31)))
	var lean := .27 * Survey.grain(key, 3, 31)
	var base := data.vertices.size()
	_point(data, p + up * rise + long * radius * lean, up, colour.lightened(.15))
	for k in 5:
		var angle := k * TAU / 5. + .19 * Survey.grain(key, k, 32)
		var out := long * cos(angle) + short * sin(angle)
		var spread := radius * (.95 + .14 * Survey.grain(key, k, 33))
		var edge := (long * cos(angle) + short * (ratio * sin(angle))) * spread
		if chip:
			_point(data, p + edge - up * (.13 * radius), out + up * .37, colour.darkened(.31))
		else:
			_point(data, p + edge - up * (.04 + .38 * rise), out, colour.darkened(.48))
			var shoulder := p + edge * .72 + up * rise * (.57 + .23 * sin(angle + yaw))
			_point(data, shoulder, up + out * .89, colour)
	var stride := 1 if chip else 2
	for k in 5:
		var a := base + 1 + stride * k
		var b := base + 1 + stride * ((k + 1) % 5)
		if chip:
			_triangle(data, base, a, b)
		else:
			_triangle(data, a, b, b + 1)
			_triangle(data, a, b + 1, a + 1)
			_triangle(data, base, a + 1, b + 1)

static func _roll(data: K.Sheet, land: Profile, cut: Profile.Cut, q: Vector2,
		radius: float, yaw: float, key: int, chip: bool) -> bool:
	# Bound the tilted rim as well as the crown. Sample every fragment
	# separately so a pocket can straddle the diagonal of the tidal cell.
	if not land.clear(Rect2(q, Vector2.ZERO).grow(radius * 1.2 + .06)):
		return false
	var y := cut.swash(q)
	var up := cut.normal
	if not is_finite(y):
		y = land.height(q)
		if not is_finite(y):
			return false
		up = land.slope(q, y, radius)
	if y < SEA - .025 or y > SEA + 2.3 or up.y < .81:
		return false
	var mineral: Color = Granite.GNEISS[key % Granite.GNEISS.size()]
	var dry := mineral.lerp(SHELL, .28 + .24 * Survey.grain(key, 4, 36))
	var colour := SLATE.lerp(dry, smoothstep(.02, .66, y - SEA + radius * .24))
	_stone(data, Land.point(q, y), up, radius, yaw, colour, key, chip)
	return true

static func berm(data: K.Sheet, land: Profile, cut: Profile.Cut, j: int, limit: int) -> void:
	var stop := limit - 3 * SPARE_DETAIL
	var along := cut.a.direction_to(cut.b)
	var lee := smoothstep(.12, .85, cut.shelter)
	var pockets := 2 if cut.span > 8. + 3. * Survey.grain(j, 7, 39) else 1
	for group in pockets:
		if data.indices.size() + 3 * (COBBLE + 2 * CHIP) > stop:
			return
		var seed_id := j * 2 + group
		var t := (.5 + group + .27 * Survey.grain(seed_id, 1, 39)) / pockets
		if cut.drift < 0.:
			t = 1. - t
		# The fine drift runs farther up a sheltered beach. The coarser
		# fragments pile around the first heavy stone, down-current of it.
		var back := 1.35 + 1.51 * lee + 1.07 * Survey.grain(seed_id, 3, 39)
		var waterline := cut.a.lerp(cut.b, t)
		var centre := waterline - cut.wet * back
		# A narrow triangle may end before the walking survey starts.
		# Shorten the setback within that cut, never extrapolate its slope.
		if not is_finite(cut.swash(centre)) and not is_finite(land.height(centre)):
			centre = waterline - cut.wet * (.36 * back)
		var size := (.66 - .19 * lee) * (1. + .26 * Survey.grain(seed_id, 4, 39))
		var count := 5 + roundi(1.47 * Survey.grain(seed_id, 2, 39))
		var phase := PI * Survey.grain(seed_id, 5, 39)
		for i in count:
			var chip := i > 0
			if data.indices.size() + 3 * (CHIP if chip else COBBLE) > stop:
				return
			var key := seed_id * 7 + i
			var q := centre
			var radius := size
			if chip:
				var turn := phase + 2.4 * i + .61 * Survey.grain(key, 1, 36)
				var reach := size * (1.53 + .58 * Survey.grain(key, 2, 36))
				q += along * reach * (1.31 * cos(turn) + .48 * cut.drift)
				q -= cut.wet * reach * (.77 * sin(turn) + .15 * lee)
				radius = maxf(.08, size * (.57 - .064 * i + .145 * Survey.grain(key, 3, 36)))
			var yaw := along.angle() + .43 * cut.drift + .96 * Survey.grain(key, 5, 36)
			var placed := _roll(data, land, cut, q, radius, yaw, key, chip)
			if not placed and not chip:
				break
