# SPDX-License-Identifier: GPL-3.0-or-later
extends RefCounted
## Botanical surfaces in the current Joinery frame. A continuous normal and
## vein colour can run across a branch, a leaf fold or a scalloped canopy.
## No cutouts, double walls or per-plant materials.
const K = preload("../nearshore_arch/joinery.gd")
const Y := Vector3.UP
const GOLDEN := 2.39996323
const HONEY := Color("ffcd57")
const TIPS := Color("d3eb79")
var k: K


func _init(bench: K) -> void:
	k = bench


static func direction(angle: float) -> Vector3:
	return Vector3(cos(angle), 0., sin(angle))


# Like Joinery.face, callers give right-handed coordinates. Reverse them
# once for the clockwise front of the shared, two-sided finish.
func tri(a: int, b: int, c: int) -> void:
	var data := k.sheet
	data.indices.append(a)
	data.indices.append(c)
	data.indices.append(b)


func vertex(p: Vector3, normal: Vector3, dye: Color, wood_uv := Vector2.INF) -> int:
	var data := k.sheet
	var at := k.frame * p
	var index := data.vertices.size()
	var bark := wood_uv.is_finite()
	data.vertices.append(at)
	data.normals.append(k.frame.basis * normal.normalized())
	data.pigments.append(dye)
	data.grain.append(wood_uv if bark else Vector2(at.x + .42 * at.z, at.y - .81 * at.z) * .74)
	data.codes.append(Vector2(K.WOOD if bark else K.LEAF, k.age))
	return index


func stitch(low: int, high: int, count: int, seam := false) -> void:
	for i in count:
		var j := i + 1 if seam else (i + 1) % count
		tri(low + i, low + j, high + j)
		tri(low + i, high + j, high + i)


# Transport the cross-section along the bend, so the furrows and the grain
# follow a fork without a seam at the elbow. Both ends lie in other solids.
func stem(path: PackedVector3Array, radii: PackedFloat32Array, dye: Color,
		sides: int, phase: float, wood := true) -> void:
	var across := K.span(path[0], path[1]).y
	var along := 0.
	var previous := 0
	# A whole number of wraps across the bole. Duplicate just the first
	# vertex with its other V, so the closing face has the same texel scale.
	# Fine twigs sample a narrow strip of grain instead of a full repeat.
	var seam := wood and radii[0] >= .091
	var wraps := maxf(1., roundf(TAU * radii[0] * .87))
	for i in path.size():
		var axis := (path[mini(i + 1, path.size() - 1)] - path[maxi(i - 1, 0)]).normalized()
		across = (across - axis * axis.dot(across)).normalized()
		if across.is_zero_approx():
			across = K.span(Vector3.ZERO, axis).y
		var other := axis.cross(across)
		if i > 0:
			along += path[i].distance_to(path[i - 1])
		var progress := float(i) / (path.size() - 1)
		var ring := k.sheet.vertices.size()
		var pigment := dye.darkened(.16 * (1. - progress)).lerp(Color("f5bf79"), .11 * progress)
		for j in sides + int(seam):
			var a := TAU * (j % sides) / sides + .16 * progress
			var groove := sin(3. * a + phase) * .64 + .36 * cos(5. * a - phase)
			var ray := across * cos(a) + other * sin(a)
			var at := path[i] + ray * radii[i] * (1. + groove * .109)
			var around := wraps * j / sides if seam else sin(a + .67) * radii[0] * 1.42
			var uv := Vector2(along * .35 + phase, around) if wood else Vector2.INF
			var ink := pigment.lerp(Color("4b2931"), maxf(0., -groove) * .31) if wood else pigment
			vertex(at, ray + axis * .095, ink.lightened(.105 * maxf(0., groove)), uv)
		if i > 0:
			stitch(previous, ring, sides, seam)
		previous = ring


# Four triangles, a raised midrib and two tilted shoulders. A drooping
# willow blade uses the outward vector for its face, not the sky.
func blade(root: Vector3, reach: Vector3, width: float, bow: float,
		base: Color, tip: Color, face := Y) -> void:
	var side := face.cross(reach).normalized()
	if side.is_zero_approx():
		side = K.span(Vector3.ZERO, reach).y
	var up := reach.cross(side).normalized()
	var knee := root + reach * .47 + up * bow
	var middle := base.lerp(tip, .49)
	var a := vertex(root, up, base)
	var b := vertex(knee + side * width, up + side * .61, middle)
	var c := vertex(knee + up * width * .37, up, middle.lerp(tip, .36))
	var d := vertex(knee - side * width, up - side * .61, middle.lerp(base, .21))
	var e := vertex(root + reach, up, tip)
	tri(a, c, b)
	tri(c, e, b)
	tri(a, d, c)
	tri(c, d, e)


# Broad sprays fork over a high shoulder and roll down at the outer edge.
# The short cuts between tips and an off-centre ridge break up the outline
# even when individual leaves have disappeared. Six triangles per scallop.
func spray(p: Vector3, out: Vector3, size: Vector3, deep: Color,
		light: Color, phase: float, count: int, slope := .0) -> PackedVector3Array:
	var side := Y.cross(out)
	var crown := p + Y * size.y - out * size.x * .18 + side * size.z * .08
	var top := vertex(crown, Y - out * .19, light)
	var base := vertex(p - Y * size.y * .64 - out * size.x * .15, -Y, deep)
	var inner := k.sheet.vertices.size()
	var tips := PackedVector3Array()
	for i in count:
		var a := (2 * i - .76) * PI / count + .09 * cos(i * 4.6 - phase)
		var radial := out * cos(a) + side * sin(a)
		var reach := out * (cos(a) * size.x) + side * (sin(a) * size.z)
		var y := .63 + .13 * sin(phase * 1.67 - 3. * a) + slope * cos(a) * .53
		var at := p + reach * (.54 + .081 * cos(phase + i)) + Y * size.y * y
		vertex(at, radial * .69 + Y, deep.lerp(light, .81 + .08 * sin(phase + i * 5.)))
	var edge := k.sheet.vertices.size()
	for i in count * 2:
		var a := (i - .76) * PI / count + .09 * cos(i * 2.3 - phase)
		var radial := out * cos(a) + side * sin(a)
		var reach := out * (cos(a) * size.x) + side * (sin(a) * size.z)
		var cut := i % 2 == 0
		var spread := (.72 if cut else 1.) + .067 * sin(3. * a + phase)
		var y := (.12 if cut else -.11) + .17 * sin(phase + 2. * a) + slope * cos(a)
		var at := p + reach * spread + Y * size.y * y
		var t := (.28 if cut else .53) + .09 * cos(phase + 3. * a)
		vertex(at, radial + Y * (.12 if cut else -.11), deep.lerp(light, t))
		if not cut:
			tips.append(at)
	for i in count:
		var a := inner + i
		var b := inner + (i + 1) % count
		var u := edge + i * 2
		var v := edge + ((i + 1) % count) * 2
		tri(top, a, b)
		tri(a, u, u + 1)
		tri(a, u + 1, b)
		tri(b, u + 1, v)
		tri(base, u + 1, u)
		tri(base, v, u + 1)
	return tips


# A raised pollen disk surrounded by cupped, rounded petals. The centre
# is part of the same opaque surface, with no decal to shimmer at distance.
func bloom(p: Vector3, normal: Vector3, radius: float, colour: Color,
		core: Color, phase: float, petals := 5, cup := .27) -> void:
	var u := K.span(Vector3.ZERO, normal).y
	var v := normal.cross(u)
	var centre := vertex(p + normal * (.31 * radius), normal, core.lerp(Color("ffefab"), .54))
	var rim := k.sheet.vertices.size()
	for i in petals:
		var a := phase + (i - .5) * TAU / petals
		var radial := u * cos(a) + v * sin(a)
		vertex(p + radial * radius * .29, normal + radial * .52, core)
	for i in petals:
		var a := phase + i * TAU / petals
		var radial := u * cos(a) + v * sin(a)
		var across := normal.cross(radial)
		var t := 1. + .064 * sin(i * 4.1 + phase)
		var side := across * radius * (2.03 / petals)
		var lift := cup + .08 * sin(phase + i * 2.4)
		var high := p + (radial * t + normal * lift) * radius
		var shoulder := high - radial * radius * .24 - normal * radius * .096
		var dye := colour.lightened(.06 * (i % 3))
		var face := normal - radial * lift
		var left := vertex(shoulder - side, face - across * .43, dye)
		var peak := vertex(high, face, dye.lightened(.29))
		var right := vertex(shoulder + side, face + across * .43, dye.lerp(colour, .47))
		var a0 := rim + i
		var a1 := rim + (i + 1) % petals
		tri(centre, a0, a1)
		tri(a0, left, right)
		tri(a0, right, a1)
		tri(left, peak, right)


# A plum-sized pear, with the stem entering the narrow shoulder.
func fruit(stalk: Vector3, radius: float, tint: Color, phase: float) -> void:
	var bottom := vertex(stalk - Y * 2.24 * radius, -Y, tint.darkened(.37))
	var neck := vertex(stalk, Y, tint.lerp(HONEY, .46))
	var first := k.sheet.vertices.size()
	for i in 4:
		var radial := direction(phase - i * PI * .5)
		var shade := tint.lerp(Color("b13a2f"), .44 + .31 * radial.x)
		vertex(stalk + (radial - Y * 1.46) * radius, radial - Y * .34, shade)
	for i in 4:
		var radial := direction(phase - i * PI * .5 - .32)
		vertex(stalk + (radial * .76 - Y * .51) * radius,
				radial + Y * .49, tint.lerp(HONEY, .47 - .24 * radial.x))
	stitch(first, first + 4, 4)
	for i in 4:
		var j := (i + 1) % 4
		tri(bottom, first + j, first + i)
		tri(neck, first + 4 + i, first + 4 + j)
