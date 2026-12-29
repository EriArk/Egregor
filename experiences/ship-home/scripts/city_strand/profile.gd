# SPDX-License-Identifier: GPL-3.0-or-later
extends RefCounted
## Outer shore in local metres. Never extrapolate the walking surface into
## the last three percent of a spoke. Cut the actual wet triangles instead.
const Survey = preload("../city_crags/survey.gd")
const Coast = Survey.Coast
const Site = Survey.Site
const Land = preload("../city_gardens/survey.gd")
const SEA := Coast.SEA_Y
const TOWN := Rect2(-161., -107., 296., 232.)
const FAIRWAY := Rect2(-64., 40., 80., 512.)

class Cut:
	var a: Vector2
	var b: Vector2
	var wet: Vector2
	var span := 0.
	var shelter: float
	var drift: float
	var face := PackedVector2Array()
	var normal: Vector3

	# The first point is alone on one side of the water plane. Keep
	# the longer cut if a spoke or the cell diagonal meets a gully.
	func accept(p: Vector3, q: Vector3, r: Vector3) -> void:
		var u := Land.xz(p.lerp(q, inverse_lerp(p.y, q.y, SEA)))
		var v := Land.xz(p.lerp(r, inverse_lerp(p.y, r.y, SEA)))
		var length_m := u.distance_to(v)
		if length_m <= span:
			return
		a = u
		b = v
		span = length_m
		wet = (b - a).orthogonal() / span
		var downhill := Land.xz((q - p) if p.y > SEA else (p - q))
		if wet.dot(downhill) < 0.:
			wet = -wet
		face = PackedVector2Array([Land.xz(p), Land.xz(q), Land.xz(r)])
		normal = (r - p).cross(q - p).normalized()
		var mid := (a + b) * .5
		# Match the lee in Headland.soundings and the set in city_strand.
		drift = sin(mid.dot(Vector2(.058, -.031)))
		shelter = .51 + .21 * sin(mid.dot(Vector2(.037, .042))) \
				+ .28 * cos(mid.dot(Vector2(-.017, .028))) - .135 * drift

	func triangle(p: Vector3, q: Vector3, r: Vector3) -> void:
		var first := p.y > SEA
		var second := q.y > SEA
		var third := r.y > SEA
		if first == second and second == third:
			return
		if second == third:
			accept(p, q, r)
		elif third == first:
			accept(q, r, p)
		else:
			accept(r, p, q)

	# Cobbles may sit in the swash, beyond the walking query. Only the
	# part inside the parent triangle has that triangle's slope.
	func swash(p: Vector2) -> float:
		if not Geometry2D.is_point_in_polygon(p, face):
			return -INF
		return SEA - (p - a).dot(Land.xz(normal)) / normal.y

var coast := Coast.new(true)
var keep: Array[Rect2] = []

func reserve(trail, layout: Dictionary) -> void:
	var plots := {}
	for plot: Rect2 in trail.gardens():
		plots[plot] = true
	for plot: Rect2 in layout.get("waterfront", []):
		plots[plot] = true
	keep = [TOWN, FAIRWAY]
	for plot: Rect2 in plots:
		if not TOWN.encloses(plot):
			keep.append(plot.grow(1.2))

func clear(box: Rect2) -> bool:
	for plot: Rect2 in keep:
		if plot.intersects(box, true):
			return false
	return true

func height(p: Vector2) -> float:
	return coast.shore_height(p, Site.RADIUS, Site.ANGLE, "ridge")

func slope(p: Vector2, y: float, d: float) -> Vector3:
	var east := height(p + Vector2(d, 0.))
	var south := height(p + Vector2(0., d))
	if not is_finite(east) or not is_finite(south):
		return Vector3.ZERO
	return Vector3(y - east, d, y - south).normalized()

func corner(j: int, row: int) -> Vector3:
	return coast.land_corner(j, row, Site.RADIUS, Site.ANGLE, "ridge")

func edge(j: int) -> Cut:
	var cut := Cut.new()
	var outer := Coast.Headland.RINGS
	var b := corner(j, outer)
	var c := corner(j + 1, outer)
	# Don't follow backwaters into the island. In most bays just the
	# final two triangles meet the sea. Use exactly the terrain diagonal.
	for i in range(outer - 1, outer - 4, -1):
		var a := corner(j, i)
		var d := corner(j + 1, i)
		cut.triangle(a, b, c)
		cut.triangle(a, c, d)
		if a.y > SEA and d.y > SEA:
			break
		b = a
		c = d
	return cut
