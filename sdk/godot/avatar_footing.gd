# SPDX-License-Identifier: GPL-3.0-or-later
extends "limb_ik.gd"
## Optional physics-frame pass after retargeting. +Y up, uniform rig scale.
## Each trace samples the floor under one sole, never the owner's capsule.
var _trace:=PhysicsRayQueryParameters3D.new()
var _legs:Array[Vector4i]=[]
var _levels:Array[float]=[0.0,0.0]
var _normals:Array[Vector3]=[Vector3.UP,Vector3.UP]
var _hips:int
var _active:=false

func setup(skeleton:Skeleton3D,body:CharacterBody3D) -> void:
 bind(skeleton)
 _hips=bones.pelvis
 _trace.exclude=[body.get_rid()]
 _legs.clear()
 for side in ["L","R"]:
  _legs.append(Vector4i(bones["thigh."+side],bones["shin."+side],bones["foot."+side],bones["toes."+side]))
 reset()

func reset() -> void:
 _active=false
 _levels.fill(0.0)
 _normals.fill(Vector3.UP)

func _sample(body:CharacterBody3D,index:int,delta:float,limit:float) -> void:
 var leg:=_legs[index]
 var at:=rig.to_global(point(leg.z).lerp(point(leg.w),.5))
 at.y=body.global_position.y
 _trace.from=at+Vector3.UP*limit
 _trace.to=at-Vector3.UP*limit
 var hit:=body.get_world_3d().direct_space_state.intersect_ray(_trace)
 var level:=0.0
 var normal:=Vector3.UP
 if not hit.is_empty() and hit.normal.y>=cos(body.floor_max_angle):
  level=hit.position.y-at.y
  normal=hit.normal
 # A foot over a ledge must not pull the pelvis down to a different deck.
 var blend:=1.0-exp(-delta*38.0) if _active else 1.0
 _levels[index]=lerpf(_levels[index],level,blend)
 _normals[index]=_normals[index].lerp(normal,blend).normalized()

func _move_hips(offset:Vector3) -> void:
 var parent:=rig.get_bone_parent(_hips)
 var basis:=rig.get_bone_global_pose(parent).basis if parent>=0 else Basis.IDENTITY
 rig.set_bone_pose_position(_hips,rig.get_bone_pose_position(_hips)+basis.inverse()*offset)

func apply(body:CharacterBody3D,delta:float,clip:String,radius:float) -> void:
 if not body.is_on_floor() or clip in ["Roll","mobility/jetpack","mobility/bullet_jump"]:
  if _active:reset()
  return
 var scale_y:=rig.global_basis.y.length()
 var world_to_rig:=rig.global_basis.inverse()
 if clip=="mobility/slide":
  # A sliding body rests on its hip, not two planted feet.
  if _active:reset()
  var n:=body.get_floor_normal()
  if n.y<.9999:
   var turn:=Basis(Quaternion(Vector3.UP,(world_to_rig*n).normalized()))
   var hips:=rig.get_bone_global_pose(_hips)
   var rotated:=Transform3D(turn,Vector3.ZERO)*hips
   rotated.origin.y-=radius*(1.0/maxf(.65,n.y)-1.0)/scale_y
   rig.set_bone_global_pose(_hips,rotated)
  return
 _trace.collision_mask=body.collision_mask
 for i in 2:_sample(body,i,delta,.16*scale_y)
 _active=true
 if maxf(absf(_levels[0]),absf(_levels[1]))<.003 and minf(_normals[0].y,_normals[1].y)>.9999:return
 # Translate the pelvis once, then shorten the uphill leg by bending the
 # knee. Preserve the donor's swing height, foot roll and bone lengths.
 var lower:=minf(_levels[0],_levels[1])
 var shift:=world_to_rig*(Vector3.UP*lower)
 _move_hips(shift)
 for i in 2:
  var leg:=_legs[i]
  var normal:Vector3=(world_to_rig*_normals[i]).normalized()
  var turn:=Basis(Quaternion(Vector3.UP,normal))
  var foot:=rig.get_bone_global_pose(leg.z)
  var ankle:=foot.origin
  var contact:=ankle.lerp(point(leg.w),.5)
  var dest:=contact+turn*(ankle-contact)+world_to_rig*(Vector3.UP*(_levels[i]-lower))
  var pole:=rig.global_basis*Vector3(.09 if i==0 else -.09,0,1)
  if dest.distance_squared_to(ankle)>.000001:
   reach(leg.x,leg.y,leg.z,rig.to_global(dest),pole)
  var parent:=rig.get_bone_global_pose(leg.y).basis
  rig.set_bone_pose_rotation(leg.z,(parent.inverse()*turn*foot.basis).get_rotation_quaternion())
