# SPDX-License-Identifier: GPL-3.0-or-later
extends Skeleton3D
## The SDK humanoid hierarchy, in metres, facing +Z. Limb +Y runs along
## the bone so the shared retargeter can solve the short arm chains.
func bone(label:String,parent:int,origin:Vector3,axis:=Vector3.UP)->int:
 var id:=add_bone(label)
 var rest:=Transform3D(Basis(Quaternion(Vector3.UP,axis.normalized())),origin)
 if parent>=0:
  set_bone_parent(id,parent)
  rest=get_bone_global_rest(parent).affine_inverse()*rest
 set_bone_rest(id,rest)
 return id

func _init()->void:
 var root:=bone("root",-1,Vector3.ZERO)
 var hips:=bone("pelvis",root,Vector3(0,.385,0))
 var back:=bone("spine",hips,Vector3(0,.445,0))
 var chest:=bone("chest",back,Vector3(0,.524,0))
 var neck:=bone("neck",chest,Vector3(0,.618,0))
 bone("head",neck,Vector3(0,.691,0))
 for s in [-1.,1.]:
  var side:=".L" if s>0. else ".R"
  var clav:=bone("clavicle"+side,chest,Vector3(s*.025,.605,0),Vector3(s,-.05,0))
  var arm:=bone("upper_arm"+side,clav,Vector3(.116*s,.592,0),Vector3(.036*s,-.107,0))
  var elbow:=bone("forearm"+side,arm,Vector3(.152*s,.485,0),Vector3(.041*s,-.107,.009))
  bone("hand"+side,elbow,Vector3(.193*s,.378,.009),Vector3(s*.27,-1.,.06))
  var leg:=bone("thigh"+side,hips,Vector3(.061*s,.39,0),Vector3(.04*s,-1.,.06))
  var shin:=bone("shin"+side,leg,Vector3(.068*s,.224,.01),Vector3(.07*s,-1.,-.1))
  var foot:=bone("foot"+side,shin,Vector3(.079*s,.062,-.005),Vector3(0,-.04,.08))
  bone("toes"+side,foot,Vector3(.079*s,.023,.071),Vector3.BACK)
 reset_bone_poses()
