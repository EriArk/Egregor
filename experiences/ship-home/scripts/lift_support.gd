# SPDX-License-Identifier: GPL-3.0-or-later
extends RefCounted
## Choose one reachable support before moving. Keep that palm on the same
## piece of brass until the car brakes, even during a reversal.
var side:=""
var point:=Vector3.ZERO
var wrist:=Vector3.ZERO
var pole:=Vector3.ZERO

func choose(pose,body:Node3D,feet:Vector3,gate)->void:
 side=""
 var rig:Skeleton3D=pose.rig
 var forward:=body.global_basis.z.slide(Vector3.UP).normalized()
 var anchors:Array[Vector3]=[]
 if gate.outer:
  for sign_side in [-1,1]:
   for z in [-.15,0.,.15]:anchors.append(Vector3(sign_side*.56,.78,z))
 else:
  for half in [-1,1]:
   for i in 15:
    var angle:=lerpf(-1.43,1.43,(i+1)/16.)
    anchors.append(Vector3(sin(angle),0,half*cos(angle))*(gate.radius-.105)+Vector3.UP*.78)
 var best:=INF
 for hand in ["L","R"]:
  var positions:Array[Vector3]=[]
  for key in ["upper_arm.","forearm.","hand.","middle.01."]:
   var bone:int=pose.bones.get(key+hand,-1)
   if bone<0:break
   positions.append(rig.to_global(pose.point(bone))-body.global_position)
  if positions.size()<4:continue
  var shoulder:=feet+positions[0]
  var reach:=positions[0].distance_to(positions[1])+positions[1].distance_to(positions[2])
  var palm:=positions[2].distance_to(positions[3])*.72
  var lateral:=positions[0].slide(Vector3.UP).slide(forward).normalized()
  for anchor in anchors:
   var offset:=anchor-shoulder
   if offset.dot(lateral)<.043 or offset.dot(forward)<-.055:continue
   var normal:=Vector3(signf(anchor.x),0,0) if gate.outer else anchor.slide(Vector3.UP).normalized()
   var joint:=anchor-normal*palm+Vector3.UP*.021
   var distance:=joint.distance_to(shoulder)
   if distance>reach-.014:continue
   var score:=distance+absf(offset.dot(forward)-.12)*.48
   if score<best:
    side=hand;point=anchor;wrist=joint;best=score
    pole=lateral-forward+Vector3.DOWN*.38

func steady(pose,center:Vector3,contact:float)->void:
 if not side or contact<=0.:return
 pose.reach_arm(side,center+wrist,pole,contact)
 var rig:Skeleton3D=pose.rig
 var hand:int=pose.bones["hand."+side]
 var middle:int=pose.bones["middle.01."+side]
 var rest:=rig.get_bone_pose_rotation(hand)
 pose.aim(hand,middle,rig.to_local(center+point+Vector3.UP*.018))
 rig.set_bone_pose_rotation(hand,rest.slerp(rig.get_bone_pose_rotation(hand),contact))
 var curl:=smoothstep(.45,.98,contact)
 if curl>0.:pose.close_fingers(side,.4*curl,.69*curl)
