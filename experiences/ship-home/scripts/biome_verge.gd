# SPDX-License-Identifier: GPL-3.0-or-later
extends RefCounted
## Soft growth in the gap between a cleared berth and the first tree roots.
## A runway stays free of solid obstacles. Low cuttings may reach back up to
## a drain or a kerb, never across the deck, the hoist or a survey station.
const Coast := preload("atlas_coast.gd")
const Watch := preload("overlook/site.gd")
const Hollow := preload("hollows/site.gd")
const District := preload("districts/survey.gd")
const PAD := Coast.PAD_FROM_CENTER
const STEPS := 45
const CUT := 9.20
const RAIL := Rect2(7.50, -4.64, 11.08, 9.28)
const NORTH_PATH := Rect2(-1.28, -21., 2.56, 11.95)
const GATE := Rect2(4.40, 2.21, 6.18, 4.42)
const HARBOUR := Rect2(-3.65, 8.40, 6.65, 13.0)
const EAST := Rect2(9.23, 7.40, 5.33, 2.23)
const BED := Rect2(-11.23, 1.24, 4.10, 3.43)
const LIMIT := 124


static func stakes(seed_id: int) -> Dictionary:
	var s := float(seed_id % 13) * .27
	return {"left": Vector3(-8.4+s, 0., -10.1), "right": Vector3(7.5+s, 0., -10.35)}


static func clear(p: Vector2, r: float, marks: Dictionary) -> bool:
	if p.length_squared() < (CUT+r)*(CUT+r) or District.reserved(p+PAD, r):
		return false
	if Watch.reserved(p, r) or Hollow.reserved(p, r):
		return false
	for shape: Rect2 in [RAIL, GATE, HARBOUR, EAST, NORTH_PATH, BED]:
		if shape.grow(r).has_point(p):
			return false
	for foot: Vector3 in marks.values():
		if p.distance_squared_to(Vector2(foot.x, foot.z)) < (.96+r)*(.96+r):
			return false
	return true


# A seed per berth. Never consume draws from tree placement, marks or towns.
# Three staggered sources share one low-density prefix. Curb, ditch and
# first undisturbed ground feed both plants and small chips of bedding.
static func measure(site) -> Array:
	var rng := RandomNumberGenerator.new()
	rng.seed = site.climate.tile_seed + 747
	var marks := stakes(site.climate.tile_seed)
	var cuttings: Array[Transform3D] = []
	var spill: Array[Transform3D] = []
	var wet: float = site.style.wet
	var turn := rng.randf() * TAU
	var occupied := {}
	for i in STEPS:
		var arc := turn + i * 2.399963
		var out := Vector2.from_angle(arc)
		var at: Vector2
		match i % 3:
			0:
				at = out * rng.randf_range(9.61, 10.84)
			1:
				out = Vector2(0., -1. if i % 2 == 0 else 1.)
				at = Vector2(rng.randf_range(8.87, 18.13), out.y*rng.randf_range(4.96, 5.49))
			_:
				at = out * rng.randf_range(11.65, 17.27)
		if not clear(at, .085, marks):
			continue
		var plane: Vector4 = site.shelf.planting_plane(PAD+at)
		if not plane.is_finite() or plane.w < -.29:
			continue
		var soak: float = site.shelf.cover_at(PAD+at, plane.w, plane.y)
		var row := out.orthogonal()
		if plane.y < .981:
			row = Vector2(-plane.z, plane.x).normalized()
		var mass := (.46+.24*wet) * rng.randf_range(.69, 1.32)
		var plants := clampf(.08+.34*wet+.63*soak-.11*float(i%3==1), .14, .91)
		var grove := rng.randf() < plants
		var count := 6 + rng.randi_range(0, 5)
		for j in count:
			var t := float(j)/count
			var blade := grove if j < 3 or rng.randf() < .68 else rng.randf() < plants
			var group := cuttings if blade else spill
			if group.size() >= LIMIT:
				continue
			var flank := -1. if j % 2 == 0 else 1.
			var p := at + row * (t*flank*(2.1 - .42*flank)+rng.randf_range(-.10,.10))
			p += out * (rng.randf_range(-.34, .39)+t*t*.62)
			var size := mass * lerpf(1., .29, t) * rng.randf_range(.73, 1.12)
			if not blade:
				size *= .64
			var reach := .72*size+.14 if blade else .78*size+.03
			var cell := Vector2i((p*4.).floor())
			if occupied.has(cell) or not clear(p, reach, marks):
				continue
			var q := p+PAD
			var hit: Vector4 = site.shelf.planting_plane(q)
			if not hit.is_finite() or hit.y < .918 or hit.w < -.30 or hit.w > 1.74:
				continue
			var n := Vector3(hit.x, hit.y, hit.z)
			var yaw := rng.randf()*TAU if blade else -row.angle()+rng.randf_range(-.46, .46)
			var b := Basis(Quaternion(Vector3.UP, n))*Basis(Vector3.UP, yaw)
			# Low, grazed tips along the sill. Scree lies flush with the
			# runoff. Increase height outside the trampled margin.
			var rise := minf(.41, size*.86) if blade else minf(.18, size*.66)
			if i % 3 != 2:
				rise *= .79
			var pose := Transform3D(b*Basis.from_scale(Vector3(size,rise,size)), Vector3(q.x,hit.w,q.y))
			if not blade and not site._supported(pose):
				continue
			group.append(pose)
			occupied[cell] = true
	return [cuttings, spill]
