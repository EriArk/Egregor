# SPDX-License-Identifier: GPL-3.0-or-later
extends RefCounted
## C6 pressure envelope in bison.gd coordinates (metres, bow -Z, up +Y).
## No panniers, dorsal fairings, machinery, frames or EVA collision proxies.
## Rows are directly consumable by Bison.shell: Y, half X, half Z, centre Z.
const SPINE := [
	Vector4(-2.43, 1.15, 3.25, .12), Vector4(-1.42, 1.94, 5.55, .13),
	Vector4(-.68, 2.49, 6.27, -.06), Vector4(-.40, 2.50, 6.31, -.04),
	Vector4(.23, 2.24, 6.03, .08), Vector4(.74, 1.79, 5.33, .22),
]
const BRIDGE := [
	Vector4(.03, 2.28, 2.41, -3.64), Vector4(.36, 2.34, 2.48, -3.68),
	Vector4(.52, 2.26, 2.38, -3.67), Vector4(1.41, 1.81, 1.82, -3.39),
	Vector4(1.56, 1.95, 1.98, -3.42), Vector4(1.87, 1.53, 1.56, -3.38),
]
const HATCH := Vector2(.56, 1.14)
const APOTHEM := .776
const CUT_SIDES := 16
const ARC_STEPS := 5
const EPS := .000005  # Float32 seams only. Fabrication clearance is caller-supplied.


## Zero is the empty section. No extrapolation past either cap.
static func section(y: float, rows: Array = SPINE) -> Vector4:
	if rows.size() < 2 or not is_finite(y) or y < rows[0].x - EPS or y > rows[-1].x + EPS:
		return Vector4.ZERO
	for i in range(1, rows.size()):
		var a: Vector4 = rows[i - 1]
		var b: Vector4 = rows[i]
		if y <= b.x or i == rows.size() - 1:
			return a.lerp(b, clampf((y - a.x) / (b.x - a.x), 0., 1.))
	return Vector4.ZERO


## Same winding, start vertex and five chords per quadrant as the exterior.
static func contour(row: Vector4) -> PackedVector3Array:
	var points := PackedVector3Array()
	if not row.is_finite() or row.y <= 0. or row.z <= 0.:
		return points
	var radius := minf(.66, minf(row.y, row.z) * .64)
	var base := Vector2(row.y - radius, row.z - radius)
	for q in 4:
		var corner := base * Vector2(1 if q in [0, 3] else -1, 1 if q < 2 else -1)
		for j in ARC_STEPS + 1:
			var angle := PI * .5 * (q + float(j) / ARC_STEPS)
			var p := corner + Vector2.from_angle(angle) * radius
			points.append(Vector3(p.x, row.x, row.w + p.y))
	return points


## _keel clips against planes, so .776 is the inradius, not the vertex radius.
static func aperture() -> PackedVector2Array:
	var points := PackedVector2Array()
	for i in CUT_SIDES:
		var angle := TAU * (i + .5) / CUT_SIDES
		points.append(HATCH + Vector2.from_angle(angle) * (APOTHEM / cos(PI / CUT_SIDES)))
	return points


## XZ drawing loops. A hole winds opposite the outside. Reserve the local
## lift throughout the clipped bottom band, including where it cuts the side.
## Pass false for the uncut loft. Fit tests below do not use Boolean rounding.
static func outlines(y: float, local_lift := true) -> Array[PackedVector2Array]:
	var loops: Array[PackedVector2Array] = []
	for rows in [SPINE, BRIDGE]:
		var points := PackedVector2Array()
		for p in contour(section(y, rows)):
			points.append(Vector2(p.x, p.z))
		if points.is_empty():
			continue
		if loops.is_empty():
			loops.append(points)
		else:
			return Geometry2D.merge_polygons(loops[0], points)
	if local_lift and not loops.is_empty() and y < SPINE[1].x - EPS:
		return Geometry2D.clip_polygons(loops[0], aperture())
	return loops


## Full dimensions, geometric centre of the test primitive, yaw about +Y in
## radians. Gap grows every local face (conservative at edges and slopes).
static func fits_box(center: Vector3, size: Vector3, gap := 0., yaw := 0., local_lift := true) -> bool:
	if not size.is_finite() or minf(size.x, minf(size.y, size.z)) <= 0. or not is_finite(yaw):
		return false
	var half := Vector2(size.x, size.z) * .5 + Vector2.ONE * gap
	return _fits(center, size.y, gap, half, 0., yaw, local_lift)


## Vertical cylinder. Gap grows both caps and the radius. The disk is exact.
static func fits_cylinder(center: Vector3, radius: float, height: float, gap := 0., local_lift := true) -> bool:
	if not is_finite(radius) or radius <= 0.:
		return false
	return _fits(center, height, gap, Vector2.ZERO, radius + gap, 0., local_lift)


static func _fits(center: Vector3, height: float, gap: float, half: Vector2, radius: float,
		yaw: float, local_lift: bool) -> bool:
	if not center.is_finite() or not is_finite(height) or height <= 0. or not is_finite(gap) or gap < 0.:
		return false
	var bottom := center.y - height * .5 - gap
	var top := center.y + height * .5 + gap
	if bottom < SPINE[0].x - EPS or top > BRIDGE[-1].x + EPS or bottom >= top:
		return false
	var at := Vector2(center.x, center.z)
	if local_lift and bottom < SPINE[1].x - EPS and _hits_hatch(at, half, radius, yaw):
		return false
	var levels: Array[float] = [bottom, top]
	for rows in [SPINE, BRIDGE]:
		for row: Vector4 in rows:
			if bottom < row.x and row.x < top:
				levels.append(row.x)
	levels.sort()
	for i in range(1, levels.size()):
		var lo := levels[i - 1]
		var hi := levels[i]
		var spine: bool = lo >= SPINE[0].x - EPS and hi <= SPINE[-1].x + EPS
		var bridge: bool = lo >= BRIDGE[0].x - EPS and hi <= BRIDGE[-1].x + EPS
		var a: Array[Vector4] = []
		if spine:
			a = _cuts(SPINE, lo, hi, at, half, radius, yaw)
			if a.is_empty():
				continue
		if not bridge:
			return false
		var b := _cuts(BRIDGE, lo, hi, at, half, radius, yaw)
		if b.is_empty():
			continue
		if not spine:
			return false
		# Outside the union iff a point violates a face from EACH shell.
		for first in a:
			for second in b:
				if not _separated(first, second, half, radius):
					return false
	return true


static func _support(n: Vector2, half: Vector2, radius: float) -> float:
	return radius * n.length() if radius > 0. else half.dot(n.abs())


## Parallel edges at successive rings give planar faces. Retain only those
## that cut the prism. Each stores local XZ normal and offsets at lo and hi.
static func _cuts(rows: Array, lo: float, hi: float, at: Vector2, half: Vector2,
		radius: float, yaw: float) -> Array[Vector4]:
	var lower := contour(section(lo, rows))
	var upper := contour(section(hi, rows))
	var cuts: Array[Vector4] = []
	for i in lower.size():
		var edge := lower[(i + 1) % lower.size()] - lower[i]
		var world := Vector2(edge.z, -edge.x).normalized()
		var local := world.rotated(yaw)
		var d0 := world.dot(Vector2(lower[i].x, lower[i].z) - at)
		var d1 := world.dot(Vector2(upper[i].x, upper[i].z) - at)
		if _support(local, half, radius) > minf(d0, d1) + EPS:
			cuts.append(Vector4(local.x, local.y, d0, d1))
	return cuts


## Map the convex test prism to its two signed face violations. It misses
## the open positive quadrant iff some nonnegative weighted sum is <= 0
## throughout. Normalize weights to (1-t,t). The support bound is linear
## between switches of the limiting cap and the supporting box corner.
## For a disk also test each cap's quadratic maximum d(t)^2 - r^2 |n(t)|^2.
## Endpoints were ruled out by _cuts. No sampling of height or circumference.
static func _separated(a: Vector4, b: Vector4, half: Vector2, radius: float) -> bool:
	var change := b - a
	var candidates: Array[float] = []
	if change.z != change.w:
		candidates.append((a.w - a.z) / (change.z - change.w))
	if change.x != 0.:
		candidates.append(-a.x / change.x)
	if change.y != 0.:
		candidates.append(-a.y / change.y)
	if radius > 0.:
		var n := Vector2(a.x, a.y)
		var delta := Vector2(change.x, change.y)
		for i: int in [2, 3]:
			var curvature: float = radius * radius * delta.length_squared() - change[i] * change[i]
			if curvature > 0.:
				candidates.append((a[i] * change[i] - radius * radius * n.dot(delta)) / curvature)
	for t in candidates:
		if t > 0. and t < 1.:
			var plane := a.lerp(b, t)
			if _support(Vector2(plane.x, plane.y), half, radius) <= minf(plane.z, plane.w) + EPS:
				return true
	return false


static func _hits_hatch(at: Vector2, half: Vector2, radius: float, yaw: float) -> bool:
	var hole := aperture()
	if radius > 0.:
		if Geometry2D.is_point_in_polygon(at, hole):
			return true
		for i in hole.size():
			var closest := Geometry2D.get_closest_point_to_segment(at, hole[i - 1], hole[i])
			if at.distance_to(closest) < radius - EPS:
				return true
		return false
	# Separating axes of the cut and both local box axes.
	for i in CUT_SIDES:
		var n := Vector2.from_angle(TAU * i / CUT_SIDES)
		if n.dot(at - HATCH) >= APOTHEM + half.dot(n.rotated(yaw).abs()) - EPS:
			return false
	for axis: Vector2 in [Vector2.RIGHT, Vector2.DOWN]:
		var farthest := -INF
		var n := axis.rotated(-yaw)
		for point in hole:
			farthest = maxf(farthest, n.dot(point - HATCH))
		if absf(n.dot(at - HATCH)) >= farthest + half.dot(axis) - EPS:
			return false
	return true
