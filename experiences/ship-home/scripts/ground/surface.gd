# SPDX-License-Identifier: GPL-3.0-or-later
extends RefCounted
## The high-detail indexed surface is the source of FieldLanding's trimesh.
## Keep only its upper bands. No second relief function, height cache or
## references to the island, collision shape, materials or rendering meshes.
const Coast := preload("../atlas_coast.gd")
const Shelf := preload("../biome_shelf.gd")
const N := Coast.SEGMENTS
const GROUP := 4
const CORE := 27.
const MISSING := Vector4(0., 1., 0., -INF)

var vertices := PackedVector3Array()
var indices := PackedInt32Array()
var bounds := Rect2()
var _origin := Vector2.ZERO
var _rings := 0
var _patches: Array[Array] = []
var _rim := PackedVector2Array()
var _gradient := PackedVector2Array()

func build(terrain: MeshInstance3D, form: String) -> bool:
	var mesh := terrain.mesh as ArrayMesh
	if not mesh or mesh.get_surface_count() != 1 or terrain.basis != Basis.IDENTITY:
		return false
	if not terrain.position.is_finite() or mesh.surface_get_primitive_type(0) != Mesh.PRIMITIVE_TRIANGLES:
		return false
	var data := mesh.surface_get_arrays(0)
	if not data[Mesh.ARRAY_VERTEX] is PackedVector3Array or not data[Mesh.ARRAY_INDEX] is PackedInt32Array:
		return false
	_rings = Coast.new(true).land_rings(form)
	var bands := _rings + Shelf.LAGOON + Shelf.SHELL.size()
	var points: PackedVector3Array = data[Mesh.ARRAY_VERTEX]
	var faces: PackedInt32Array = data[Mesh.ARRAY_INDEX]
	# The generator caches its strip. Refuse an unfamiliar topology rather
	# than interpreting a different mesh with the same vertex count.
	if points.size() != (bands + 1) * N or faces != Shelf._strip(_rings, 1):
		return false
	# The host sinks only the visual mesh by Coast.GAP. The floor collider
	# uses -PAD + terrain.position and remains at the physical datum.
	_origin = Vector2(terrain.position.x, terrain.position.z) - Coast.PAD_FROM_CENTER
	vertices = points.slice(0, (_rings + 1) * N)
	indices = faces.slice(0, (2 * _rings - 1) * N * 3)
	if terrain.position.y != 0.:
		vertices = Transform3D(Basis.IDENTITY, Vector3.UP * terrain.position.y) * vertices
	bounds = Rect2(_origin, Vector2.ZERO)
	for i in N:
		var v := vertices[_rings * N + i]
		var p := Vector2(v.x, v.z)
		if not v.is_finite():
			return false
		_rim.append(p)
		bounds = bounds.expand(p + _origin)
	# On each radial strip the fractional row is a linear function of XZ.
	# Its gradient also bounds the rows touched by an arbitrary circle.
	for i in N:
		var a := _rim[i]
		var b := _rim[(i + 1) % N]
		if a.cross(b) <= 0.:
			return false
		_gradient.append(Vector2(b.y - a.y, a.x - b.x) * (_rings / a.cross(b)))
	_index_centre()
	return true

# All 112 sectors converge at the pole. Keep exact bounds of short strips
# there for skipping groups already known to be clear. The inradius of
# every row scales linearly from its actual coast segments.
func _index_centre() -> void:
	if N % GROUP != 0:
		return
	for base in range(0, N, GROUP):
		var radius := INF
		for i in range(base, base + GROUP):
			var closest := Geometry2D.get_closest_point_to_segment(Vector2.ZERO, _rim[i], _rim[(i + 1) % N])
			radius = minf(radius, closest.length())
		if radius <= CORE + .01:
			_patches.clear()
			return
		var count := ceili((CORE + .01) * _rings / radius)
		var patches: Array[AABB] = []
		var inner := AABB(vertices[0], Vector3.ZERO)
		for r in range(1, count + 1):
			var outer := AABB(vertices[r * N + base], Vector3.ZERO)
			for k in range(1, GROUP + 1):
				outer = outer.expand(vertices[r * N + (base + k) % N])
			patches.append(outer.merge(inner))
			inner = outer
		_patches.append(patches)

func central(xz: Vector2, reach: float) -> bool:
	# Use the grouped path only where the ordinary query visits all
	# sectors starting at zero. Keep the same first failure at the limit.
	return not _patches.is_empty() and (xz - _origin).length() < minf(reach, CORE - reach)

# The central disc lies inside every shore edge. A partial disc needs
# only a proportional prefix of each group's rows, rounded outwards.
func centre_faces(xz: Vector2, reach: float, inspect: Callable) -> PackedInt32Array:
	var result := PackedInt32Array()
	var fraction := ((xz - _origin).length() + reach) / CORE
	for group in _patches.size():
		var patches := _patches[group]
		var rows := PackedInt32Array()
		for row in ceili(fraction * patches.size()):
			if inspect.call(patches[row]):
				rows.append(row)
		if rows.is_empty():
			continue
		for i in range(group * GROUP, (group + 1) * GROUP):
			for row in rows:
				var j := _first(i, row)
				result.append(j)
				if row > 0:
					result.append(j + 3)
	return result

func _sector(p: Vector2) -> float:
	return Vector2(p.x, p.y / .90).angle() * (N / TAU)

# First row is a fan. All subsequent cells use the two triangles of
# Shelf._strip(rings, 1), split from the inner left to the outer right.
func _first(sector: int, row: int) -> int:
	return sector * 3 if row == 0 else ((2 * row - 1) * N + sector * 2) * 3

## Return the face normal and Y at a field-local XZ in constant time.
func contact(xz: Vector2) -> Vector4:
	if indices.is_empty() or not xz.is_finite() or not bounds.has_point(xz):
		return MISSING
	var p := xz - _origin
	var i := posmod(floori(_sector(p)), N)
	var row := maxi(0, floori(p.dot(_gradient[i])))
	if row >= _rings:
		return MISSING
	var j := _first(i, row)
	var a := vertices[indices[j]]
	var b := vertices[indices[j + 1]]
	var c := vertices[indices[j + 2]]
	var d := p - Vector2(a.x, a.z)
	if row > 0 and Vector2(c.x - a.x, c.z - a.z).cross(d) > 0.:
		b = vertices[indices[j + 4]]
		c = vertices[indices[j + 5]]
	var n := (c - a).cross(b - a).normalized()
	if n.y <= 0. or not n.is_finite():
		return MISSING
	return Vector4(n.x, n.y, n.z, a.y - (d.x * n.x + d.y * n.z) / n.y)

## Gather only nearby upper faces. The last vertices can sit above the
## lagoon. Return the actual coast segments too so a yawed hull can fit
## beside a cove without requiring a clear circle around the whole ship.
func neighbourhood(xz: Vector2, reach: float, coast: PackedVector2Array) -> PackedInt32Array:
	var result := PackedInt32Array()
	var p := xz - _origin
	var distance := Vector2(p.x, p.y / .90).length()
	var first := 0
	var end := N
	if distance > reach / .90:
		var span := asin(reach / (.90 * distance)) * (N / TAU)
		var center := _sector(p)
		first = floori(center - span)
		end = floori(center + span) + 1
	for sector in range(first, end):
		var i := posmod(sector, N)
		var slope := _gradient[i]
		var row := slope.dot(p)
		var extent := reach * slope.length() + .0001
		if row + extent >= _rings:
			var near := Geometry2D.get_closest_point_to_segment(p, _rim[i], _rim[(i + 1) % N])
			if near.distance_squared_to(p) <= reach * reach:
				coast.append(_rim[i] - p)
				coast.append(_rim[(i + 1) % N] - p)
		var lo := maxi(0, floori(row - extent))
		var hi := mini(_rings - 1, floori(row + extent))
		for r in range(lo, hi + 1):
			var j := _first(i, r)
			result.append(j)
			if r > 0:
				result.append(j + 3)
	return result

func to_local(xz: Vector2, yaw: float) -> Transform3D:
	var p := xz - _origin
	var turn := Basis(Vector3.UP, -yaw)
	return Transform3D(turn, turn * Vector3(-p.x, 0., -p.y))
