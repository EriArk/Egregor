# SPDX-License-Identifier: GPL-3.0-or-later
extends RefCounted
## One indexed surface in millimetres. Each component has a local frame.
## Outline order is clockwise viewed from above (+X right, +Z down).
var frame := Transform3D.IDENTITY
var points := PackedVector3Array()
var shades := PackedColorArray()
var normals := PackedVector3Array()
var indices := PackedInt32Array()


func vertex(point: Vector3, tint: Color) -> int:
	points.append(frame * point)
	shades.append(tint)
	normals.append(Vector3.ZERO)
	return points.size()-1


func triangle(a: int, b: int, c: int) -> void:
	var face := (points[c]-points[a]).cross(points[b]-points[a]).normalized()
	normals[a] += face
	normals[b] += face
	normals[c] += face
	indices.append(a)
	indices.append(b)
	indices.append(c)


func bridge(lower: int, upper: int, count: int, closed := true) -> void:
	for i in range(count if closed else count-1):
		var j := (i+1)%count
		triangle(lower+i,lower+j,upper+i)
		triangle(lower+j,upper+j,upper+i)


func fan(center: int, start: int, count: int, bottom := false) -> void:
	for i in count:
		var j := (i+1)%count
		if bottom:
			triangle(center,start+j,start+i)
		else:
			triangle(center,start+i,start+j)


## Sweep a star-shaped footprint from the sole to the cut face. Profile
## pairs are radial scale and height. Returning inwards hollows a spoon.
func loft(outline: PackedVector2Array, profile: Array[Vector2], colors: Array[Color]) -> void:
	assert(outline.size()>=3 and profile.size()>=2 and profile.size()==colors.size())
	var count := outline.size()
	var base := vertex(Vector3.UP*profile[0].y,colors[0])
	for i in profile.size():
		var row := points.size()
		for p in outline:
			vertex(Vector3(p.x*profile[i].x,profile[i].y,p.y*profile[i].x),colors[i])
		if i == 0:
			fan(base,row,count,true)
		else:
			bridge(row-count,row,count)
	var lid := vertex(Vector3.UP*profile[-1].y,colors[-1])
	fan(lid,lid-count,count)


static func oval(rx: float, rz: float, sides: int) -> PackedVector2Array:
	var edge := PackedVector2Array()
	for i in sides:
		var a := TAU*i/sides
		edge.append(Vector2(rx*cos(a),rz*sin(a)))
	return edge


func mesh() -> ArrayMesh:
	for i in normals.size():
		normals[i] = normals[i].normalized()
	var data := []
	data.resize(Mesh.ARRAY_MAX)
	data[Mesh.ARRAY_VERTEX] = points
	data[Mesh.ARRAY_COLOR] = shades
	data[Mesh.ARRAY_NORMAL] = normals
	data[Mesh.ARRAY_INDEX] = indices
	var model := ArrayMesh.new()
	model.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,data)
	return model
