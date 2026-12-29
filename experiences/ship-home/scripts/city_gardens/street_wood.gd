# SPDX-License-Identifier: GPL-3.0-or-later
extends "botany_mesh.gd"
## The three laterals and the leader share the skin of the trunk. Each
## crotch is an opening in the bole, with a raised lip and a shaded saddle.
var _base: Vector3
var _size: float
var _phase: float
var _bark: Color


func _init(kit: K) -> void:
	super(kit)


func _wood(p: Vector3, normal: Vector3, v: float, shade: float, run := 0.) -> int:
	var s := (p.y - _base.y + run) * .35
	var hue := _bark.lerp(Color("f2b673"), maxf(0., shade))
	return vertex(p, normal, hue.darkened(maxf(0., -shade)), Vector2(_phase + s, v))


# Six intervals around the trunk. Even stations run up the ridges between
# branches. Odd ones follow the underside and the inside of each joint.
func _ring(centre: Vector3, radius: float, rays: PackedVector3Array, tilt: float, shade: float) -> int:
	var first := k.sheet.vertices.size()
	for j in 7:
		var r := rays[j]
		var groove := .07 * sin(_phase + float(j % 6) * 2.0944)
		var prominence := tilt * (.32 if j % 2 else 1.)
		var p := centre + r * (_size * radius * (1. + groove + prominence))
		_wood(p, r + Y * prominence, j / 6., shade + groove + prominence * .12)
	return first


func _collar(path: PackedVector3Array, rays: PackedVector3Array, upper: bool) -> int:
	var first := k.sheet.vertices.size()
	for j in 7:
		var r := rays[j]
		var odd := j % 2 == 1
		var c := path[j]
		var rise := (.054 if odd else .041) if upper else (-.057 if odd else -.046)
		var radius := (.033 if odd else .027) if upper else (.049 if odd else .036)
		var bevel := .51 if upper else -.32
		var normal := r + Y * (bevel if odd else .04)
		var dye := (-.23 if upper else .11) if odd else -.041
		_wood(c + (Y * rise + r * radius) * _size, normal, j / 6., dye)
	return first


# Each fork has its own inclination. The lower diamond flows into the
# bearing wood, the upper half rolls over towards the new growth.
func _limb(diamond: Array[int], origin: Vector3, elbow: Vector3, end: Vector3, seam: float) -> void:
	var offset := Y.cross(elbow - origin).normalized()
	var knee := origin.lerp(elbow, .62) - (offset * .009 + Y * .004) * _size
	var last := diamond
	for step in 2:
		var p := knee if step == 0 else elbow
		var axis := (elbow - origin if step == 0 else end - knee).normalized()
		var side := offset.slide(axis).normalized()
		var down := side.cross(axis)
		var r := _size * (.029 if step == 0 else .018)
		var ring: Array[int] = []
		for j in 4:
			var angle := j * PI * .5 + step * .22
			var normal := down * cos(angle) + side * sin(angle)
			var at := p + normal * r * (1.09 if j == 0 else 1.)
			var ink := .036 - .061 * cos(angle) + .09 * sin(angle)
			ring.append(_wood(at, normal + axis * .18, seam + sin(angle) * r * .83,
					ink, p.distance_to(origin) * .52))
		for j in 4:
			var n := (j + 1) % 4
			tri(last[j], last[n], ring[n])
			tri(last[j], ring[n], ring[j])
		last = ring
	var bud := _wood(end, (end - elbow).normalized(), seam, .14, end.distance_to(origin) * .55)
	for j in 4:
		tri(last[j], last[(j + 1) % 4], bud)


func grow(foot: Vector3, h: float, phase: float, bark: Color, lean: Vector3, leader: Vector3,
		axes: PackedVector3Array, forks: PackedVector3Array, elbows: PackedVector3Array,
		tips: PackedVector3Array) -> void:
	_base = foot
	_size = h
	_phase = phase
	_bark = bark
	k.use(K.FRAME)
	# Walk the perimeter in the winding of BotanyMesh.stitch. Duplicate
	# only the last texture seam so bark never cuts across the entire bole.
	var rays := PackedVector3Array()
	var knots := PackedVector3Array()
	const ORDER := [0, 2, 1]
	for j in 3:
		var a: int = ORDER[j - 1]
		var b: int = ORDER[j]
		rays.append((axes[a] + axes[b]).normalized())
		rays.append(axes[b])
		knots.append(forks[a].lerp(forks[b], .5))
		knots.append(forks[b])
	rays.append(rays[0])
	knots.append(knots[0])
	var root := _ring(foot - Y * .034, .063, rays, .31, -.19)
	var heel := foot + (Y * .126 - lean * .009 + Y.cross(lean) * .005) * h
	var ankle := _ring(heel, .046, rays, .09, -.048)
	var low := _collar(knots, rays, false)
	var high := _collar(knots, rays, true)
	stitch(root, ankle, 6, true)
	stitch(ankle, low, 6, true)
	var ridge := k.sheet.vertices.size()
	for j in range(0, 7, 2):
		_wood(knots[j] + rays[j] * .036 * h, rays[j], j / 6., .087)
	for j in 3:
		var i := j * 2
		var b: int = ORDER[j]
		tri(low + i, low + i + 1, ridge + j)
		tri(low + i + 1, low + i + 2, ridge + j + 1)
		tri(ridge + j, high + i + 1, high + i)
		tri(ridge + j + 1, high + i + 2, high + i + 1)
		_limb([low + i + 1, ridge + j + 1, high + i + 1, ridge + j],
				forks[b], elbows[b], tips[b], (i + 1.) / 6.)
	var hook := foot + (Y * .658 - lean * .021 - Y.cross(lean) * .019) * h
	var neck := _ring(hook, .019, rays, .03, .11)
	stitch(high, neck, 6, true)
	var top := _wood(leader, (leader - hook).normalized(), .5, .14)
	for j in 6:
		tri(neck + j, neck + j + 1, top)

	k.use(K.CARVING)
	for j in 3:
		var ray := rays[j * 2]
		var run := .133 + .021 * cos(phase + j)
		var knee := foot + (ray * .075 + Y * .048 - Y.cross(ray) * .013) * h
		var toe := foot + ray * run * h - Y * .048
		stem(PackedVector3Array([heel + ray * .021 * h, knee, toe]),
				PackedFloat32Array([h * .028, h * .023, .031]), bark, 3, phase + j)
	k.use(K.FRAME)
