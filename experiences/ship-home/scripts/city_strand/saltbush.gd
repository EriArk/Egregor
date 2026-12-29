# SPDX-License-Identifier: GPL-3.0-or-later
extends "../city_gardens/botany_mesh.gd"
## Sea kale, sedge and wind-pruned saltbush. The rosette stays at a
## distance while the inner leaves and flowering stalks fall away.
const Profile = preload("profile.gd")
const Land = Profile.Land
const Survey = Profile.Survey
const SHADE := Color("254e42")
const SEA_GREEN := Color("80bc95")
const SAGE := Color("a6b86e")
const STRAW := Color("dfb66b")
const SPRAY_FACES := 28
const LEAF_FACES := 31

func _init(bench: K) -> void:
	super(bench)

func bank(land: Profile, cut: Profile.Cut, j: int, budget: Vector2i) -> void:
	var along := cut.a.direction_to(cut.b)
	var side := .5 + .23 * Survey.grain(j, 13, 10)
	var back := 9.4 + 8.5 * clampf(cut.shelter, 0., 1.) + 4.8 * Survey.grain(j, 14, 10)
	var start := cut.a.lerp(cut.b, side) - cut.wet * back
	var axis := along.rotated(.39 * Survey.grain(j, 15, 10))
	drift(land, start, axis, j, cut.shelter, budget)

func drift(land: Profile, p: Vector2, axis: Vector2, j: int, shelter: float,
		budget: Vector2i, saddle := false) -> void:
	var count := 5 + roundi(1.7 * Survey.grain(j, 6, 41))
	var wind := axis.orthogonal()
	var wax := clampf(.56 * shelter + .24 * Survey.grain(j, 8, 41), 0., 1.)
	var light := SAGE.lerp(SEA_GREEN, wax)
	var deep := SHADE.lerp(Color("61642e"), .39 * (1. - wax))
	for i in count:
		if k.sheets[K.FRAME].indices.size() + 3 * SPRAY_FACES > budget.x:
			break
		var key := j * 10 + i
		var t := 2. * i / (count - 1) - 1.
		var q := p + axis * (1.02 * t * count + .44 * Survey.grain(key, 1, 42))
		q += wind * (1.54 * t * t + 1.26 * Survey.grain(key, 2, 42))
		var size := 1.35 - .52 * t * t + .22 * Survey.grain(key, 3, 42)
		if not land.clear(Rect2(q, Vector2.ZERO).grow(1.96 * size)):
			continue
		var y := land.height(q)
		if not is_finite(y) or y < Profile.SEA + .61 or (not saddle and y > Profile.SEA + 6.7):
			continue
		var normal := land.slope(q, y, .57 * size)
		if normal.y < .78:
			continue
		var phase := Survey.grain(key, 4, 42) * PI
		var bearing := axis.angle() + .61 * phase
		var windward := direction(bearing)
		var sedge := sin(phase + float(j)) < -.23 or saddle
		var dry := .5 + .5 * cos(phase * 2.1 + j)
		var pale := Color("84c5ac").lerp(Color("c1d375"), dry)
		var dye := light.lerp(pale, .72).lerp(STRAW, .37 * dry if sedge else .045)
		var root := deep.lerp(Color("224c51"), .56 if not sedge else .18)
		k.frame = Transform3D(Basis(Quaternion(Y, normal)), Land.point(q, y))
		k.use(K.FRAME)
		_fan(windward, size, root, dye, phase, sedge)
		if k.sheets[K.CARVING].indices.size() + 3 * LEAF_FACES > budget.y:
			continue
		k.use(K.CARVING)
		var rooted := -Y * .048
		for n in 3:
			var out := direction(bearing + n * GOLDEN + phase)
			var reach := out * (.23 + .07 * n) + windward * .07
			reach += Y * ((.87 if sedge else .66) - .09 * n)
			var tip := dye.lerp(STRAW, .68) if n == 2 and dry > .73 else dye.lightened(.13)
			blade(rooted, reach * size, size * (.044 if sedge else .106),
					.08 * size, root, tip)
		if (key + j) % 3 != 0:
			var colour := Color("e9c882") if sedge else Color("e38170").lerp(Color("d3a4d6"),wax)
			_spike(windward, size, phase, colour, root.lerp(dye, .57), sedge)
		else:
			# Younger rosettes grow on the sheltered side of a common root.
			var bud := -windward * .29 * size - Y * .075
			for n in 3:
				var v := direction(bearing + 1.4 + 1.29 * n)
				blade(bud, (v * .38 + Y * (.4 - .065 * n)) * size,
						size * .07, size * .085, root, dye)


# Eight bent leaves and a folded heart stay at a distance. The lee leaves
# spread lower. No opaque mound to show through a gap between the blades.
func _fan(wind: Vector3, size: float, root: Color, tip: Color, phase: float, sedge: bool) -> void:
	for n in 8:
		var spin := n * GOLDEN + phase
		var out := direction(spin)
		var lee := out.dot(wind)
		var lift := .5 + .5 * sin(phase + n * 1.83)
		var spread := (.43 + .24 * lift + .09 * lee) * (.84 if sedge else 1.)
		var wide := (.031 if sedge else .077) * (1. + .53 * lift)
		var high := (.34 + .32 * lift if sedge else .24 + .18 * lift) - lee * .074
		var foot := out * (.13 if sedge else .051) - Y * .082
		var knee := foot + out * (spread * .36) + Y * (high * .75 + .068)
		var side := Y.cross(out)
		var heel := foot + out * spread * .74 + Y * (high + .079) + wind * .046
		var top := foot + out * spread + Y * high + wind * .117 + side * (.14 * sin(phase + spin * 1.55))
		var normal := Y - out * .56
		var fold := side * wide + Y * (.36 * wide * sin(spin))
		var a := vertex(foot * size, normal - out * .49, root)
		var b := vertex((knee + fold) * size, normal + side * .49, root.lerp(tip, .63))
		var c := vertex((knee - fold) * size, normal - side * .61, root.lerp(tip, .34))
		var d := vertex((heel + fold * .57) * size, Y + side * .27, tip.lightened(.12 * lift))
		var e := vertex(top * size, Y + out * .64 - side * .37, tip)
		tri(a, c, b)
		tri(c, d, b)
		tri(c, e, d)
	blade(-Y * .056, (wind * .14 + Y * (.76 if sedge else .54)) * size,
			.06 * size, .029 * size, root, tip)


# Cross the stem strips to keep them visible from the side. Kale carries
# a warm throat and six petals. Sedge carries a narrow dry seed head.
func _spike(wind: Vector3, size: float, phase: float, colour: Color, stem: Color, sedge: bool) -> void:
	var start := -Y * .065
	var head := (Y * ((.91 if sedge else .67) + .15 * sin(phase)) + wind * .11) * size
	var axis := start.direction_to(head)
	var outward := axis.cross(wind).normalized()
	for side: Vector3 in [outward, axis.cross(outward)]:
		var edge := side * (.012 * size)
		var n := axis.cross(side)
		var a := vertex(start + edge, n, stem.darkened(.25))
		var b := vertex(start - edge, n, stem.darkened(.25))
		var c := vertex(head - edge * .71, n, stem)
		var d := vertex(head + edge * .71, n, stem.lightened(.21))
		tri(a, b, c)
		tri(a, c, d)
	if not sedge:
		var face := (Y + wind * .57).normalized()
		var gold := Color("ffcc63")
		var eye := vertex(head + face * (.077 * size), face, gold.lightened(.3))
		var core := vertex(head, face, gold)
		for n in 6:
			var ray := outward.rotated(face, n * TAU / 6. + phase)
			var side := face.cross(ray)
			var rim := head + (ray * .068 + face * .059) * size
			var tip := head + (ray * (.116 + .021 * sin(n + phase)) + face * .093) * size
			var a := vertex(rim - side * .042 * size, face - ray * .68, colour.darkened(.13))
			var b := vertex(rim + side * .042 * size, face - ray * .77, colour)
			var c := vertex(tip, face - ray * .14, colour.lightened(.42))
			tri(core, a, b)
			tri(a, c, b)
			if n % 2 == 0:
				tri(eye, b, a)
		return
	var bottom := vertex(head, -axis, colour.darkened(.39))
	var top := vertex(head + axis * size * (.245 if sedge else .145), axis, Color("fff0ad"))
	for i in 4:
		var side := outward.rotated(axis, i * TAU / 4. + phase)
		var at := head + (axis * (.073 + .022 * sin(phase+i)) + side * (.042 if sedge else .081)) * size
		vertex(at, side + Y * .27, colour)
	for i in 4:
		var a := top + 1 + i
		var b := top + 1 + (i + 1) % 4
		tri(bottom, b, a)
		tri(top, a, b)
