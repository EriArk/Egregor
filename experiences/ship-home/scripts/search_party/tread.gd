# SPDX-License-Identifier: GPL-3.0-or-later
extends RefCounted
## One indexed skin for a boot impression. +Z follows the surveyor's route.
## Cross sections in mm give half width, station, chevron lead and soil height.
const FORE := [
	Vector4(30,-14,-4,1.6), Vector4(37,1,17,1.3), Vector4(42,11,19,3.8),
	Vector4(46,26,19,1.4), Vector4(47,39,20,3.9), Vector4(45,55,19,1.3),
	Vector4(42,68,18,3.6), Vector4(35,90,10,1.5), Vector4(21,106,5,1.9),
]
const HEEL := [
	Vector4(22,-106,-6,1.6), Vector4(34,-94,1,1.3),
	Vector4(36,-79,2,3.7), Vector4(32,-55,-1,1.4),
]
const PRESS := Color("817c6b")
const RIDGE := Color("b6aa88")
const LOAM := Color("c4b38b")
const DUST := Color("a8a383")
var _points := PackedVector3Array()
var _colors := PackedColorArray()
var _indices := PackedInt32Array()

func _init() -> void:
	_pad(FORE, true)
	_pad(HEEL, false)
	_crumb(Vector2(-67,15), Vector2(6,10), 4.2)
	_crumb(Vector2(69,68), Vector2(8,13), 11.7)
	_crumb(Vector2(-59,-92), Vector2(7,8), 5.1)
	for i in _points.size(): _points[i] *= .001

func _point(p: Vector2, h: float, dye: Color) -> int:
	_points.append(Vector3(p.x, h, p.y))
	_colors.append(dye)
	return _points.size() - 1

func _xz(i: int) -> Vector2:
	return Vector2(_points[i].x, _points[i].z)

func _quad(a: int, b: int, c: int, d: int) -> void:
	_indices.append_array(PackedInt32Array([a, b, c, a, c, d]))

func _lip(loop: PackedInt32Array) -> void:
	# A slumped, irregular rim. The second ring disappears into the ground.
	var start := _points.size()
	for i in loop.size():
		var p := _xz(loop[i])
		var t := _xz(loop[i-1]).direction_to(p) + p.direction_to(_xz(loop[(i+1) % loop.size()]))
		var out := Vector2(t.y, -t.x).normalized()
		var clay := .5 + .5 * sin(p.x * .13 + p.y * .19)
		_point(p + out * (8. + 2. * clay), 3.1 + 2.4 * clay, DUST.lerp(LOAM, clay))
		_point(p + out * 17., -9., DUST)
	for i in loop.size():
		var j := (i+1) % loop.size()
		var a := start + i * 2
		var b := start + j * 2
		_quad(loop[i], a, b, loop[j])
		_quad(a, a+1, b+1, b)

func _pad(rows: Array, fore: bool) -> void:
	# The tread is folded into the bed. No floating bars or overlapping decals.
	var start := _points.size()
	for row: Vector4 in rows:
		var inset := maxf(.0, (26. - row.y) * .15) if fore else .0
		var tint := PRESS.lerp(RIDGE, (row.w - 1.3) / 2.6)
		var edge := tint.lerp(PRESS, .38)
		var left := _point(Vector2(-row.x + inset, row.y), row.w, edge)
		_point(Vector2(inset * .5, row.y + row.z), row.w, tint)
		_point(Vector2(row.x, row.y), row.w, edge)
		if left > start:
			_quad(left-3, left-2, left+1, left)
			_quad(left-2, left-1, left+2, left+1)
	var end := _points.size()
	var loop := PackedInt32Array([start, start+1])
	for i in range(start+2, end, 3): loop.append(i)
	loop.append(end-2)
	for i in range(end-3, start, -3): loop.append(i)
	_lip(loop)

func _crumb(p: Vector2, radii: Vector2, height: float) -> void:
	var tip := _point(p + radii * Vector2(.1,-.15), height, LOAM)
	for i in 5:
		_point(p + Vector2.from_angle(i * TAU / 5.) * radii, -1.8, DUST)
		_indices.append_array(PackedInt32Array([tip, tip+1+i, tip+1+(i+1)%5]))

static func _normals(points: PackedVector3Array, indices: PackedInt32Array) -> PackedVector3Array:
	var normals := PackedVector3Array()
	normals.resize(points.size())
	for i in range(0, indices.size(), 3):
		var a := indices[i]
		var b := indices[i+1]
		var c := indices[i+2]
		var n := (points[c]-points[a]).cross(points[b]-points[a])
		normals[a] += n
		normals[b] += n
		normals[c] += n
	for i in normals.size(): normals[i] = normals[i].normalized()
	return normals

func build(plan, frame: Transform3D) -> ArrayMesh:
	if not frame.is_finite(): return null
	if not plan.safe(Vector2(frame.origin.x, frame.origin.z), .0): return null
	# Only the outline, relief and colour pattern are shared across steps.
	var vertices := PackedVector3Array()
	var soft := PackedVector3Array()
	for p: Vector3 in _points:
		var q := frame * Vector3(p.x, .0, p.z)
		var xz := Vector2(q.x, q.z)
		if not plan.safe(xz, .0): return null
		var floor_y: float = plan.floor_height(xz)
		if not is_finite(floor_y): return null
		var y := floor_y - frame.origin.y
		vertices.append(Vector3(p.x, y + p.y, p.z))
		# Light the terrain slope at full strength but soften the displaced
		# soil. Buried triangles must not cast black shading onto the lip.
		soft.append(Vector3(p.x, y + maxf(p.y, .0) * .5, p.z))
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = vertices
	arrays[Mesh.ARRAY_COLOR] = _colors
	arrays[Mesh.ARRAY_NORMAL] = _normals(soft, _indices)
	arrays[Mesh.ARRAY_INDEX] = _indices
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	return mesh
