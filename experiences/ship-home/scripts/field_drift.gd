# SPDX-License-Identifier: GPL-3.0-or-later
extends RefCounted
## Sparse, finite filaments alongside inhabited approaches. Coordinates are sector metres.
static func build(parent:Node3D,sites:Array[Vector3],seed_id:int,tint:Color) -> void:
 if sites.is_empty():return
 var ink:=ShaderMaterial.new()
 ink.shader=preload("res://shaders/near_current.gdshader")
 ink.set_shader_parameter("tint",tint)
 var rng:=RandomNumberGenerator.new()
 rng.seed=72191+seed_id
 for site in sites:
  var batch:=SurfaceTool.new()
  batch.begin(Mesh.PRIMITIVE_TRIANGLES)
  var bearing:=rng.randf_range(-PI,PI)
  var axis:=Vector3(cos(bearing),.085,sin(bearing)).normalized()
  var cross_axis:=Vector3(-axis.z,0,axis.x)
  var centre:=site+cross_axis*rng.randf_range(210,420)+Vector3.UP*rng.randf_range(80,155)
  for fibre in 13:
   var origin:=axis*rng.randf_range(-350,350)+cross_axis*rng.randf_range(-25,25)+Vector3.UP*rng.randf_range(-18,18)
   var span:=rng.randf_range(65,170)
   var width:=rng.randf_range(.85,2.8)
   for j in 8:
    for corner:Vector2 in [Vector2(0,0),Vector2(1,0),Vector2(1,1),Vector2(0,0),Vector2(1,1),Vector2(0,1)]:
     var u:=(j+corner.x)/8.0
     var bend:=cross_axis*sin(u*2.8)*7+Vector3.UP*(sin(u*4.2)*3+width*(corner.y-.5))
     batch.set_uv(Vector2(u,corner.y))
     batch.add_vertex(origin+axis*((u-.5)*span)+bend)
  var wisp:=MeshInstance3D.new()
  wisp.mesh=batch.commit();wisp.material_override=ink;wisp.position=centre
  wisp.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
  wisp.visibility_range_end=1600
  parent.add_child(wisp)
