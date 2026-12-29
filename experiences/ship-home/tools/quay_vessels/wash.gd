# SPDX-License-Identifier: GPL-3.0-or-later
extends RefCounted
## Cut the foam carrier at the actual load waterline of each loft.
const Yard := preload("yard.gd")
const Boat := preload("res://scripts/quay_vessels/boat.gd")
var points := PackedVector3Array()
var uv := PackedVector2Array()
var normals := PackedVector3Array()
var triangles := PackedInt32Array()

func strip(p: Vector3, a: Vector2, q: Vector3, b: Vector2, first: bool) -> void:
	var i := points.size()
	points.append(p)
	points.append(q)
	uv.append(a)
	uv.append(b)
	normals.append(Vector3.UP)
	normals.append(Vector3.UP)
	if not first: triangles.append_array(PackedInt32Array([i-2,i-1,i, i-1,i+1,i]))

func build(id: int) -> ArrayMesh:
	var hull := Yard.new()
	hull.setup(id,false,false)
	var aft: Vector4 = hull.sections[0]
	for hand: float in Yard.HANDS:
		for i in hull.sections.size():
			var s: Vector4 = hull.sections[i]
			var height := (s.w+Boat.WATER)/(s.w+s.z)
			var w := .0
			for j in range(1,Yard.LINES.size()):
				var a: Array = Yard.LINES[j-1]
				var b: Array = Yard.LINES[j]
				if b[0]>=height:
					w = lerpf(a[1],b[1],inverse_lerp(a[0],b[0],height))
					break
			var p := hull.at(s,height,w,hand)+Vector3.UP*.017
			var offset := minf(.584,1.767-absf(p.z))
			# Negative side coordinate carries a fade at both tips.
			var fade := -.001 if i==0 else -1.
			strip(p-Vector3.BACK*hand*.127,Vector2(-.127,fade),
					p+Vector3.BACK*hand*offset,Vector2(offset,fade),i==0)
			if i==hull.sections.size()-1:
				strip(Vector3(6.25,p.y,.0),Vector2(.27,-.001),
						Vector3(6.28,p.y,hand*.39),Vector2(.72,-.001),false)
		var start: float = [aft.x+.33,aft.x+.27,-5.44][id]
		var centre: float = [.395,.683,.819][id]
		for j in 5:
			var u := j/4.
			var p := Vector3(lerpf(start,-6.375,u),Boat.WATER+.018,0.)
			var r := centre+u*.17
			strip(p,Vector2(-r,u),p+Vector3.BACK*hand*1.765,Vector2(1.765-r,u),j==0)
	var data := []
	data.resize(Mesh.ARRAY_MAX)
	data[Mesh.ARRAY_VERTEX] = points
	data[Mesh.ARRAY_TEX_UV] = uv
	data[Mesh.ARRAY_NORMAL] = normals
	data[Mesh.ARRAY_INDEX] = triangles
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,data)
	return mesh
