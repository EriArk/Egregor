# SPDX-License-Identifier: GPL-3.0-or-later
extends RefCounted
## Reuse one set of finishes across instances. Per-surface overrides keep
## the real pivots and native LODs intact through ShipInterior.batch_static.
const Trim = preload("res://scripts/hull_trim.gd")
const Finish = preload("res://scripts/cabin_finishes.gd")
const METAL = preload("res://shaders/wayfarer_engine.gdshader")
const GLASS = preload("res://shaders/wayfarer_engine_glass.gdshader")
const RADIANCE = preload("res://assets/wayfarer_engine/radiance.res")
const CONTACTS = preload("res://assets/wayfarer_engine/contacts.res")
static var panorama:ImageTexture
static var footings:ImageTexture
var coat := ShaderMaterial.new()
var crystal := ShaderMaterial.new()
var casts_shadows:=false

func _init(exterior := false) -> void:
 if not panorama:panorama=ImageTexture.create_from_image(RADIANCE)
 if not footings:footings=ImageTexture.create_from_image(CONTACTS)
 casts_shadows=exterior
 coat.shader=METAL
 coat.set_shader_parameter("radiance",panorama)
 coat.set_shader_parameter("grain",Finish.MASKS)
 coat.set_shader_parameter("veneer",Finish.VENEER)
 coat.set_shader_parameter("exterior",exterior)
 crystal.shader=GLASS
 crystal.set_shader_parameter("radiance",panorama)
 crystal.set_shader_parameter("exterior",exterior)

func floor_finish(finish:ShaderMaterial) -> void:
 finish.set_shader_parameter("radiance",panorama)
 finish.set_shader_parameter("footings",footings)

func fit(anchor:Node3D, title:String, mesh:ArrayMesh, position:=Vector3.ZERO, angle:=0.) -> MeshInstance3D:
 var fitting:=MeshInstance3D.new()
 fitting.name=title
 fitting.mesh=mesh
 fitting.position=position
 fitting.rotation.y=angle
 fitting.lod_bias=.67 if casts_shadows else .31
 if not casts_shadows:fitting.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
 for i in mesh.get_surface_count():
  fitting.set_surface_override_material(i,crystal if mesh.surface_get_name(i)=="Crystal" else coat)
 Trim.mark(fitting,Trim.SAUCER)
 anchor.add_child(fitting)
 return fitting

func replace(anchor:Node3D) -> void:
 for mesh:MeshInstance3D in anchor.find_children("*","MeshInstance3D",true,false):
  if mesh.visible and not mesh.get_meta("collision_only",false) and Trim.variant(mesh,anchor)==&"":
   Trim.mark(mesh,Trim.HAULER)
