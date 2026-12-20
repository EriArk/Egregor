# SPDX-License-Identifier: GPL-3.0-or-later
extends RefCounted
## Small lofts in millimetres. Each section keeps its ring topology, so the
## coarser silhouettes and full-detail mesh share one immutable vertex stream.

var _points := PackedVector3Array()
var _normals := PackedVector3Array()
var _pigments := PackedColorArray()
var _coords := PackedVector2Array()
var _finish := PackedVector2Array()
var _tri := PackedInt32Array()
var _mid := PackedInt32Array()
var _far := PackedInt32Array()
var _distant := PackedInt32Array()
var _start := 0

func vertex(p: Vector3, pigment: Color, uv: Vector2, response: Vector2) -> void:
	_points.append(p * .001)
	_normals.append(Vector3.ZERO)
	_pigments.append(pigment)
	_coords.append(uv)
	_finish.append(response)

func close(cols: int, rows: int, skip_far := false) -> void:
	assert(cols * rows == _points.size() - _start)
	for row in rows:
		var edge := _start + row * cols
		for i in cols:
			var a := edge + i
			var du := _points[edge + (i+1)%cols] - _points[edge + (i+cols-1)%cols]
			var dv := _points[a if row==rows-1 else a+cols] - _points[a if row==0 else a-cols]
			_normals[a] = dv.cross(du).normalized()
	_grid(_tri, cols, rows, 1, 1)
	_grid(_mid, cols, rows, 2 if cols >= 10 else 1, 2 if rows >= 7 else 1)
	if not skip_far:
		_grid(_far, cols, rows, 4 if cols >= 24 else (2 if cols >= 8 else 1), 3 if rows >= 10 else (2 if rows >= 6 else 1))
		# Seen across town, the whole head can be less than 25 pixels.
		# Preserve the rim of a hat and its pin, and shed inner contours.
		var dx := maxi(1,cols/11) if cols>=24 else maxi(1,cols/3)
		var dy := maxi(1,rows/8) if cols>=24 else maxi(1,rows/3)
		_grid(_distant,cols,rows,dx,dy)
	_start = _points.size()

func _grid(indices: PackedInt32Array, cols: int, rows: int, dx: int, dy: int) -> void:
	for j in range(0, rows-1, dy):
		var here := _start + j * cols
		var step := cols * mini(dy, rows-1-j)
		for i in range(0, cols, dx):
			var a := here + i
			var b := here + (i+dx if i+dx < cols else 0)
			indices.append(a)
			indices.append(b)
			indices.append(a + step)
			indices.append(b)
			indices.append(b + step)
			indices.append(a + step)

func ellipsoid(p: Vector3, span: Vector3, color: Color, kind: Vector2, frame := Basis.IDENTITY, cols := 12, tiny := false) -> void:
	var rows := maxi(6, cols / 2)
	for j in rows+1:
		var phi := lerpf(.003, PI-.003, float(j)/rows)
		for i in cols:
			var t := TAU*i/cols
			var d := Vector3(sin(t)*sin(phi), cos(phi), cos(t)*sin(phi))
			vertex(p + frame * (d * span), color, Vector2(float(i)/cols,float(j)/rows), kind)
	close(cols, rows+1, tiny)

## Sweep a smooth centreline with variable radius. Each strand keeps its width
## axis from the previous sample to avoid unwinding when its tangent turns.
func sweep(guide: PackedVector4Array, pigment: Color, kind: Vector2, normal := Vector3.BACK, depth := 1., steps := 3, cols := 10, twist := 0., tiny := false) -> void:
	var spine := PackedVector4Array()
	var end := guide.size()-1
	for j in end:
		var b := guide[j]
		var c := guide[j+1]
		var a := guide[j-1] if j>0 else b
		var d := guide[j+2] if j+1<end else c
		for k in steps:
			var u := float(k)/steps
			spine.append(b + .5*u*(c-a + u*(2.*a-5.*b+4.*c-d + u*(3.*(b-c)+d-a))))
	spine.append(guide[end])
	for j in spine.size():
		var delta := spine[mini(j+1,spine.size()-1)] - spine[maxi(0,j-1)]
		var axis := Vector3(delta.x,delta.y,delta.z).normalized()
		if absf(axis.dot(normal)) > .993:
			normal = Vector3.UP if absf(axis.y)<.7 else Vector3.RIGHT
		var side := normal.cross(axis).normalized()
		normal = axis.cross(side).normalized()
		var u := float(j)/(spine.size()-1)
		var loc := spine[j]
		var c := Vector3(loc.x,loc.y,loc.z)
		var r := maxf(.08,loc.w)
		for i in cols:
			var t := TAU*i/cols + twist*u
			var p := c + r*(side*sin(t) + normal*(depth*cos(t)))
			vertex(p, pigment, Vector2(sin(t),u), kind)
	close(cols, spine.size(), tiny)

func done() -> ArrayMesh:
	var streams := []
	streams.resize(Mesh.ARRAY_MAX)
	streams[Mesh.ARRAY_VERTEX] = _points
	streams[Mesh.ARRAY_NORMAL] = _normals
	streams[Mesh.ARRAY_COLOR] = _pigments
	streams[Mesh.ARRAY_TEX_UV] = _coords
	streams[Mesh.ARRAY_TEX_UV2] = _finish
	streams[Mesh.ARRAY_INDEX] = _tri
	var lods := {}
	if _mid.size() < _tri.size(): lods[.0024] = _mid
	if _far.size() and _far.size() < _mid.size(): lods[.0057] = _far
	if _distant.size() and _distant.size() < _far.size(): lods[.012] = _distant
	var result := ArrayMesh.new()
	result.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, streams, [], lods)
	return result
