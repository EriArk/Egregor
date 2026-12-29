# SPDX-License-Identifier: GPL-3.0-or-later
extends RefCounted
## Cache a paper print of the Atlas land surface. Its UV.x is signed distance
## to the shore. Exclude the seabed and back of the island from the plan.
const Reading = preload("reading.gd")
const Coast = preload("../island_coast.gd")
const Plan = Reading.Plan
const R = Reading.R
const WATER := Color("b5e5df")
const FOAM := Color("f7fff0")
const SAND := Color("f6dba0")
const LEVELS := [1.5, 4.5, 8.0, 14.0, 21.0, 30.0, 42.0]
var sheet: ArrayMesh
var rim := PackedVector2Array()
var contours := PackedVector2Array()
var strand := PackedVector2Array()
var inlet := PackedVector2Array()
var _wave_size := Vector2.ZERO
var _waves := PackedVector2Array()
var bounds := Rect2()
var source := -1


func prepare(book: Reading) -> void:
	var identity := book.terrain.get_instance_id() if book.terrain else 0
	if source == identity:
		return
	source = identity
	var land: Array = R.ISLANDS[Reading.Channel.HOME]
	var coast := Coast.new(true)
	var count := coast.land_rings(land[2], land[0], land[1])
	rim.clear()
	contours.clear()
	strand.clear()
	inlet.clear()
	bounds = Rect2()
	var previous := coast.land_corner(0, count, land[0], land[1], land[2])
	rim.append(book.plan.project(previous))
	for j: int in range(1, Coast.SEGMENTS + 1):
		var p := coast.land_corner(j, count, land[0], land[1], land[2])
		var shore := book.plan.project(p)
		bounds = bounds.expand(shore)
		# This is only the outer survey limit. The real strand can fall
		# inside it, with both ends of a spoke submerged by soundings.
		var a := previous.y >= Coast.SEA_Y
		var b := p.y >= Coast.SEA_Y
		if a or b:
			var cut := book.plan.project(_tide(previous, p)) if a != b else Vector2.ZERO
			strand.append(rim[-1] if a else cut)
			strand.append(shore if b else cut)
		rim.append(shore)
		previous = p
	var arrays := []
	if book.terrain and book.terrain.get_surface_count() > 0:
		arrays = book.terrain.surface_get_arrays(0)
	if arrays.size() != Mesh.ARRAY_MAX or not arrays[Mesh.ARRAY_INDEX] is PackedInt32Array \
			or arrays[Mesh.ARRAY_INDEX].is_empty() or not arrays[Mesh.ARRAY_TEX_UV] is PackedVector2Array \
			or arrays[Mesh.ARRAY_TEX_UV].size() != arrays[Mesh.ARRAY_VERTEX].size():
		arrays = _lattice(coast, land, count)
	_print(book.plan, arrays)


# A shore can be present without a render mesh on a headless client. Sample
# the shared collision lattice in that case. No scene, terrain bake or file IO.
static func _lattice(coast: Coast, land: Array, count: int) -> Array:
	var points := PackedVector3Array()
	var index := PackedInt32Array()
	var uv := PackedVector2Array()
	var rim_points := PackedVector3Array()
	for j: int in Coast.SEGMENTS:
		rim_points.append(coast.land_corner(j, count, land[0], land[1], land[2]))
	for i: int in count + 1:
		for j: int in Coast.SEGMENTS:
			var p := coast.land_corner(j, i, land[0], land[1], land[2])
			points.append(p)
			# The new headland is quadratic outside the last inner ring.
			var edge := rim_points[j]
			var depth := Vector2(p.x - edge.x, (p.z - edge.z) / .90).length()
			uv.append(Vector2(-depth, 1.0))
			if i == count:
				continue
			var a := i * Coast.SEGMENTS + j
			var b := i * Coast.SEGMENTS + (j + 1) % Coast.SEGMENTS
			index.append_array(PackedInt32Array([a, a + Coast.SEGMENTS, b + Coast.SEGMENTS]))
			if i > 0:
				index.append_array(PackedInt32Array([a, b + Coast.SEGMENTS, b]))
	var raw := []
	raw.resize(Mesh.ARRAY_MAX)
	raw[Mesh.ARRAY_VERTEX] = points
	raw[Mesh.ARRAY_INDEX] = index
	raw[Mesh.ARRAY_TEX_UV] = uv
	return raw


static func _pigment(y: float, shore: float, light: float) -> Color:
	var dye := Color("ede0b3").lerp(Color("dce5ad"), smoothstep(0.25, 2.6, y))
	dye = dye.lerp(Color("afd59d"), smoothstep(3.3, 5.9, y))
	dye = dye.lerp(Color("6fb592"), smoothstep(6.2, 13.0, y))
	dye = dye.lerp(Color("6a9683"), smoothstep(13.0, 21.0, y))
	dye = dye.lerp(Color("e5d7b9"), smoothstep(21.0, 38.0, y))
	dye = dye.lerp(SAND, smoothstep(-6.0, -0.4, shore))
	return dye.lightened(maxf(0.0, light)).darkened(maxf(0.0, -light))


func _print(plan: Plan, arrays: Array) -> void:
	var points: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var index: PackedInt32Array = arrays[Mesh.ARRAY_INDEX]
	var uv: PackedVector2Array = arrays[Mesh.ARRAY_TEX_UV]
	var normals := PackedVector3Array()
	if arrays[Mesh.ARRAY_NORMAL] is PackedVector3Array:
		normals = arrays[Mesh.ARRAY_NORMAL]
	var positions := PackedVector2Array()
	var colours := PackedColorArray()
	var ids := PackedInt32Array()
	var remap := PackedInt32Array()
	remap.resize(points.size())
	remap.fill(-1)
	for i: int in points.size():
		var p := points[i]
		if uv[i].x > 0.01 or p.y < Coast.SEA_Y:
			continue
		var shade := 0.0
		if normals.size() == points.size():
			shade = normals[i].dot(Vector3(-0.24, 0.13, -0.17)) - 0.11
		remap[i] = positions.size()
		positions.append(plan.project(p))
		colours.append(_pigment(p.y, uv[i].x, shade))
	for i: int in range(0, index.size(), 3):
		var a := index[i]
		var b := index[i + 1]
		var c := index[i + 2]
		if remap[a] < 0 or remap[b] < 0 or remap[c] < 0:
			var depth := maxf(uv[a].x, maxf(uv[b].x, uv[c].x))
			if (remap[a] >= 0 or remap[b] >= 0 or remap[c] >= 0) and depth <= .01:
				# A thin wash in the two narrow pens, surf at the open sea.
				var waterline := strand if depth > -42. else inlet
				_beach(plan, points, [a,b,c], remap, positions, colours, ids, waterline)
			continue
		ids.append(remap[a])
		ids.append(remap[b])
		ids.append(remap[c])
		_isolines(plan, points[a], points[b], points[c])
	sheet = ArrayMesh.new()
	if ids.is_empty():
		return
	var drawing := []
	drawing.resize(Mesh.ARRAY_MAX)
	drawing[Mesh.ARRAY_VERTEX] = positions
	drawing[Mesh.ARRAY_INDEX] = ids
	drawing[Mesh.ARRAY_COLOR] = colours
	sheet.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, drawing)


static func _tide(a: Vector3, b: Vector3) -> Vector3:
	return a.lerp(b, inverse_lerp(a.y, b.y, Coast.SEA_Y))


# Only the few mixed triangles need clipping. The same intersections supply
# both the sand edge and the foam on the lagoon, including in headless mode.
static func _beach(plan: Plan, points: PackedVector3Array, corners: Array, remap: PackedInt32Array,
		vertices: PackedVector2Array, colours: PackedColorArray, ids: PackedInt32Array,
		waterline: PackedVector2Array) -> void:
	var face := PackedInt32Array()
	var last: int = corners[-1]
	for i: int in corners:
		if (remap[last] < 0) != (remap[i] < 0):
			var p := plan.project(_tide(points[last], points[i]))
			waterline.append(p)
			face.append(vertices.size())
			vertices.append(p)
			colours.append(SAND)
		if remap[i] >= 0:
			face.append(remap[i])
		last = i
	for i: int in range(2, face.size()):
		ids.append(face[0])
		ids.append(face[i-1])
		ids.append(face[i])


func _isolines(plan: Plan, a: Vector3, b: Vector3, c: Vector3) -> void:
	var swap: Vector3
	if a.y > b.y:
		swap = a
		a = b
		b = swap
	if b.y > c.y:
		swap = c
		c = b
		b = swap
	if a.y > b.y:
		swap = a
		a = b
		b = swap
	for height: float in LEVELS:
		if height > c.y:
			break
		if height <= a.y:
			continue
		var other := a.lerp(b, inverse_lerp(a.y, b.y, height)) if height <= b.y \
				else b.lerp(c, inverse_lerp(b.y, c.y, height))
		contours.append(plan.project(a.lerp(c, inverse_lerp(a.y, c.y, height))))
		contours.append(plan.project(other))


func paint(c: Control, frame: Transform2D, scale: float) -> void:
	c.draw_rect(Rect2(Vector2.ZERO, c.size), WATER)
	if _wave_size != c.size:
		_wave_size = c.size
		_waves.clear()
		for y: int in range(10, int(c.size.y), 19):
			for x: int in range((y * 3) % 37, int(c.size.x), 37):
				_waves.append(Vector2(x, y))
				_waves.append(Vector2(x + 8, y))
	if not _waves.is_empty():
		c.draw_multiline(_waves, Color("f6f9cd88"), 1.4, true)
	c.draw_set_transform_matrix(frame)
	if not strand.is_empty():
		c.draw_multiline(strand, Color("85d4c7"), 22.0 / scale, true)
		c.draw_multiline(strand, FOAM, 8.0 / scale, true)
	if not inlet.is_empty():
		c.draw_multiline(inlet, FOAM, 5.0 / scale, true)
	if sheet.get_surface_count() > 0:
		c.draw_mesh(sheet, null)
	if not strand.is_empty():
		c.draw_multiline(strand, Color("9b9363"), 1.6 / scale, true)
	if not inlet.is_empty():
		c.draw_multiline(inlet, Color("568e83"), 1.2 / scale, true)
	if not contours.is_empty():
		c.draw_multiline(contours, Color("496d5b65"), 1.08 / scale, true)
	c.draw_set_transform_matrix(Transform2D.IDENTITY)
