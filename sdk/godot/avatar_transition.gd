# SPDX-License-Identifier: GPL-3.0-or-later
extends RefCounted
## Presentation-only transitions. Capture before changing anchors, then supply
## the fitted destination pose. Collision, seat ownership and input stay live.
var rig:Skeleton3D
var model:Node3D
var motion:Node
var start:Transform3D
var goal:Transform3D
var first:Array[Transform3D]=[]
var last:Array[Transform3D]=[]
var active:=false
var entering:=false
var bed:=false
var progress:=0.
var duration:=.6
var clip:=""
var stepping:=false
var tread:Vector3

func capture(body:Node3D,driver:Node) -> void:
 active=false
 model=body;motion=driver
 if not is_instance_valid(driver):return
 rig=driver.target
 start=model.global_transform
 _record(first)

func _record(poses:Array[Transform3D]):
 poses.resize(rig.get_bone_count())
 for i in poses.size():poses[i]=rig.get_bone_pose(i)

func begin(sitting:bool,lying:=false,step_world:Variant=null) -> void:
 if not is_instance_valid(motion) or not is_instance_valid(rig):return
 # Source and destination use the current parent even after a remote
 # character's logical root has already snapped to the seat.
 start=model.get_parent_node_3d().global_transform.affine_inverse()*start
 goal=model.transform
 stepping=step_world is Vector3
 if stepping:tread=model.get_parent_node_3d().to_local(step_world)
 if start.origin.distance_to(goal.origin)>3.2:return
 _record(last)
 entering=sitting;bed=lying
 duration=(.82 if sitting else .62) if bed else (.68 if sitting else .48)
 if stepping:duration=.86
 clip="Sitting_Enter" if sitting else "Sitting_Exit"
 if bed or not motion.player.has_animation(clip):clip=""
 progress=0.;active=true
 if not clip.is_empty():motion.pose_at_rest(clip)
 model.transform=start
 _blend(first,1.)

func _blend(poses:Array[Transform3D],weight:float) -> void:
 if weight<=0.:return
 for i in poses.size():
  var pose:=poses[i]
  if weight<1.:pose=rig.get_bone_pose(i).interpolate_with(pose,weight)
  rig.set_bone_pose_position(i,pose.origin)
  rig.set_bone_pose_rotation(i,pose.basis.get_rotation_quaternion().normalized())

func finish() -> void:
 if not active:return
 active=false;progress=1.
 if not is_instance_valid(model) or not is_instance_valid(motion):return
 model.transform=goal
 motion.pose_at_rest("Sitting_Idle" if entering and not bed else "Idle")
 _blend(last,1.)

func advance(dt:float) -> void:
 if not active:return
 progress=minf(1.,progress+dt/duration)
 if progress>=1.:
  finish();return
 var t:=smoothstep(0.,1.,progress)
 if clip.is_empty():
  # Roll onto the bunk about the hips, rather than about the ankles.
  var centre:=Vector3.UP*rig.get_bone_global_rest(motion._back.x).origin.y
  var pose:=start.interpolate_with(goal,t)
  pose.origin=(start*centre).lerp(goal*centre,t)-pose.basis*centre
  pose.origin.y+=.095*sin(t*PI)
  model.transform=pose
  _blend(first,1.)
  _blend(last,t)
  return
 # Turn towards the seat before lowering the hips. Keep the soles close
 # to the support as the seated clip pushes the shins forward.
 var phase:=progress if entering else 1.-progress
 var near_seat:=smoothstep(0.,.43,phase)
 var down:=smoothstep(.24,.72,phase)
 var standing:=start if entering else goal
 var seated:=goal if entering else start
 var pose:=standing.interpolate_with(seated,near_seat)
 var edge:=seated.origin+seated.basis.z.normalized()*.145
 pose.origin=standing.origin.lerp(edge,near_seat).lerp(seated.origin,down)
 pose.origin.y=lerpf(standing.origin.y,seated.origin.y,down)
 var frame:=progress
 if stepping:
  # Turn towards the open side while rising, clear the sill and step
  # down from the running board. The capsule already owns the safe exit.
  var out:=1.-phase
  var lift:=smoothstep(.08,.53,out)
  var drop:=smoothstep(.53,.96,out)
  var feet:=seated.origin.lerp(tread,lift).lerp(standing.origin,drop)
  feet.y=lerpf(seated.origin.y,tread.y,lift)+.11*sin(lift*PI)
  feet.y=lerpf(feet.y,standing.origin.y,drop)
  pose=seated.interpolate_with(standing,smoothstep(.02,.47,out))
  pose.origin=feet
  frame=lerpf(0.,.8,lift)+.2*drop
  if entering:frame=1.-frame
 model.transform=pose
 motion.player.seek(motion.player.current_animation_length*frame,true)
 motion.apply_pose(0.)
 if stepping:
  var gait:=sin(PI*smoothstep(.44,.98,1.-phase))
  for i in 2:
   var leg:Vector3i=motion._legs[i]
   var ankle:=rig.get_bone_global_pose(leg.z)
   var direction:=1. if i==0 else -1.
   var goal_foot:=ankle.origin+Vector3(0.,.047,direction*.117)*gait
   motion._runner.reach(leg.x,leg.y,leg.z,rig.to_global(goal_foot),rig.global_basis*Vector3(0,0,1))
   rig.set_bone_pose_rotation(leg.z,(rig.get_bone_global_pose(leg.y).basis.inverse()*ankle.basis).get_rotation_quaternion())
 _blend(first,1.-smoothstep(0.,.26,progress))
 _blend(last,smoothstep(.78,1.,progress))
