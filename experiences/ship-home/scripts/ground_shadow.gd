# SPDX-License-Identifier: GPL-3.0-or-later
extends MeshInstance3D
## One soft contact patch for the pilot on either deck or ashore.
## Reuse the capsule contact. Only cast an extra ray during a jump.
var contacts:=ShaderMaterial.new()
var rig:Skeleton3D
var feet:PackedInt32Array
var plaza:Node3D
var probe:=PhysicsRayQueryParameters3D.new()

func _init() -> void:
 hide()
 contacts.shader=preload("res://shaders/soles.gdshader")
 cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
 var mat:=ShaderMaterial.new()
 mat.shader=preload("res://shaders/contact_shadow.gdshader")
 var plane:=PlaneMesh.new();plane.size=Vector2(1.35,1.35);plane.material=mat
 mesh=plane

func bind(skeleton:Skeleton3D) -> void:
 rig=skeleton
 feet.clear()
 material_override=null
 if not rig:return
 for id in ["foot.L","toes.L","foot.R","toes.R"]:
  var i:=rig.find_bone(id)
  if i<0:return
  feet.append(i)
 material_override=contacts

func _sole(local:Transform3D,index:int,key:StringName) -> float:
 var a:=local*rig.get_bone_global_pose(feet[index]).origin
 var b:=local*rig.get_bone_global_pose(feet[index+1]).origin
 contacts.set_shader_parameter(key,Vector4(a.x,a.z,b.x,b.z))
 # Let a rising shoe lose contact while the softer shadow stays on the floor.
 return 1.-smoothstep(.085,.28,minf(a.y,b.y))

func follow(body:CharacterBody3D,radius:float,sun:DirectionalLight3D) -> void:
 var normal:=Vector3.UP
 var at:=body.global_position
 var height:=0.0
 # A teleport or floor snap can leave a stale on-floor flag with no normal.
 if body.is_on_floor() and body.get_floor_normal().y>.001:
  normal=body.get_floor_normal().normalized()
  at.y-=radius*(1.0/maxf(normal.y,.65)-1.0)
 else:
  if probe.exclude.is_empty():probe.exclude=[body.get_rid()]
  probe.collision_mask=body.collision_mask
  probe.from=at+Vector3.UP*.05;probe.to=at+Vector3.DOWN*1.65
  var floor_hit:=body.get_world_3d().direct_space_state.intersect_ray(probe)
  if floor_hit.is_empty() or floor_hit.normal.y<.65:
   hide();return
  normal=floor_hit.normal;at=floor_hit.position
  height=clampf((body.global_position.y-at.y)/1.65,0,1)
 transparency=sqrt(height)
 var centre:=at+normal*.025
 if is_instance_valid(plaza):
  # The market tiles sit 24 mm above their walk collider. Floor snap can
  # put the plane underneath. Allow the same clearance across tile seams.
  var local:=plaza.to_local(centre)
  if absf(local.y-.024)<.04:
   local.y=.034
   centre=plaza.to_global(local)
 global_transform=Transform3D(Basis(Quaternion(Vector3.UP,normal)),centre)
 if material_override==contacts and is_instance_valid(rig):
  var local:=global_transform.affine_inverse()*rig.global_transform
  contacts.set_shader_parameter("weight",Vector2(_sole(local,0,&"left_sole"),_sole(local,2,&"right_sole")))
  var ray:=global_basis.inverse()*sun.global_basis.z if is_instance_valid(sun) else Vector3.ZERO
  contacts.set_shader_parameter("sun",-Vector2(ray.x,ray.z)*.235)
 show()
