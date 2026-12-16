# SPDX-License-Identifier: GPL-3.0-or-later
extends Node3D
const Catalog:=preload("res://scripts/atlas_catalog.gd")
const FieldNoise:=preload("res://scripts/field_noise.gd")
const LAYER:=1<<15
var field:Node3D
var catalog:Catalog
var currents:=ShaderMaterial.new()
var borders:=ShaderMaterial.new()
var point_ink:=ShaderMaterial.new()
var last_distance:=-1.

func instance(parent:Node3D,geometry:Mesh,ink:Material,at:Vector3) -> void:
 var node:=MeshInstance3D.new();node.mesh=geometry;node.material_override=ink
 node.layers=LAYER;node.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
 parent.add_child(node);node.position=at

func batch(ink:ShaderMaterial,count:int) -> MultiMesh:
 var node:=MultiMeshInstance3D.new()
 node.layers=LAYER;node.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
 var data:=MultiMesh.new()
 data.transform_format=MultiMesh.TRANSFORM_3D
 data.use_custom_data=true
 data.mesh=QuadMesh.new()
 data.instance_count=count
 node.multimesh=data
 node.material_override=ink
 field.add_child(node)
 return data

func ready_field() -> void:
 field=Node3D.new();add_child(field)
 catalog=Catalog.new()
 build_currents()
 build_sectors()
 # One draw for all catalog positions, including wild space. No contact
 # models, terrain, population simulation or physics bodies for distant IDs.
 point_ink.shader=preload("res://shaders/atlas_regions.gdshader")
 var points:=batch(point_ink,catalog.positions.size())
 for i in catalog.positions.size():
  var p:=catalog.positions[i]
  var kind:=catalog.signatures[i]
  var tint:=catalog.colour(i).srgb_to_linear()
  if catalog.zones[i]>=0:tint.a=1.
  elif kind==Catalog.Signature.RIFT:tint=Color(.84,.25,.59,.72)
  elif kind==Catalog.Signature.KNOT:tint=Color(.21,.55,.87,.48)
  else:tint=Color(.17,.36,.57,.12).lerp(Color(.43,.31,.61,.12),catalog.distortion[i])
  points.set_instance_transform(i,Transform3D(Basis.IDENTITY,p))
  points.set_instance_custom_data(i,tint)

func build_currents() -> void:
 var weave:=SurfaceTool.new()
 weave.begin(Mesh.PRIMITIVE_TRIANGLES)
 var base:=0
 for i in catalog.currents.size():
  var path:=catalog.currents[i].get_baked_points()
  var tint:=Color("3fc4d3").lerp(Color("b37ff5"),.5+.5*sin(i*1.9))
  for j in path.size():
   var t:=j/float(path.size()-1)
   var tangent:=(path[mini(j+1,path.size()-1)]-path[maxi(j-1,0)]).normalized()
   var span:=lerpf(12.,68.,smoothstep(0.,.57,t))*(.92+.23*sin(t*11.+i))
   var dye:=Color("ddabc3").lerp(tint,smoothstep(.04,.36,t)).srgb_to_linear()
   for side:float in [-1.,1.]:
    weave.set_color(dye)
    weave.set_normal(tangent)
    weave.set_uv(Vector2(t,side))
    weave.set_uv2(Vector2(span,i*.63))
    weave.add_vertex(path[j])
   if j>0:
    var k:=base+2*j
    for offset:int in [-2,-1,0,0,-1,1]:weave.add_index(k+offset)
  base+=path.size()*2
 currents.shader=preload("res://shaders/atlas_flow.gdshader")
 currents.set_shader_parameter("eddies",FieldNoise.texture())
 instance(field,weave.commit(),currents,Vector3.ZERO)

func build_sectors() -> void:
 var land:=SurfaceTool.new()
 land.begin(Mesh.PRIMITIVE_TRIANGLES)
 for zone in catalog.sectors.size():
  var polygon:=catalog.sectors[zone]
  var centre:Vector3=Catalog.ANCHORS[zone]
  var tint:=catalog.colour(catalog.centres[zone]).srgb_to_linear()
  for j in polygon.size():
   land.set_color(tint)
   land.set_uv(Vector2.RIGHT)
   land.add_vertex(centre)
   for q:Vector2 in [polygon[j-1],polygon[j]]:
    land.set_uv(Vector2.ZERO)
    land.add_vertex(Vector3(q.x,0.,q.y))
 borders.shader=preload("res://shaders/atlas_claims.gdshader")
 instance(field,land.commit(),borders,Vector3.ZERO)

func set_zoom(distance:float) -> void:
 if is_equal_approx(last_distance,distance):return
 last_distance=distance
 currents.set_shader_parameter("opacity",.18+.82*smoothstep(100.,840.,distance))
 borders.set_shader_parameter("opacity",smoothstep(25.,112.,distance))
 point_ink.set_shader_parameter("focus_distance",distance)
