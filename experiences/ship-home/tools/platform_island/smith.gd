# SPDX-License-Identifier: GPL-3.0-or-later
extends RefCounted
## The station is a single surface. Distinct planar faces retain hard
## edges. UV carries the finish and either a letter index or a cloth weight.
const X := Vector3.RIGHT
const Y := Vector3.UP
const Z := Vector3.BACK
const PAINT := 0.
const BRASS := 1.
const WOOD := 2.
const CLOTH := 3.
const GLASS := 4.
const LAMP := 5.
const TRIM := 6.
const SILK := 7.
const TILE := 8.
const TYPE := 9.
const BULB := 10.
const CHASER := 11.
var frame := Transform3D.IDENTITY
var ticket := .0
var vertices := PackedVector3Array()
var normals := PackedVector3Array()
var paint := PackedColorArray()
var finish := PackedVector2Array()
var indices := PackedInt32Array()

func mesh() -> ArrayMesh:
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = vertices
	arrays[Mesh.ARRAY_NORMAL] = normals
	arrays[Mesh.ARRAY_COLOR] = paint
	arrays[Mesh.ARRAY_TEX_UV] = finish
	arrays[Mesh.ARRAY_INDEX] = indices
	var surface := ArrayMesh.new()
	surface.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	return surface

func face(corners: PackedVector3Array, color: Color, kind: float) -> void:
	var index := vertices.size()
	var n := (corners[2] - corners[0]).cross(corners[1] - corners[0]).normalized()
	assert(n.is_normalized())
	for p in corners:
		vertices.append(frame * p)
		normals.append(frame.basis * n)
		paint.append(color)
		finish.append(Vector2(kind, p.x + .26 if kind == SILK else ticket))
	for i in range(2, corners.size()):
		indices.append(index)
		indices.append(index + i - 1)
		indices.append(index + i)

func rod(a: Vector3, b: Vector3, r: float, ink: Color, kind := BRASS,
		n := 8, top := 1.) -> void:
	var end := a.direction_to(b)
	var u := end.cross(Y if absf(end.y) < .9 else X).normalized()
	var v := end.cross(u)
	var foot := PackedVector3Array()
	var cap := PackedVector3Array()
	for i in n:
		var w := TAU * i / n
		var off := (u * cos(w) + v * sin(w)) * r
		foot.append(a + off)
		cap.append(b + off * top)
	for i in n:
		var j := (i + 1) % n
		face([foot[i], cap[i], cap[j], foot[j]], ink, kind)
	face(foot, ink, kind)
	cap.reverse()
	face(cap, ink, kind)

# Chamfered corners on the ticket cases and on each enamelled letter.
func slab(p: Vector3, size: Vector3, color: Color, kind := PAINT, bevel := .0) -> void:
	var x := size.x * .5
	var y := size.y * .5
	var d := size.z * .5
	var b := minf(bevel, minf(x, y) * .87)
	var rim := PackedVector2Array([Vector2(-x, y), Vector2(x, y), Vector2(x,-y), Vector2(-x,-y)])
	if b > .0:
		rim = PackedVector2Array([Vector2(-x, y-b),Vector2(-x+b,y),Vector2(x-b,y),Vector2(x,y-b),
				Vector2(x,-y+b),Vector2(x-b,-y),Vector2(-x+b,-y),Vector2(-x,-y+b)])
	var near := PackedVector3Array()
	var far := PackedVector3Array()
	for a in rim:
		near.append(p + Vector3(a.x, a.y, d))
		far.append(p + Vector3(a.x, a.y, -d))
	face(near, color, kind)
	for j in rim.size():
		face([near[j-1], far[j-1], far[j], near[j]], color, kind)
	far.reverse()
	face(far, color, kind)

func stripe(a: Vector3, b: Vector3, width: float, ink: Color, kind := PAINT) -> void:
	var cross := Z.cross(a.direction_to(b)) * width * .5
	face([a - cross, a + cross, b + cross, b - cross], ink, kind)

func disc(c: Vector3, r: float, ink: Color, kind: float, n := 16) -> void:
	var rim := PackedVector3Array()
	for i in n:
		var a := TAU * i / n
		rim.append(c + Vector3(sin(a), cos(a), .0) * r)
	face(rim, ink, kind)
