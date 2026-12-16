# SPDX-License-Identifier: GPL-3.0-or-later
extends Node3D
const Catalog:=preload("res://scripts/atlas_catalog.gd")
const FieldNoise:=preload("res://scripts/field_noise.gd")
const LAYER:=1<<15
var field:Node3D
var catalog:Catalog
var dust:=ShaderMaterial.new()
var fog_ink:=ShaderMaterial.new()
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
 var disc:=PlaneMesh.new();disc.size=Vector2.ONE*Catalog.RADIUS*2.22
 dust.shader=preload("res://shaders/atlas_disk.gdshader")
 dust.set_shader_parameter("eddies",FieldNoise.texture())
 instance(field,disc,dust,Vector3.ZERO)
 var core:=SphereMesh.new();core.radius=2.9;core.height=5.8
 var pearl:=ShaderMaterial.new();pearl.shader=preload("res://shaders/atlas_pearl.gdshader")
 instance(field,core,pearl,Vector3.ZERO)
 # One draw for all catalog positions, including wild space. No contact
 # models, terrain, population simulation or physics bodies for distant IDs.
 point_ink.shader=preload("res://shaders/atlas_regions.gdshader")
 var points:=batch(point_ink,catalog.positions.size())
 for i in catalog.positions.size():
  var p:=catalog.positions[i]
  var hue:=.5+.5*sin(atan2(p.z,p.x)*3.-p.length()*.008+p.y*.01)
  var power:=fposmod(i*.618034,1.)
  points.set_instance_transform(i,Transform3D(Basis.IDENTITY,p))
  points.set_instance_custom_data(i,Color(hue,power,float(catalog.zones[i]>=0),float(catalog.ports.has(i))))
 # Diffuse concentrations have their own distribution in 3D. In particular
 # they are not settlement icons or edges in the navigation graph.
 fog_ink.shader=preload("res://shaders/atlas_mist.gdshader")
 var fog:=batch(fog_ink,3+2*7*34)
 var rng:=RandomNumberGenerator.new();rng.seed=23118
 var n:=0
 for radius in [24.,74.,212.]:
  fog.set_instance_transform(n,Transform3D(Basis.IDENTITY.scaled(Vector3.ONE*radius),Vector3.ZERO))
  fog.set_instance_custom_data(n,Color(1.,.47,.14,.23/(n+1)))
  n+=1
 for side in [-1,1]:
  for strand in 7:
   var angle:=rng.randf_range(0,TAU)
   var reach:=rng.randf_range(245,575)
   var crest:=rng.randf_range(91,222)
   var dye:=Color(.16,.53,.76).lerp(Color(.56,.27,.68),rng.randf())
   for j in 34:
    var t:=(j+1)/35.
    var r:=reach*pow(sin(t*PI*.5),1.8)
    var turn:=angle+1.13*t
    var p:=Vector3(cos(turn)*r,side*crest*sin(t*PI),sin(turn)*r)
    var size:=rng.randf_range(49,108)*(.49+t)
    var glow:=Color(1.,.43,.14).lerp(dye,smoothstep(.06,.64,t))
    glow.a=rng.randf_range(.007,.027)*smoothstep(0.,.17,t)
    fog.set_instance_transform(n,Transform3D(Basis.IDENTITY.scaled(Vector3.ONE*size),p))
    fog.set_instance_custom_data(n,glow)
    n+=1

func set_zoom(distance:float) -> void:
 if is_equal_approx(last_distance,distance):return
 last_distance=distance
 var fade:=smoothstep(100.,840.,distance)
 dust.set_shader_parameter("opacity",.13+.87*fade)
 fog_ink.set_shader_parameter("opacity",.12+.88*fade)
 point_ink.set_shader_parameter("focus_distance",distance)
