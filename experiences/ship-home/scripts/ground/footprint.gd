# SPDX-License-Identifier: GPL-3.0-or-later
extends RefCounted
## Exact near-field tests in ship XZ with field-local Y. Compare clipped
## triangles, since a spur or submerged channel can pass between probes.
const Surface := preload("surface.gd")
const Airspace := preload("airspace.gd")
const DRY := Surface.Coast.SEA_Y + .22
const MIN_NORMAL_Y := cos(deg_to_rad(22.))
# Bison's field collision box hangs lower than the visible keel.
const KEEL := Rect2(-4.75, -6.05, 9.5, 12.1)
const HULL_LIMIT := 2.20
const KEEL_LIMIT := 1.25
const PLATFORM := Rect2(5., 3., 1.7, 1.7)
const TONGUE := Rect2(5.40, 2.07, 2.08, 2.31)

var foot := -1
var level := 0.
var _pads: Array[Rect2] = []
var _planes: Array[Plane] = []
var _gate: Plane
var _ramp: Plane
var _flat := INF

func prepare(shoes: PackedVector2Array, feet: PackedVector3Array, normals: PackedVector3Array,
		yaw: float, gate: Vector3, toe: Vector3, gate_normal: Vector3) -> void:
	var turn := Basis(Vector3.UP, -yaw)
	if gate_normal == Vector3.UP and gate.y == toe.y:
		_flat = gate.y
	for i in shoes.size():
		if feet[i].y != _flat or normals[i] != Vector3.UP:
			_flat = INF
		var p := shoes[i]
		_pads.append(Rect2(p, Vector2.ZERO).grow(.52))
		_planes.append(Plane(turn * normals[i], Vector3(p.x, feet[i].y, p.y)))
	_gate = Plane(turn * gate_normal, gate)
	# A hinged tongue keeps the platform's cross-slope but pitches to the
	# actual toe, preventing a sharp fold hidden between the two contacts.
	var run := Vector3(toe.x - gate.x, 0., toe.z - gate.z)
	var n := _gate.normal - run * (_gate.distance_to(toe) / run.length_squared())
	_ramp = Plane(n.normalized(), gate)

static func _clip(a: Vector3, b: Vector3, c: Vector3, box: Rect2) -> PackedVector3Array:
	var polygon := PackedVector3Array([a, b, c])
	polygon = Geometry3D.clip_polygon(polygon, Plane(Vector3.LEFT, -box.position.x))
	polygon = Geometry3D.clip_polygon(polygon, Plane(Vector3.RIGHT, box.end.x))
	polygon = Geometry3D.clip_polygon(polygon, Plane(Vector3.FORWARD, -box.position.y))
	return Geometry3D.clip_polygon(polygon, Plane(Vector3.BACK, box.end.y))

# The difference between the terrain and any landing plane is linear on
# a face. Its extrema lie at vertices of their clipped overlap.
static func _fits(a: Vector3, b: Vector3, c: Vector3, box: Rect2, plane: Plane, gap: float, steep: bool) -> bool:
	var margin := gap * plane.normal.y
	if not steep and absf(plane.distance_to(a)) <= margin and absf(plane.distance_to(b)) <= margin \
			and absf(plane.distance_to(c)) <= margin:
		return true
	for v in _clip(a, b, c, box):
		if steep or absf(plane.distance_to(v)) > margin:
			return false
	return true

# Separating axes for a coast segment and a protected rectangle. Leave
# extra space beyond the pads and walking areas before the drop to sea.
static func _crosses(box: Rect2, a: Vector2, b: Vector2) -> bool:
	var shore := box.grow(.40)
	if not shore.intersects(Rect2(a, b - a).abs(), true):
		return false
	var axis := (b - a).orthogonal()
	return absf(axis.dot(shore.get_center() - a)) <= axis.abs().dot(shore.size) * .5

# A patch's transformed AABB encloses every triangle. If even its
# extremes clear the sea and the shell, only inspect walking and leg areas.
func _inspect(patch: AABB, frame: Transform3D, hull: Rect2, heavy: bool) -> bool:
	if patch.position.y == _flat and patch.size.y == 0.:
		return false
	var rect := frame * patch
	var box := Rect2(rect.position.x, rect.position.z, rect.size.x, rect.size.z).grow(.001)
	if box.intersects(Airspace.EXIT) or (not heavy and box.intersects(Airspace.BAY)):
		return true
	if not box.intersects(hull):
		return false
	var limit := KEEL_LIMIT if heavy and box.intersects(KEEL) else HULL_LIMIT
	if patch.position.y < DRY + .001 or patch.end.y > level + limit - .001:
		return true
	for pad in _pads:
		if box.intersects(pad):
			return true
	return false

func check(surface: Surface, xz: Vector2, yaw: float, heavy: bool, ceiling: float) -> String:
	var edges := PackedVector2Array()
	var hull := Airspace.BISON if heavy else Airspace.WAYFARER
	var frame := surface.to_local(xz, yaw)
	var reach := Airspace.REACH + .6
	var faces: PackedInt32Array
	if surface.central(xz, reach):
		faces = surface.centre_faces(xz, reach, _inspect.bind(frame, hull, heavy))
	else:
		faces = surface.neighbourhood(xz, reach, edges)
		if faces.is_empty():
			return "unsupported"
	var turn := Transform2D(yaw, Vector2.ZERO)
	for i in range(0, edges.size(), 2):
		var start := turn * edges[i]
		var end := turn * edges[i + 1]
		if _crosses(hull, start, end):
			return "unsupported"
		if _crosses(Airspace.EXIT, start, end) or (not heavy and _crosses(Airspace.BAY, start, end)):
			return "access"
	var vertices := surface.vertices
	var indices := surface.indices
	for j in faces:
		var a := vertices[indices[j]]
		var b := vertices[indices[j + 1]]
		var c := vertices[indices[j + 2]]
		# On the same horizontal plane as every contact, all clipped
		# extrema are known, including the plate, sole and tongue gaps.
		if a.y == _flat and b.y == _flat and c.y == _flat:
			continue
		a = frame * a
		b = frame * b
		c = frame * c
		var lo := a.min(b).min(c)
		var hi := a.max(b).max(c)
		var box := Rect2(lo.x, lo.z, hi.x - lo.x, hi.z - lo.z)
		var under := box.intersects(hull)
		var exit := box.intersects(Airspace.EXIT)
		var bay := not heavy and box.intersects(Airspace.BAY)
		if not under and not exit and not bay:
			continue
		if under and (lo.y < DRY or hi.y > level + HULL_LIMIT):
			for v in _clip(a, b, c, hull):
				if v.y < DRY:
					return "water"
				level = maxf(level, v.y - HULL_LIMIT)
		if heavy and hi.y > level + KEEL_LIMIT and box.intersects(KEEL):
			for v in _clip(a, b, c, KEEL):
				level = maxf(level, v.y - KEEL_LIMIT)
		if level > ceiling:
			return "clearance"
		var steep := (c - a).cross(b - a).normalized().y < MIN_NORMAL_Y
		if exit:
			if steep or lo.y < DRY:
				for v in _clip(a, b, c, Airspace.EXIT):
					if steep or v.y < DRY:
						return "access"
			if box.intersects(PLATFORM) and not _fits(a, b, c, PLATFORM, _gate, .09, steep):
				return "access"
			if box.intersects(TONGUE) and not _fits(a, b, c, TONGUE, _ramp, .058, steep):
				return "access"
		if bay and (steep or lo.y < DRY or hi.y > level + 1.35):
			for v in _clip(a, b, c, Airspace.BAY):
				if steep or v.y < DRY or v.y > ceiling + 1.35:
					return "access"
				level = maxf(level, v.y - 1.35)
		if under:
			for i in _pads.size():
				if _pads[i].intersects(box) and not _fits(a, b, c, _pads[i], _planes[i], .055, steep):
					foot = i
					return "grade"
	return ""
