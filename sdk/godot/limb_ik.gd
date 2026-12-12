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
