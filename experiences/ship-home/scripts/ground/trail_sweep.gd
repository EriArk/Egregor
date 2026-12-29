# SPDX-License-Identifier: GPL-3.0-or-later
extends RefCounted
## A short, reversible walk on the exact upper triangles borrowed by Ground.
## No PhysicsServer flush or ray past the upper rim onto the submerged shelf.
const Ground := preload("../frontier_ground.gd")
const Hollow := preload("../hollows/site.gd")
const Air := Ground.Airspace
const Survey := Air.District.Survey
const DOOR := Vector2(9.2, Ground.SPAWN.y)
const APRON := Vector2(5.6, 0.)
const BEACON := Vector2(10.55, 0.)
const STRIDE := 10.5
# ShipWalker has a .25 m radius and a 46 degree floor limit. Leave room
# for a turned shoulder, steering error and the footprint of a sloped step.
const MARGIN := .72
const UP := cos(deg_to_rad(34.))
const DRY := Ground.Footprint.DRY + .10
# Stay outside both survey action radii, even with the pilot off centre.
# The future street and its connecting ramp need additional room for rails.
const STAKE := 2.24 + MARGIN
const TOWN := 1.10
const QUAY := Rect2(8.1, -4.6, 10.7, 9.2)
static var _quay := QUAY.grow(MARGIN)
static var _bridge := Survey.LANDING.grow(TOWN)
static var _street := Survey.PARCEL.grow(TOWN)
static var _lift := Ground.Footprint.TONGUE.merge(Ground.Footprint.PLATFORM).grow(MARGIN)

var ground: Ground
var frame: Transform2D
var _inverse: Transform2D
var _hull: Rect2
var _obstacles := PackedVector3Array()
var _surface: Ground.Surface
var _air: Air

func _init(index: Ground, site: Dictionary, shore) -> void:
	ground = index
	_surface = ground._surface
	_air = ground._air
	frame = Transform2D(-site.yaw, Vector2(site.center.x, site.center.z))
	_inverse = frame.inverse()
	_hull = (Air.BISON if shore.hull.industrial else Air.WAYFARER).grow(MARGIN)
	# Allow for a future shuttle, a charter and both sets of quay fixtures.
	_obstacles.append(Vector3(-9., 3., 4.6 + MARGIN))
	_obstacles.append(Vector3(Hollow.CENTRE.x, Hollow.CENTRE.y, Hollow.RADIUS + MARGIN))
	for p: Vector3 in shore.marks.values():
		_obstacles.append(Vector3(p.x, p.z, STAKE))
	if shore.overlook:
		var p: Vector3 = shore.overlook.position
		_obstacles.append(Vector3(p.x, p.z, 4. + MARGIN))

# The host confirms the Ground verdict. Refuse a probe retained from the
# other hull or a different pose even if its spawn height happens to match.
func matches(site: Dictionary, heavy: bool) -> bool:
	if not site.get("feet") is PackedVector3Array or site.feet.size() != 4:
		return false
	var shoes := Ground.supports(heavy)
	for i in 4:
		var foot: Vector3 = site.feet[i]
		var xz := Vector2(foot.x, foot.z)
		if not foot.is_finite() or xz.distance_to(frame * shoes[i]) > .001 \
				or absf(ground.height(xz) - foot.y) > .001:
			return false
	var gate := Vector2(site.gate.x, site.gate.z)
	return gate.distance_to(frame * Ground.GATE) < .001 and absf(ground.height(gate) - site.gate.y) < .001

func current() -> bool:
	return _surface == ground._surface and _air == ground._air

# Separating axes of an inflated box and a segment, including tangencies.
static func _crosses(a: Vector2, b: Vector2, rect: Rect2) -> bool:
	if not rect.intersects(Rect2(a, b - a).abs(), true):
		return false
	var side := (b - a).orthogonal()
	return absf(side.dot(rect.get_center() - a)) <= side.abs().dot(rect.size) * .5

static func _near(a: Vector2, b: Vector2, x: float, z: float, radius: float) -> bool:
	var p := Vector2(x, z)
	return p.distance_squared_to(Geometry2D.get_closest_point_to_segment(p, a, b)) <= radius * radius

func obstructed(a: Vector2, b: Vector2) -> bool:
	var start := _inverse * a
	var end := _inverse * b
	if _crosses(start, end, _hull) or _crosses(a, b, _street) or _crosses(a, b, _bridge):
		return true
	# Walk directly out past the tongue, then skirt it on both legs.
	if _crosses(start, end, _lift) and not (a.is_equal_approx(frame * Ground.SPAWN) \
			and b.is_equal_approx(frame * DOOR)):
		return true
	# The only approach into the quay compound is its clear west lane.
	if _crosses(a, b, _quay) and not (a == APRON and b == BEACON):
		return true
	for p in _obstacles:
		if _near(a, b, p.x, p.y, p.z):
			return true
	return false

# A segment's midpoint fits the pre-expanded airspace bucket. All candidates
# within half a stride + MARGIN are present, including overlapping neighbours.
# These discs enclose the trunks, all stone LODs, crowns and active vents.
func _wild(a: Vector2, b: Vector2) -> bool:
	var key := Vector2i(((a + b) * (.5 / Air.CELL)).floor())
	if _air._cells.has(key):
		for p: Vector4 in _air._cells[key]:
			if _near(a, b, p.x, p.y, p.z + MARGIN):
				return true
	return false

# Intersect the centreline with the actual edges in the strip frame. Every
# change of slope occurs at such a crossing, including the fan diagonals.
static func _cut(a: Vector3, b: Vector3, half: float, cuts: PackedFloat32Array) -> void:
	if (a.z < 0.) == (b.z < 0.):
		return
	var x := lerpf(a.x, b.x, a.z / (a.z - b.z))
	if absf(x) < half:
		cuts.append(x + half)

func trace(a: Vector2, b: Vector2) -> PackedVector3Array:
	var empty := PackedVector3Array()
	var span := a.distance_to(b)
	if not current() or not is_finite(span) or span < .001 or span > STRIDE:
		return empty
	if obstructed(a, b) or _wild(a, b):
		return empty
	var mid := (a + b) * .5
	for p: Vector2 in [a, mid, b]:
		var hit := _surface.contact(p)
		if hit.w < DRY or hit.y < UP or not hit.is_finite():
			return empty
	var half := span * .5
	var reach := half + MARGIN + .003
	var edges := PackedVector2Array()
	var faces := _surface.neighbourhood(mid, reach, edges)
	# Avoid spending a frame on hundreds of tiny faces at a dense pole.
	# Other headings may still get round it. Never certify a partial sweep.
	if faces.is_empty() or faces.size() > 384:
		return empty
	var angle := -(b - a).angle()
	var strip := Rect2(-half, 0., span, 0.).grow(MARGIN)
	var turn := Transform2D(angle, Vector2.ZERO)
	for i in range(0, edges.size(), 2):
		if _crosses(turn * edges[i], turn * edges[i + 1], strip):
			return empty
	var plane := _surface.to_local(mid, angle)
	var vertices := _surface.vertices
	var indices := _surface.indices
	var cuts := PackedFloat32Array()
	for i in faces:
		var u := vertices[indices[i]]
		var v := vertices[indices[i + 1]]
		var w := vertices[indices[i + 2]]
		if u.y == v.y and v.y == w.y and w.y >= DRY:
			continue
		u = plane * u
		v = plane * v
		w = plane * w
		var low := u.min(v).min(w)
		var high := u.max(v).max(w)
		if low.x > strip.end.x or high.x < strip.position.x or low.z > MARGIN or high.z < -MARGIN:
			continue
		var normal := (w - u).cross(v - u).normalized()
		if not normal.is_finite():
			return empty
		if normal.y < UP or low.y < DRY:
			for point in Ground.Footprint._clip(u, v, w, strip):
				if normal.y < UP or point.y < DRY:
					return empty
		if low.z <= 0. and high.z >= 0.:
			_cut(u, v, half, cuts)
			_cut(v, w, half, cuts)
			_cut(w, u, half, cuts)

	# Supplied positions are field-local. The physical floor is above the
	# rendered mesh by Coast.GAP. Do not add the spawn's initial air gap.
	cuts.sort()
	var result := PackedVector3Array()
	var last := 0.
	for x in cuts:
		if x - last < .001 or span - x < .001:
			continue
		var p := a.lerp(b, x / span)
		var y := ground.height(p)
		if not is_finite(y) or y < DRY:
			return empty
		result.append(Vector3(p.x, y, p.y))
		last = x
	result.append(Vector3(b.x, ground.height(b), b.y))
	return result
