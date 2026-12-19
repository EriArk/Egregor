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
 close_fingers(side,.28*curl,.40*curl)
 if curl>0.:grasp(side,stick,handle,curl)

# Set the joint directions in the moving handle's own frame. Retain bone
# lengths, and ease from the open hand as it reaches the controls.
func grasp(side:String,stick:bool,handle:Marker3D,curl:float)->void:
 # Work relative to the centre of the handle, independent of the palm offset.
 var lever:Node3D=handle.get_parent()
 var center:=ShipInterior.POST_CENTER if stick else ShipInterior.BAR_CENTER
 var to_rig:=rig.global_transform.affine_inverse()*lever.global_transform.translated_local(center)
 var from_rig:=to_rig.affine_inverse()
 for name in ["index","middle","ring","pinky","thumb"]:
  var first:int=bones.get(name+".01."+side,-1)
  var mid:int=bones.get(name+".02."+side,-1)
  var last:int=bones.get(name+".03."+side,-1)
  if mini(first,mini(mid,last))<0:continue
  var knuckle:Vector3=from_rig*point(first)
  var bend:Vector3
  var tip:Vector3
  if name=="thumb":
   bend=Vector3(.017,.040,.035) if stick else Vector3(.039,.010,.035)
   tip=Vector3(-.008,.052,.025) if stick else Vector3(.043,-.014,.036)
  elif stick:
   bend=Vector3(.006,knuckle.y,-.045-knuckle.y*.12)
   tip=Vector3(-.023,knuckle.y,-.038-knuckle.y*.12)
  else:
   bend=Vector3(knuckle.x,.004,-.046)
   tip=Vector3(knuckle.x,-.023,-.044)
  bend_joint(first,mid,to_rig*bend,curl)
  bend_joint(mid,last,to_rig*tip,curl)

func bend_joint(joint:int,child:int,goal:Vector3,amount:float)->void:
 var rest:=rig.get_bone_pose_rotation(joint)
 aim(joint,child,goal)
 if amount<1.:rig.set_bone_pose_rotation(joint,rest.slerp(rig.get_bone_pose_rotation(joint),amount))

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

# Seated reactions are temporary. The presenter's resting expression is
# still owned by the character, even when the pilot stands up mid-turn.
var glance_time:=0.
var blink_after:=2.45
var mood:=""
var cooldown:=0.

func release_gaze(avatar)->void:
 if is_instance_valid(avatar) and avatar.has_method("set_attention"):avatar.set_attention(Vector2.ZERO)
 glance_time=0.;blink_after=2.45;mood="";cooldown=0.

func watch(avatar,axes:Vector2,power:float,boosted:bool,danger:bool,dt:float)->void:
 if not is_instance_valid(avatar) or not avatar.has_method("react_expression"):return
 glance_time=fmod(glance_time+dt,9.4)
 cooldown=maxf(cooldown-dt,0.)
 blink_after-=dt
 var turn:=axes.length()
 var check_panel:float=(1.-smoothstep(.35,1.,absf(glance_time-.92)))*(1.-smoothstep(.08,.5,turn))
 var focus:=Vector2(-.9*axes.x+.51*check_panel,-.48*axes.y-.71*check_panel+.08)
 avatar.set_attention(focus)
 if blink_after<=0:
  avatar.blink();blink_after=3.6+.78*sin(glance_time)
 var next:="curious"
 if danger:next="worried"
 elif turn>(.38 if mood=="focused" else .56):next="focused"
 elif boosted:next="delighted"
 elif power>(.66 if mood=="proud" else .84):next="proud"
 if next!=mood and (cooldown<=0. or danger):
  mood=next;cooldown=.61
  avatar.react_expression(next,.72 if next=="curious" else .97,1.85 if next=="curious" else 2.65,.21)
