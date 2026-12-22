# SPDX-License-Identifier: MIT
# Small Magic 2.2.1, src/beam.js, spells.js, flames.js, sigil.js.
# Copyright (c) 2026 Patch. Godot adaptation, see SMALL_MAGIC_LICENSE.txt.
extends RefCounted
const Fields=preload("../spell_elements.gd")
const E=Fields.Kind
const Stroke=preload("stroke.gd")
const STREAM=preload("stream.gdshader")
const GUST=preload("gust.gdshader")
const FLAMES=preload("flames.gdshader")
const MOTES=preload("motes.gdshader")
const SEAL=preload("seal.gdshader")
const LIGHTNING=preload("stroke.gdshader")
const PETALS:=[Color(1,.55,.75),Color(1,.97,.9),Color(1,.85,.3),Color(.35,.72,.16),Color(.5,.82,.2)]
static var meshes:={}

static func _sheet(shader: Shader,kind: int) -> ArrayMesh:
	var key:=shader.resource_path+str(kind if shader==MOTES else -1)
	if meshes.has(key):return meshes[key]
	var rows:=56 if shader==MOTES else (15 if shader==GUST else 1)
	var steps:=1 if shader==MOTES else (18 if shader==GUST else 32)
	var rng:=RandomNumberGenerator.new()
	rng.seed=171
	var st:=SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in rows:
		var params:=Vector2(rng.randf(),rng.randf())
		if shader==GUST:params.x=params.x*2.-1.
		var tint:=Color.WHITE
		if kind==E.GROWTH or kind==E.WIND:tint=PETALS[i%PETALS.size()]
		if kind==E.FIRE:tint=Color(1,.46+.45*params.x,.08)
		for j in steps:
			for k in [0,1,2,2,1,3]:
				var uv:=Vector2((j+float(k>=2))/steps,k%2)
				st.set_uv(uv)
				st.set_uv2(params)
				st.set_color(tint)
				st.add_vertex(Vector3(uv.x,uv.y,0.))
	var mesh:=st.commit()
	meshes[key]=mesh
	return mesh

static func _part(parent: Node3D, shader: Shader, geometry: Mesh, params: Dictionary) -> MeshInstance3D:
	var node:=MeshInstance3D.new()
	var material:=ShaderMaterial.new()
	material.shader=shader
	for key in params:material.set_shader_parameter(key,params[key])
	node.mesh=geometry
	node.material_override=material
	node.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	node.extra_cull_margin=19.
	parent.add_child(node)
	return node

static func stream(parent: Node3D,kind: int,link: bool) -> MeshInstance3D:
	var c:Color=Fields.COLORS[kind]
	var frost:=kind==E.FROST
	return _part(parent,STREAM,_sheet(STREAM,kind),{
		"primary":Color("388afa") if frost else c,
		"bright":Color("fff189") if kind==E.GROWTH else c.lightened(.76),
		"binding":link,"widths":Vector2(.12,.18) if link else Vector2(.027,.55 if frost else .38)})

static func motes(parent: Node3D,kind: int,link: bool,area: bool) -> MeshInstance3D:
	return _part(parent,MOTES,_sheet(MOTES,kind),{"kind":kind,"orbit":link,"area":area,"tint":Fields.COLORS[kind]})

static func gust(parent: Node3D) -> MeshInstance3D:
	return _part(parent,GUST,_sheet(GUST,E.WIND),{})

static func lightning(parent: Node3D,kind: int) -> MeshInstance3D:
	return _part(parent,LIGHTNING,null,{"tint":Fields.COLORS[kind]})

static func seal(parent: Node3D,kind: int,link: bool) -> MeshInstance3D:
	var plane:=PlaneMesh.new()
	plane.size=Vector2.ONE*2.
	var sides:float=[6.,8.,3.,4.,5.][Fields.parts(kind).x]
	return _part(parent,SEAL,plane,{"points":sides,"binding":link,"tint":Fields.COLORS[kind]})

static func flames(parent: Node3D,feet: PackedVector3Array,wide: float,height: float,lean:=0.) -> MeshInstance3D:
	var st:=SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in feet.size():
		var factor:=.86+.14*cos(i*2.3)
		for k in [0,1,2,2,1,3]:
			var uv:=Vector2(k%2,int(k>=2))
			st.set_uv(uv)
			st.set_uv2(Vector2(wide,height)*factor)
			st.add_vertex(feet[i]+Vector3(uv.x,uv.y,0.)*.0001)
	return _part(parent,FLAMES,st.commit(),{"lean":lean})
