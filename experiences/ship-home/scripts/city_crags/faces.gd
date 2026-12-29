# SPDX-License-Identifier: GPL-3.0-or-later
extends RefCounted
## Each sector shares a bedding mesh and swaps only the chip panels.
const Strata = preload("strata.gd")
const LOD = preload("../scenery_lod.gd")
const REACH := 2240.

class Sheet:
	var points := PackedVector3Array()
	var normals := PackedVector3Array()
	var pigment := PackedColorArray()
	var marks := PackedVector2Array()
	var indices := PackedInt32Array()

	func vertex(cut: Strata.Cut, k: int, face: Vector3, round_edge := true) -> void:
		var n := face
		if round_edge:
			var along := cut.normals[k]
			var turn := smoothstep(.39,.961,face.dot(along))
			n = face.lerp(along,.72*turn).normalized()
		points.append(cut.points[k])
		normals.append(n)
		pigment.append(cut.colors[k])
		marks.append(cut.wear[k])

	func triangle(a: int, b: int, c: int) -> void:
		indices.append(a)
		indices.append(b)
		indices.append(c)

	func panel(left: Strata.Cut, right: Strata.Cut, lo: int, hi: int) -> void:
		var a := left.points[lo]
		var b := left.points[hi]
		var c := right.points[hi]
		var d := right.points[lo]
		var k := points.size()
		# At a cap the extra chip edges contract to their exact endpoints.
		if a == b:
			var normal := (d-a).cross(c-a).normalized()
			vertex(left,lo,normal)
			vertex(right,hi,normal)
			vertex(right,lo,normal)
			triangle(k,k+1,k+2)
			return
		if c == d:
			var normal := (c-a).cross(b-a).normalized()
			vertex(left,lo,normal)
			vertex(left,hi,normal)
			vertex(right,hi,normal)
			triangle(k,k+1,k+2)
			return
		# Split a twisted quad across its shorter diagonal. Let the harder
		# corner show through the rounded normals at an actual fracture.
		var flip := b.distance_squared_to(d) < a.distance_squared_to(c)
		var u := ((d-a) if flip else (c-a)).cross(b-a).normalized()
		var v := (d-b).cross(c-b).normalized() if flip else (d-a).cross(c-a).normalized()
		var n := (u+v).normalized()
		vertex(left,lo,u if flip else n)
		vertex(left,hi,n if flip else u)
		vertex(right,hi,v if flip else n)
		vertex(right,lo,n if flip else v)
		if flip:
			triangle(k,k+1,k+3)
			triangle(k+1,k+2,k+3)
		else:
			triangle(k,k+1,k+2)
			triangle(k,k+2,k+3)

	func cap(cut: Strata.Cut, start: bool) -> void:
		var first := points.size()
		var p := cut.points
		var n := (p[15]-p[0]).cross(p[1]-p[0]).normalized()
		if start:
			n = -n
		for i in Strata.SIDES:
			vertex(cut,i,n,false)
		for j in range(0,Strata.CAP.size(),3):
			var a: int = first+Strata.CAP[j]
			var b: int = first+Strata.CAP[j+1]
			var c: int = first+Strata.CAP[j+2]
			if start:
				triangle(a,c,b)
			else:
				triangle(a,b,c)

	func shape() -> PackedVector3Array:
		var faces := PackedVector3Array()
		faces.resize(indices.size())
		for i in indices.size():
			faces[i] = points[indices[i]]
		return faces

	func mesh(material: ShaderMaterial) -> ArrayMesh:
		var data := []
		data.resize(Mesh.ARRAY_MAX)
		data[Mesh.ARRAY_VERTEX] = points
		data[Mesh.ARRAY_NORMAL] = normals
		data[Mesh.ARRAY_COLOR] = pigment
		data[Mesh.ARRAY_TEX_UV] = marks
		data[Mesh.ARRAY_INDEX] = indices
		var surface := ArrayMesh.new()
		surface.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,data)
		surface.surface_set_material(0,material)
		return surface

var shell := Sheet.new()
var distant := Sheet.new()
var detail := Sheet.new()

static func mineral() -> ShaderMaterial:
	var paint := ShaderMaterial.new()
	paint.shader = preload("gneiss.gdshader")
	for channel: String in ["granite","fault","ripples"]:
		paint.set_shader_parameter(channel,load("res://assets/pier03/coast/"+channel+".res"))
	return paint

func join(cuts: Array[Strata.Cut]) -> void:
	shell.cap(cuts.front(),true)
	shell.cap(cuts.back(),false)
	for j in Strata.SIDES:
		var top := (j+1)%Strata.SIDES
		var extra: int = Strata.SPLITS.get(j,-1)
		for i in cuts.size()-1:
			var a := cuts[i]
			var b := cuts[i+1]
			if extra < 0:
				shell.panel(a,b,j,top)
			else:
				distant.panel(a,b,j,top)
				detail.panel(a,b,j,extra)
				detail.panel(a,b,extra,extra+1)
				detail.panel(a,b,extra+1,top)

static func _band(parent: Node3D, label: String, surface: ArrayMesh, bounds: AABB,
		first: float, last: float) -> void:
	var view := MeshInstance3D.new()
	view.name = label
	view.mesh = surface
	view.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	LOD.band(view,bounds,first,last)
	parent.add_child(view)

func install(parent: StaticBody3D, label: String, paint: ShaderMaterial) -> void:
	if shell.indices.is_empty():
		return
	# Use the actual visible indices for the walk skin, including the
	# undersides of the wave cuts. No bounding walls or separate proxy.
	var triangles := shell.shape()
	triangles.append_array(detail.shape())
	var skin := ConcavePolygonShape3D.new()
	skin.set_faces(triangles)
	var shape := CollisionShape3D.new()
	shape.name = label+"Skin"
	shape.shape = skin
	parent.add_child(shape)
	var body := shell.mesh(paint)
	var close := detail.mesh(paint)
	var far_mesh := distant.mesh(paint)
	var bounds := body.get_aabb().merge(close.get_aabb()).grow(.05)
	# Even Near (.5 distance) keeps the finest cut around a walker at
	# either end of the sector. Both replacement panels use the same AABB.
	var reach := bounds.size.length()+96.
	_band(parent,label+"Bedding",body,bounds,0.,REACH)
	_band(parent,label+"Face",far_mesh,bounds,reach,REACH)
	_band(parent,label+"Joint",close,bounds,0.,reach)
