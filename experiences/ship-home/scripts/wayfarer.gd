# SPDX-License-Identifier: GPL-3.0-or-later
extends RefCounted
## Upper deck fittings. Mounted at the same moving joints and deck frames
## as their interaction targets. Mesh LODs and irradiance are built offline.
const Trim = preload("res://scripts/hull_trim.gd")
const BASE = "res://assets/wayfarer/"
var paint := ShaderMaterial.new()
var pane := ShaderMaterial.new()
var aft_walls:StaticBody3D
var gallery := preload("res://scripts/wayfarer_pictures.gd").new()
var tread := preload("res://scripts/wayfarer_tread.gd").new()
const TREAD_FIELD = preload("res://assets/wayfarer/contacts.res")
const CABIN_PROBE = preload("res://assets/wayfarer/radiance.res")

func _init() -> void:
 paint.shader=preload("res://shaders/wayfarer.gdshader")
 pane.shader=preload("res://shaders/wayfarer_glass.gdshader")

func mount(parent:Node3D, key:String, quality:=.39) -> MeshInstance3D:
 if not paint.get_shader_parameter("grain"):
  paint.set_shader_parameter("grain",preload("res://scripts/pier03/wharf/wharf.gd")._map("grain"))
 var part:=MeshInstance3D.new()
 var mesh:=load(BASE+key+".res") as ArrayMesh
 part.name=key.to_pascal_case()
 part.mesh=mesh
 part.lod_bias=quality
 part.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
 for i in mesh.get_surface_count():
  part.set_surface_override_material(i,pane if mesh.surface_get_name(i)=="Crystal" else paint)
 Trim.mark(part,Trim.SAUCER)
 parent.add_child(part)
 return part

func build(salon:Node3D,roof:Node3D,art) -> void:
 var room:=ImageTexture.create_from_image(CABIN_PROBE)
 var fixed:=ImageTexture.create_from_image(TREAD_FIELD)
 tread.paint([])
 art.deck_finish.set_shader_parameter("built_in",fixed)
 for surface:ShaderMaterial in [paint,art.deck_finish]:
  surface.set_shader_parameter("loose",tread.texture)
  surface.set_shader_parameter("panorama",room)
 # Split only at structural joints. The camera can reject the quarter
 # behind it without cutting through a seat, window frame or ceiling rib.
 for i in 4:
  mount(salon,"liner%d"%i,.24)
  mount(roof,"ribs%d"%i,.18)
 # Both skins share their curvature, even on the shortest scenery setting.
 mount(roof,"vault",2.)
 mount(roof,"orrery",.34)
 mount(salon,"fore",.23)
 mount(salon,"bridge",.26)
 mount(salon,"valance",.52)
 mount(salon,"bunk",.47)
 mount(salon,"filter",.32)
 mount(salon,"library",.49)
 var bulkhead:=mount(salon,"chart",.33)
 # Recess the original enamel route chart above the planter.
 var chart:MeshInstance3D=art.enamel_print(bulkhead,preload("res://assets/cabin/route-inlay.svg"),Vector2(.88,.55))
 chart.rotation.y=PI-atan2(.234,1.074)
 chart.position=Vector3(-2.798,1.565,4.982)+chart.basis.z*.065

 # The inset walls in tools/wayfarer/inlay.py are forward of the
 # pressure hull. Join their ends to the existing cabin colliders.
 aft_walls=StaticBody3D.new()
 aft_walls.name="AftWalls"
 aft_walls.collision_mask=0
 salon.add_child(aft_walls)
 # Galley jamb, curved plant recess, chart and berth.
 _wall([Vector2(-3.48,3.79),Vector2(-3.61,4.43),Vector2(-3.56,4.72),
        Vector2(-3.335,4.865),Vector2(-2.261,5.099),Vector2(-1.835,5.136)])
 # The tank meets the side of the changing booth. Keep the aisle
 # entrance open and follow the curve back to the berth cheek.
 _wall([Vector2(4.08,2.85),Vector2(3.93,3.062),Vector2(3.304,3.554),Vector2(3.04,3.57)])
 _wall([Vector2(2.67,3.27),Vector2(3.04,3.57),Vector2(3.05,4.02),
        Vector2(2.948,4.285),Vector2(2.693,4.48),Vector2(2.68,4.64)])

func _wall(path:Array[Vector2]) -> void:
 for i in range(1,path.size()):
  var edge:=path[i]-path[i-1]
  var mid:=(path[i]+path[i-1])*.5
  var box:=BoxShape3D.new()
  box.size=Vector3(.09,2.2,edge.length()+.03)
  var panel:=CollisionShape3D.new()
  panel.shape=box
  panel.position=Vector3(mid.x,1.1,mid.y)
  panel.rotation.y=atan2(edge.x,edge.y)
  aft_walls.add_child(panel)

func dim(value:float) -> void:
 paint.set_shader_parameter("pilot_dim",value)
 pane.set_shader_parameter("pilot_dim",value)

func pilot(seat:Node3D, chair, captain:bool) -> void:
 Trim.original_visuals(seat)
 mount(seat,"_anchor")
 mount(chair.rail if captain else seat,"_carriage")
 mount(chair.shell if captain else seat,"_pilot",.38)
 for i in [-1,1]:
  var joint:Node3D=chair.hinges[i].get_child(0) if captain else seat
  mount(joint,"_right" if i>0 else "_left",.41)

func bridge(root:Node3D,controls:Node3D) -> void:
 Trim.original_visuals(root)
 mount(root,"_coaming",.41).position.z=-.84
 mount(controls,"_pods",.49)

func grip(lever:Node3D,stick:bool) -> void:
 Trim.original_visuals(lever)
 mount(lever,"_stick" if stick else "_throttle",1.)

func locker(rack:Node3D) -> void:
 Trim.original_visuals(rack)
 mount(rack,"_rack")
