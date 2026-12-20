# SPDX-License-Identifier: GPL-3.0-or-later
extends RefCounted
## Bind pose in a 1 m authoring frame. The caller sets the Bazaar scale.
## +Z faces the player. Labels are shared with the seat and carry attachments.
const JOINTS := [
 ["Hips", -1, 0,335,0], ["Spine",0, 0,409,0], ["Chest",1, 0,520,-1],
 ["Head",2, 0,633,-2],
 ["Thigh.L",0, 61,322,0], ["Shin.L",4, 71,195,6], ["Foot.L",5, 74,68,-5],
 ["Thigh.R",0, -61,322,0], ["Shin.R",7, -71,195,6], ["Foot.R",8, -74,68,-5],
 ["Arm.L",2, 99,549,0], ["Elbow.L",10, 150,441,3], ["Wrist.L",11, 167,337,35],
 ["Arm.R",2, -99,549,0], ["Elbow.R",13, -150,441,3], ["Wrist.R",14, -167,337,35],
 ["Tail.L",0, 83,389,-94], ["Tail.R",0, -83,389,-94],
 ["ClothFront0",0,0,398,0],["ClothBack0",0,0,398,0],
 ["ClothFront1",0,0,357,0],["ClothBack1",0,0,357,0],
 ["ClothFront2",0,0,301,0],["ClothBack2",0,0,301,0],
 ["ClothFront3",0,0,255,0],["ClothBack3",0,0,255,0],
 ["ClothFront4",0,0,200,0],["ClothBack4",0,0,200,0],
 ["ClothFront5",0,0,155,0],["ClothBack5",0,0,155,0],
]
const CLOTH:=18

static func rest(i:int) -> Vector3:
 if i<0:return Vector3.ZERO
 var j:Array=JOINTS[i]
 return Vector3(j[2],j[3],j[4])*.001

static func create() -> Skeleton3D:
 var rig:=Skeleton3D.new()
 rig.name="Skeleton3D"
 for i in JOINTS.size():
  var j:Array=JOINTS[i]
  rig.add_bone(j[0])
  rig.set_bone_parent(i,j[1])
  rig.set_bone_rest(i,Transform3D(Basis.IDENTITY,rest(i)-rest(j[1])))
 rig.reset_bone_poses()
 return rig
