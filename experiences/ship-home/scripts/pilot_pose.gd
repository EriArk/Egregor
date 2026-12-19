# SPDX-License-Identifier: GPL-3.0-or-later
extends "res://addons/avatar/limb_ik.gd"

func grip(side:String,sign_side:float,handle:Marker3D,contact:=1.) -> void:
 var palm:=handle.global_position
 # Reach up from the lap and wrap the fingers only near the handle.
 var t:=smoothstep(0.,1.,contact)
 palm+=Vector3(-sign_side*.06,-.125,.15)*(1.-t)+Vector3.UP*.046*sin(t*PI)
 # The throttle is a horizontal paddle, the flight stick a vertical post.
 # Align palm direction and the knuckle line independently in handle space.
 var stick:=sign_side>0.
 var forward:=handle.global_basis*(Vector3(-.13,.02,-1.) if stick else Vector3(.07,-.13,-1.)).normalized()
 var hand:int=bones["hand."+side];var middle:int=bones["middle.01."+side]
 var length:=rig.to_global(point(hand)).distance_to(rig.to_global(point(middle)))
 var wrist:=palm-forward*length*0.76
 reach_arm(side,wrist,Vector3(sign_side,-1,0.9))
 aim(hand,middle,point(hand)+rig.global_basis.inverse()*forward)
 if bones.has("index.01."+side) and bones.has("pinky.01."+side):
  var across:Vector3=point(bones["index.01."+side])-point(bones["pinky.01."+side])
  var axis:Vector3=(point(middle)-point(hand)).normalized()
  var row:Vector3=handle.global_basis*(Vector3(0,1.,-.12) if stick else Vector3.RIGHT)
  var desired:Vector3=rig.global_basis.inverse()*row
  var angle:=across.slide(axis).normalized().signed_angle_to(desired.slide(axis).normalized(),axis)
  var parent:=rig.get_bone_global_pose(rig.get_bone_parent(hand)).basis.get_rotation_quaternion()
  var turn:=Quaternion(axis,angle)*rig.get_bone_global_pose(hand).basis.get_rotation_quaternion()
  rig.set_bone_pose_rotation(hand,(parent.inverse()*turn).normalized())
 var curl:=smoothstep(.62,1.,contact)
 close_fingers(side,.53*curl,.84*curl)

func apply(helm:ShipInterior,contact:=1.) -> void:
 rig.reset_bone_poses()
 var spine:int=bones["spine"]
 rig.set_bone_pose_rotation(spine,rig.get_bone_rest(spine).basis.get_rotation_quaternion()*Quaternion(Vector3.RIGHT,0.11))
 for side in ["L","R"]:
  var s:float=-1 if side=="L" else 1
  var ankle:=helm.helm_root.to_global(Vector3(s*0.13,0.248,0.017))
  reach(bones["thigh."+side],bones["shin."+side],bones["foot."+side],ankle,Vector3(s*0.12,0,-1))
  var foot:int=bones["foot."+side];var toes:int=bones["toes."+side]
  aim(foot,toes,rig.to_local(ankle+Vector3(0,-0.040,-0.080)))
  grip(side,s,helm.left_grip if s<0 else helm.right_grip,contact)
