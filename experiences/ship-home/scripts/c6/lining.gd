# SPDX-License-Identifier: GPL-3.0-or-later
extends RefCounted
## C6 frame stations. The pannier yokes stop at |X|=1.735. Keep the
## inner wall inboard there. No cargo pod or dorsal fairing is habitable.
const Hull := preload("envelope.gd")
const F := preload("frames.gd")
const YOKES := [-3.88, -1.41, 1.06, 3.53]
const SILL := -1.32
const CROWN := .515
const RISER := -.93
const WEB := 1.68
const GIRDER := 1.59
const DOWN := Vector3.DOWN
const UP := Vector3.UP
const X := Vector3.RIGHT
const Z := Vector3.BACK


static func _side(p: Vector2, y: float, s: float) -> Vector3:
	return Vector3(s * p.x, y, p.y)


# Join the two flanks and their end cheeks. The transition above the
# workshop is shorter than its base: it begins aft of the interdeck well.
static func _belt(f: F, a: Array, y0: float, b: Array, y1: float, tone: Color) -> void:
	for s: float in [-1., 1.]:
		for i in range(1, a.size()):
			var wash := tone if i == 3 else tone.darkened(.07 if i % 2 else .14)
			f.face(_side(a[i - 1], y0, s), _side(a[i], y0, s),
				_side(b[i], y1, s), _side(b[i - 1], y1, s), -X * s, wash)
	for k: int in [0, -1]:
		f.face(_side(a[k], y0, -1.), _side(a[k], y0, 1.), _side(b[k], y1, 1.),
			_side(b[k], y1, -1.), Z if k == 0 else -Z, tone.darkened(.08))


static func workshop(f: F, sole: Array, lower: float, half: float,
		nose: float, aft: float, roof: float) -> void:
	var waist := [
		Vector2(1.275, -5.05), Vector2(1.53, -4.865), Vector2(WEB, -4.52),
		Vector2(WEB, 4.65), Vector2(1.55, 4.95), Vector2(1.30, 5.11),
	]
	var shoulder := [
		Vector2(half, nose), Vector2(half, -4.91), Vector2(half, -4.55),
		Vector2(half, 4.73), Vector2(1.54, 5.13), Vector2(1.29, 5.32),
	]
	var top := [Vector2(GIRDER, RISER), Vector2(GIRDER, 4.73),
		Vector2(1.48, 4.98), Vector2(1.21, 5.08)]
	_belt(f, sole, lower, waist, SILL, F.SLATE)
	_belt(f, waist, SILL, shoulder, roof, Color("c1c5bb"))
	_belt(f, [Vector2(half, aft), shoulder[3], shoulder[4], shoulder[5]],
		roof, top, CROWN, F.JADE)
	for i in top.size() - 1:
		f.face(_side(top[i], CROWN, -1.), _side(top[i], CROWN, 1.),
			_side(top[i + 1], CROWN, 1.), _side(top[i + 1], CROWN, -1.),
			DOWN, Color("a6b1aa") if i == 0 else F.SLATE)
	# Forward headliner is the bridge's physical underside. The inclined
	# step above the passage is the first face of the last belt.
	for s: float in [-1., 1.]:
		_bays(f, s, half, roof)
	_bulkhead(f, Vector3(0., SILL, -5.05), Vector3(0., roof, nose), Z)
	_bulkhead(f, Vector3(0., SILL, 5.11), Vector3(0., roof, 5.32), -Z)
	_headliner(f, roof, aft)


# Three long bays correspond to the real container locks. Continuous
# coamings protect the sockets. Inset keylines and paired rivets distinguish
# the two runs even with no equipment or signs installed.
static func _bays(f: F, s: float, half: float, roof: float) -> void:
	var foot := Vector3(s * WEB, SILL, 0.)
	var head := Vector3(s * half, roof, 0.)
	var up := foot.direction_to(head)
	var n := Z.cross(up) * s
	for z: float in YOKES:
		var a := foot + Z * z
		var b := head + Z * z
		f.rail(a, b, n, .184, .066, F.SLATE)
		f.stripe(a + up * .092, b - up * .092, n, .068, F.OXIDE, false, .068)
		for t: float in [.14, .86]:
			var p := a.lerp(b, t)
			f.stripe(p - up * .025, p + up * .025, n, .105, F.MILK, false, .070)
			f.stripe(p - up * .013, p + up * .013, n, .026, F.RUBBER, false, .072)
	for i in 3:
		var fore: float = YOKES[i] + .092
		var end: float = YOKES[i + 1] - .092
		var copper := F.HONEY if i == 1 else F.OXIDE
		var band := foot.lerp(head, .315)
		f.stripe(band + Z * fore, band + Z * end, n, .207, F.JADE)
		f.stripe(band + Z * fore + up * .122, band + Z * end + up * .122,
			n, .021, copper)
		for t: float in [.076, .885]:
			var p := foot.lerp(head, t)
			f.rail(p + Z * fore, p + Z * end, n, .108, .036, F.SLATE)
			f.stripe(p + Z * (fore + .045), p + Z * (end - .045), n,
				.024, F.SILVER if t < .5 else F.WARM, t > .5, .038)
		for j in 4:
			var pos := lerpf(fore, end, (j + .5) / 4.)
			var edge := Z * pos
			var a := foot.lerp(head, .47) + edge
			var b := foot.lerp(head, .778) + edge
			# Chamfered service blankets with a recessed perimeter seam.
			f.stripe(a, b, n, .528, Color("818e8a"))
			f.stripe(a + up * .014, b - up * .014, n, .501, F.MILK, false, .003)
			for k: float in [-.213, .213]:
				var p := a + Z * k + up * .050
				f.stripe(p, p + up * .017, n, .018, F.SLATE, false, .0045)
		for k in i + 1:
			var tab := band + Z * (fore + .125 + k * .09)
			f.stripe(tab - up * .061, tab + up * .061 + Z * .04, n, .044, copper, false, .003)


# No service gate through the stern plate. Raised pressings tie the end
# skins to the longitudinal rails without suggesting an interactive door.
static func _bulkhead(f: F, a: Vector3, b: Vector3, toward: Vector3) -> void:
	var up := a.direction_to(b)
	var inward := toward.slide(up).normalized()
	for t: float in [.12, .88]:
		var p := a.lerp(b, t)
		f.rail(p - X * 1.23, p + X * 1.23, inward, .152, .048, F.JADE, F.PAINT)
		f.stripe(p - X * .89, p + X * .89, inward, .029, F.WARM if t > .5 else F.HONEY, t > .5, .050)
	for i in range(-4, 5):
		var edge := X * (i * .261)
		f.rail(a.lerp(b, .215) + edge, a.lerp(b, .785) + edge,
			inward, .208, .042, F.SILVER if i % 2 else F.SLATE)
		var tip := a.lerp(b, .694) + edge
		f.stripe(tip, tip + up * .066, inward, .144, F.OXIDE if i % 2 else F.HONEY, false, .044)


static func _headliner(f: F, roof: float, aft: float) -> void:
	# The lift cut is on the starboard side. Its last 30 mm of headliner
	# carry neither lights nor longitudinal members.
	for x: float in [-1.488, -.39, 1.507]:
		var a := Vector3(x, roof, -5.09)
		var b := Vector3(x, roof, aft - .055)
		f.rail(a, b, DOWN, .116, .047, F.SILVER)
		f.stripe(a + Z * .09, b - Z * .09, DOWN, .041, F.WARM, true, .049)
	for z: float in [-4.81, YOKES[0], -3.225, -2.014]:
		var p := Vector3(0., roof, z)
		var end := .066 if z > -3.16 else 1.408
		f.rail(p - X * 1.414, p - X * .465, DOWN, .106, .038, F.JADE, F.PAINT)
		f.rail(p - X * .315, p + X * end, DOWN, .106, .038, F.JADE, F.PAINT)
	for x: float in [-1.37, -.38, .38, 1.37]:
		var start := Vector3(x, roof, aft)
		var end := Vector3(x, CROWN, RISER)
		var n := DOWN.slide(start.direction_to(end)).normalized()
		f.rail(start, end, n, .085, .035, F.SILVER)
		f.stripe(start.lerp(end, .24), start.lerp(end, .76), n, .033, F.HONEY, false, .037)
	# The overhead rail and cassettes dogleg round the tall aft sorter.
	for x: float in [-1.37, -.37, .37, 1.37]:
		var a := Vector3(x, CROWN, RISER)
		var b := Vector3(x, CROWN, 4.72 if x < 0. else 1.89)
		f.rail(a, b, DOWN, .134, .071, F.SLATE)
		f.stripe(a + Z * .03, b - Z * .03, DOWN, .048, F.OXIDE, false, .073)
	for i in 6:
		for s: float in [-1., 1.]:
			if i >= 3 and s > 0.:
				continue
			var p := Vector3(.87 * s, CROWN, -.44 + i * .92)
			f.rail(p - Z * .435, p + Z * .435, DOWN, .813, .028, F.MILK, F.PAINT)
			f.stripe(p - Z * .358, p + Z * .358, DOWN, .172, F.SLATE, false, .030)
			f.stripe(p - Z * .339, p + Z * .339, DOWN, .105, F.WARM, true, .032)
			for j in 4:
				var vent := p + X * (s * .212) + Z * (.181 + j * .041)
				f.stripe(vent - X * .056, vent + X * .056, DOWN, .018, F.SLATE, false, .031)


# Half sections from the centre post around starboard to the rear window.
# Indices 0..2 project the five real windscreen stays into the lining.
# Carry the exterior's five chords through the wrap. The side lights start
# above the cargo yoke (top .815); a full-width low side pane would cut it.
static func _glass(y: float, flank: float, s: float, aft: float) -> PackedVector3Array:
	var row := Hull.section(y, Hull.BRIDGE)
	var ring := Hull.contour(row)
	var bow := ring[18].z + .090
	var pitch := lerpf(.78, .60, (y - .45) / (1.47 - .45))
	var points := PackedVector3Array()
	for i in 3:
		points.append(Vector3(s * pitch * i, y, bow))
	for i in range(19, 24):
		var t := inverse_lerp(ring[18].x, ring[23].x, ring[i].x)
		var x := lerpf(2. * pitch, row.y - .13, t)
		points.append(Vector3(s * x, y, ring[i].z + .090))
	for z: float in [-4.13, -3.42, -2.71, -2.23]:
		points.append(Vector3(s * flank, y, z))
	points.append(Vector3(s * 1.605, y, -1.988))
	points.append(Vector3(s * 1.475, y, aft))
	points.append(Vector3(0., y, aft))
	return points


static func _roof(s: float) -> PackedVector3Array:
	var y := 1.77
	var row := Hull.section(y, Hull.BRIDGE)
	row.y -= .115
	row.z -= .15
	var ring := Hull.contour(row)
	var points := PackedVector3Array()
	for i in 3:
		points.append(Vector3(s * ring[18].x * i * .5, y, ring[18].z))
	for i in range(19, 24):
		points.append(Vector3(s * ring[i].x, y, ring[i].z))
	for z: float in [-4.13, -3.42, -2.71, -2.46]:
		points.append(Vector3(s * row.y, y, z))
	points.append(Vector3(s * ring[3].x, y, ring[3].z))
	points.append(Vector3(s * ring[5].x, y, ring[5].z))
	points.append(Vector3(0., y, ring[5].z))
	return points


static func _coaming(s: float, half: float, nose: float, aft: float, y: float) -> PackedVector3Array:
	var points := PackedVector3Array()
	for x: float in [0., .72, 1.39, half]:
		points.append(Vector3(x * s, y, nose))
	for z: float in [-4.99, -4.8, -4.6, -4.37, -4.13, -3.42, -2.71, -2.23, aft]:
		points.append(Vector3(half * s, y, z))
	points.append(Vector3(1.35 * s, y, aft))
	points.append(Vector3(0., y, aft))
	return points


static func _wrap(f: F, low: PackedVector3Array, high: PackedVector3Array,
		s: float, dye: Color, windows := 0) -> void:
	for i in low.size() - 1:
		var n := (low[i + 1] - low[i]).cross(UP) * s
		var glazed := windows == 2 or (windows == 1 and i < 8)
		f.face(low[i], low[i + 1], high[i + 1], high[i], n,
			Color.WHITE if glazed else dye, F.GLASS if glazed else F.PAINT)


static func _gasket(f: F, rim: PackedVector3Array, s: float, first: int,
		stop: int, width: float, tone: Color) -> void:
	for i in range(first, stop):
		var a := rim[i]
		var b := rim[i + 1]
		var n := a.direction_to(b).cross(UP) * s
		# A shallow rebate aft leaves the lifting column completely free.
		var depth := .014 if i >= 11 else .032
		f.rail(a, b, n, width, depth, F.RUBBER, F.PAINT)
		f.stripe(a, b, n, width * .29, tone, false, depth + .002)


static func bridge(f: F, half: float, nose: float, aft: float, y: float) -> void:
	for s: float in [-1., 1.]:
		var base := _coaming(s, half, nose, aft, y)
		var sill := _glass(Hull.BRIDGE[2].x, 1.685, s, aft)
		var belt := _glass(.835, 1.685, s, aft)
		var quarter := _glass(.94, 1.848, s, aft)
		var head := _glass(Hull.BRIDGE[3].x, 1.715, s, aft)
		var cap := _roof(s)
		var brow := PackedVector3Array()
		for i in head.size():
			var p := head[i].lerp(cap[i], .13)
			p.y = 1.535
			brow.append(p)
		_wrap(f, base, sill, s, F.JADE)
		_wrap(f, sill, belt, s, F.MILK, 1)
		_wrap(f, belt, quarter, s, F.SLATE, 1)
		_wrap(f, quarter, head, s, Color.WHITE, 2)
		_wrap(f, head, brow, s, F.JADE)
		_wrap(f, brow, cap, s, Color("d7ccaf"))
		for i in cap.size() - 1:
			f.triangle(Vector3(0., cap[0].y, -3.42), cap[i], cap[i + 1],
				DOWN, Color("d2d2c2"))
		_gasket(f, sill, s, 0, 8, .069, F.HONEY)
		_gasket(f, quarter, s, 8, 14, .062, F.SILVER)
		_gasket(f, head, s, 0, 14, .059, F.OXIDE)
		# One central spine. Reproduce the two slanting quarter posts and
		# three side stanchions on either side of the wraparound glazing.
		for i: int in [0, 1, 2, 4, 8, 9, 10, 11, 13]:
			if i == 0 and s < 0.:
				continue
			var width := .096 if i <= 2 else (.114 if i == 4 else .076)
			var axis := Z if i <= 2 else (Z - X * s).normalized()
			if i >= 8:
				axis = -X * s if i < 13 else -Z
			var start := sill[i] if i < 8 else quarter[i]
			var end := head[i]
			var depth := .014 if i >= 11 else .042
			if i == 8:
				# This jamb turns out above the load yoke before meeting
				# the side light. A straight stay would float off the sill.
				f.rail(sill[i], belt[i], axis, width, depth, F.SLATE)
				f.rail(belt[i], quarter[i], axis, width, depth, F.SLATE)
			var n := axis.slide(start.direction_to(end)).normalized()
			f.rail(start, end, n, width, depth, F.SLATE)
			f.stripe(start.lerp(end, .066), start.lerp(end, .934), n, width * .34,
				F.MILK if i == 4 else F.SILVER, false, depth + .002)
		for j in 3:
			var z := -4.13 + j * .71
			var n := -X * s
			var p := Vector3(s * 1.685, .658, z)
			f.rail(p, p + Z * .654, n, .15, .038, F.SLATE)
			f.stripe(p + Z * .03, p + Z * .624, n, .041, F.OXIDE, false, .04)
			for k in 3:
				var a := p + Z * (.072 + .057 * k)
				f.stripe(a - UP * .037, a + UP * .037 + Z * .019, n, .019, F.MILK, false, .042)
		_canopy(f, s, cap[0].y)


static func _canopy(f: F, s: float, y: float) -> void:
	# Keep the low brow clear of the forward sight lines. The wide roof
	# extrusion and twin stitched return rails follow the external spine.
	var n := Vector3.DOWN
	var start := Vector3(s * .485, y, -4.875)
	var end := Vector3(s * .485, y, -1.93)
	f.rail(start, end, n, .126, .064, F.JADE, F.PAINT)
	f.stripe(start + Z * .08, end - Z * .08, n, .029, F.HONEY, false, .066)
	for j in 3:
		var p := Vector3(s * .964, y, -4.29 + .885 * j)
		f.rail(p - Z * .393, p + Z * .393, n, .662, .034, F.MILK, F.PAINT)
		f.stripe(p - Z * .346, p + Z * .346, n, .15, F.RUBBER, false, .036)
		f.stripe(p - Z * .325, p + Z * .325, n, .083, F.WARM, true, .038)
		for k in 5:
			var a := p - Z * (.118 - .059 * k) + X * (.157 * s)
			f.stripe(a, a + X * (.088 * s), n, .021, F.SLATE, false, .036)
	if s > 0.:
		for j in 7:
			var p := Vector3(0., y, -4.64 + j * .408)
			f.rail(p - X * .416, p + X * .416, n, .381, .030,
				Color("a3b4ae") if j % 2 else F.SILVER, F.PAINT)
			for side: float in [-1., 1.]:
				var a := p + X * (.325 * side)
				f.stripe(a - Z * .133, a + Z * .133, n, .026, F.JADE, false, .032)
