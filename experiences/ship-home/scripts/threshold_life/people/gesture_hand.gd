# SPDX-License-Identifier: GPL-3.0-or-later
extends "hand_fit.gd"
## A free hand uses the same shoulder, forearm twist and wrist stops as the
## working hand. Aim along the actual index finger, not the palm centre.
var _knuckle := Vector3.ZERO
var _pointer := Basis.IDENTITY


func _init(ik: IK, which: String) -> void:
	super(ik,which)
	if not ready:
		return
	_knuckle = _rig.get_bone_rest(_digits[0]).origin
	var finger := index_pad - _knuckle
	# Uncurl the first joint a little. Retain the two distal bends and
	# measure their pad again in the wrist frame used by the arm solver.
	var extend := Quaternion.IDENTITY.slerp(Quaternion(finger.normalized(),-_axes.z),.68)
	_bind[0] = (extend * _bind[0]).normalized()
	index_pad = _knuckle + extend * finger
	_pointer = Basis.looking_at(index_pad - _knuckle,_axes.y).transposed()


func _open_hand(weight: float) -> void:
	# A shallow cup, deepest at the little finger. Leave the thumb free
	# on the index side so the other person can take the offered palm.
	for i in _digits.size():
		var pose := _bind[i]
		if i < 12:
			var curl := .04 + .038 * floorf(float(i)/3.) + (.055 if i % 3 == 1 else 0.)
			pose = pose.slerp(_wrap[i],curl)
		var joint := _digits[i]
		_rig.set_bone_pose_rotation(joint,_rig.get_bone_pose_rotation(joint).slerp(pose,weight).normalized())
	var wrist_pose := _rig.get_bone_global_pose(wrist)
	_thumb(12,wrist_pose * (_axes.y*.052 - _axes.z*.038),.31,weight)


func indicate(at: Vector3, offer: bool, turn: float, weight: float) -> void:
	if not ready or weight <= .001:
		return
	var ray := at - _ik.point(shoulder)
	if ray.length_squared() < .0001:
		return
	var yaw := atan2(ray.x,ray.z)
	var slope := atan2(ray.y,Vector2(ray.x,ray.z).length())
	if offer:
		yaw = clampf(yaw,-.38,.38)
		slope = clampf(slope,-.43,-.12)
	else:
		# The tray can be behind the clerk. Keep the elbow outside the
		# ribs and let the wrist finish the turn after the chest opens.
		# Stay on the chosen side of the back seam even when the
		# shoulder itself swings past the point during the turn.
		if ray.z < 0. and yaw*sign_x < 0.:
			yaw += TAU*sign_x
		yaw = clampf(yaw-turn,-1.84,1.84) + turn
		slope = clampf(slope,-.74,.46)
	var axis := Basis.from_euler(Vector3(-slope,yaw,0.)).z
	var span := radius * (lerpf(.76,.95,weight) if offer else .965)
	var clav := _rig.get_bone_parent(shoulder)
	var before := _rig.get_bone_pose_rotation(clav)
	var arm := _rig.get_bone_pose_rotation(shoulder)
	_ik.guide_shoulder(side,_rig.to_global(_ik.point(shoulder) + axis * span))
	_blend(clav,before,weight)
	_blend(shoulder,arm,weight)
	var stop := _ik.point(shoulder) + axis * span
	if offer:
		var along := (axis + Vector3.UP*.23).normalized()
		var row := Vector3.UP.slide(along).normalized().rotated(along,-1.13*sign_x)
		_target = Basis.looking_at(along,row) * _axes.transposed()
		_pad = grip
	else:
		# Use the shoulder ray for a very close interlocutor. At a real
		# landmark refine the ray from the first joint of the index.
		var line := axis
		for i in 2:
			var row := Vector3.UP.slide(line).normalized().rotated(line,.87*sign_x)
			_target = Basis.looking_at(line,row) * _pointer
			var aim := at - stop - _target * _knuckle
			if aim.dot(axis) > .08 and absf(aim.normalized().y) < .94:
				line = aim.normalized()
		_pad = index_pad
	_delta = _target * _pad
	_solve(stop + _delta,weight)
	if offer:
		_open_hand(weight)
	else:
		_curl(weight,true)
		_thumb(12,palm() + _target * (_axes.y*.005 + _axes.z*.018),.51,weight)
