# SPDX-License-Identifier: GPL-3.0-or-later
extends RefCounted
## Rest on the actual mattress with one arm folded over the waist. Work on
## rotations in the pilot's existing humanoid rig. The body and the camera
## still belong to Walker's regular sit/stand transition.
var _skeleton := 0
var _spine := -1
var _base := Quaternion.IDENTITY
var _elapsed := 0.
var _face := false


func arrange(model: Node3D, pose) -> void:
	var rig: Skeleton3D = pose.rig
	var b: Dictionary = pose.bones
	for key in ["spine","head","pelvis","hand.R","hand.L","middle.01.R","middle.01.L","toes.R","toes.L"]:
		if not b.has(key): return
	_skeleton = rig.get_instance_id()
	_spine = b.spine
	_elapsed = 0.
	_face = false
	var unit := model.global_basis.orthonormalized()
	var axis := unit.y
	var up := unit.z
	var hip := rig.to_global(pose.point(b.pelvis))
	var neck := rig.to_global(pose.point(b.head))
	# The pillow sits higher than the quilt. Raise the shoulders without
	# lifting the pelvis, then let the head turn slightly toward the room.
	pose.aim(_spine,b.head,rig.to_local(neck+up*.127))
	_base = rig.get_bone_pose_rotation(_spine)
	var head: int = b.head
	rig.set_bone_pose_rotation(head,rig.get_bone_pose_rotation(head)*Quaternion(Vector3.UP,.165))
	for side: String in ["L","R"]:
		var key := "."+side
		var hand: int = b["hand"+key]
		var near := (rig.to_global(pose.point(hand))-hip).dot(unit.x)>0.
		var out := unit.x if near else -unit.x
		var wrist := hip+out*.067+axis*.054+up*.145 if near else hip+out*.224-axis*.07-up*.021
		var finger := -out+axis*.27-up*.11 if near else out*.19-axis-up*.12
		pose.reach_arm(side,wrist,out*.9-axis*.25-up*.65)
		pose.aim(hand,b["middle.01"+key],pose.point(hand)+rig.global_basis.inverse()*finger)
		pose.close_fingers(side,.11,.19)
		var foot: int = b["foot"+key]
		var ankle := rig.to_global(pose.point(foot))
		var goal := ankle+out*(.043 if near else .017)+axis*(.024 if near else .007)-up*.018
		pose.reach(b["thigh"+key],b["shin"+key],foot,goal,up+out*.26)
		pose.aim(foot,b["toes"+key],rig.to_local(goal+(up*.75+out*.42-axis*.48)*.1))


func step(rig: Skeleton3D, model: Node3D, dt: float) -> void:
	if not is_instance_valid(rig) or rig.get_instance_id()!=_skeleton: return
	var prior := _elapsed
	_elapsed = fmod(_elapsed+dt,8.)
	if prior==0. or prior>_elapsed:
		if model.has_method("react_expression"):
			_face = model.react_expression("content",1.,8.,.36)
	var breath := sin(TAU*_elapsed/4.)
	rig.set_bone_pose_rotation(_spine,_base*Quaternion(Vector3.RIGHT,.012*breath))


func finish(model: Node3D) -> void:
	_skeleton = 0
	if _face and is_instance_valid(model) and model.has_method("react_expression"):
		# A reaction fades back to the pilot's own expression.
		model.react_expression("neutral",1.,.04,.16)
	_face = false
