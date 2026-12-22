# SPDX-License-Identifier: GPL-3.0-or-later
extends RefCounted
## Analytic two-link IK in skeleton coordinates. No bone translations or scaling.
var rig:Skeleton3D
var bones:Dictionary

func bind(skeleton:Skeleton3D) -> void:
 rig=skeleton;bones.clear()
 for i in rig.get_bone_count():bones[String(rig.get_bone_name(i))]=i

func point(bone:int) -> Vector3:return rig.get_bone_global_pose(bone).origin

func aim(bone:int,child:int,target:Vector3) -> void:
 var pose:=rig.get_bone_global_pose(bone)
 var current:=(point(child)-pose.origin).normalized()
 var next:=(target-pose.origin).normalized()
 if current.is_zero_approx() or next.is_zero_approx():return
 var parent:=rig.get_bone_global_pose(rig.get_bone_parent(bone)).basis.get_rotation_quaternion()
 var turn:=Quaternion(current,next)*pose.basis.get_rotation_quaternion()
 rig.set_bone_pose_rotation(bone,(parent.inverse()*turn).normalized())

func reach(a:int,b:int,c:int,world:Vector3,pole_world:Vector3) -> void:
 var origin:=point(a)
 var towards:=rig.to_local(world)-origin
 var axis:=towards.normalized()
 if axis.is_zero_approx():return
 var upper:=point(a).distance_to(point(b));var lower:=point(b).distance_to(point(c))
 var span:=clampf(towards.length(),absf(upper-lower)+0.0001,upper+lower-0.0001)
 var along:=(upper*upper-lower*lower+span*span)/(2.0*span)
 var bend:=(rig.global_basis.inverse()*pole_world).slide(axis).normalized()
 if bend.is_zero_approx():
  bend=axis.cross(Vector3.UP if absf(axis.y)<.9 else Vector3.RIGHT).normalized()
 aim(a,b,origin+axis*along+bend*sqrt(maxf(0,upper*upper-along*along)))
 aim(b,c,origin+axis*span)

func close_fingers(side:String,base_angle:=.52,curl:=.92) -> void:
 var sign_side:=1.0 if side=="L" else -1.0
 for finger in ["index","middle","ring","pinky"]:
  for j in range(1,4):
   var id:int=bones.get("%s.%02d.%s"%[finger,j,side],-1)
   if id<0:continue
   var rest:=rig.get_bone_rest(id).basis.get_rotation_quaternion()
   rig.set_bone_pose_rotation(id,rest*Quaternion(Vector3.BACK,sign_side*(base_angle if j==1 else curl)))

## Shoulder girdle in chest-rest coordinates. On this rig the scapula and
## clavicle share a pivot. A swing of the clavicle moves both the socket and
## its sibling cap. Preserve upper-arm orientation until the actual IK pass.
func guide_shoulder(side:String,goal:Variant=null) -> void:
 var clav:int=bones.get("clavicle."+side,-1)
 var arm:int=bones.get("upper_arm."+side,-1)
 if clav<0 or arm<0 or rig.get_bone_parent(arm)!=clav:return
 var chest:=rig.get_bone_parent(clav)
 if chest<0:return
 var frame:=rig.get_bone_global_rest(chest).basis.get_rotation_quaternion()
 var base:=rig.get_bone_rest(clav).basis.get_rotation_quaternion()
 var original:=rig.get_bone_pose_rotation(clav)
 var total:=original*rig.get_bone_pose_rotation(arm)
 var direction:=frame*total*Vector3.UP
 if goal is Vector3:
  # Refer to the unloaded socket so a stationary target cannot slowly pull
  # the shoulder farther forward when the hand is solved repeatedly.
  var local:=rig.get_bone_global_pose(chest).affine_inverse()*rig.to_local(goal)
  var socket:=rig.get_bone_rest(clav).origin+base*rig.get_bone_rest(arm).origin
  direction=frame*(local-socket).normalized()
  if direction.is_zero_approx():return
 var sign_side:=1.0 if side=="L" else -1.0
 var raise:=smoothstep(-.85,.91,direction.y)
 var forward:=smoothstep(.08,.98,direction.z)
 var back:=smoothstep(.18,.85,-direction.z)
 var influence:=smoothstep(-.92,-.25,direction.y)
 influence=maxf(influence,maxf(forward,back))
 if goal is Vector3:influence=1.0
 else:influence*=.78
 if influence<.0001:return
 # High lateral reaches roll the scapula upward. Forward reaches slide
 # around the chest with less elevation. No translated or scaled bones.
 var lift:=.56*raise*(1.0-.46*forward)
 var roll:=Quaternion(Vector3.BACK,sign_side*lift)
 var glide:=Quaternion(Vector3.UP,sign_side*(.065*back-.175*forward))
 var desired:Quaternion=frame.inverse()*glide*roll*frame*base
 var next:=original.slerp(desired.normalized(),influence).normalized()
 rig.set_bone_pose_rotation(clav,next)
 rig.set_bone_pose_rotation(arm,(next.inverse()*total).normalized())

func shoulder_cap(side:String) -> void:
 var helper:int=bones.get("shoulder_blend."+side,-1)
 if helper<0:return
 var arm:int=bones["upper_arm."+side]
 var delta:=rig.get_bone_rest(arm).basis.get_rotation_quaternion().inverse()*rig.get_bone_pose_rotation(arm)
 var rest:=rig.get_bone_rest(helper).basis.get_rotation_quaternion()
 rig.set_bone_pose_rotation(helper,(rest*Quaternion.IDENTITY.slerp(delta,.5)).normalized())

## Shift the socket before solving the elbow so the wrist still hits its
## target. Blend all three rotations over the same contact interval.
func reach_arm(side:String,goal:Vector3,pole:Vector3,weight:=1.0) -> void:
 if weight<=0:return
 var upper:int=bones["upper_arm."+side]
 var lower:int=bones["forearm."+side]
 var clav:int=rig.get_bone_parent(upper)
 var start:=rig.get_bone_pose_rotation(clav)
 var upper_pose:=rig.get_bone_pose_rotation(upper)
 var lower_pose:=rig.get_bone_pose_rotation(lower)
 guide_shoulder(side,goal)
 reach(upper,lower,bones["hand."+side],goal,pole)
 if weight<1:
  rig.set_bone_pose_rotation(clav,start.slerp(rig.get_bone_pose_rotation(clav),weight))
  rig.set_bone_pose_rotation(upper,upper_pose.slerp(rig.get_bone_pose_rotation(upper),weight))
  rig.set_bone_pose_rotation(lower,lower_pose.slerp(rig.get_bone_pose_rotation(lower),weight))
 shoulder_cap(side)
