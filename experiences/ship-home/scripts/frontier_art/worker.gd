# SPDX-License-Identifier: GPL-3.0-or-later
extends "res://addons/avatar/chubriki/citizen.gd"
## The same SDK rig as the port. The berth's performer also loads ShipWalker
## and cabin finishes, which a remote field crew should not need to stream.
const HEIGHT := 1.2
const PALM := Vector3(.0, -.038, .008)
var _chest: Transform3D
var _local: Transform3D
var _arms: Array[int]

func outfit(id: String, role: String, colour: Color) -> void:
	build(id, "Casual_Female" if role == "attendant" else "Casual_Male", colour, HEIGHT, role, true)
	name = role.to_pascal_case()
	player.stop()
	player.active = false
	set_process(false)
	rig.reset_bone_poses()
	_arms = [rig.find_bone("Arm.R"), rig.find_bone("Arm.L")]

func look_at_work(t: float, tilt: float, yaw: float, lean: float) -> void:
	var beat := clock + t
	rig.set_bone_pose_rotation(1, Quaternion(Vector3.RIGHT, lean + .013 * sin(beat * 2.26)))
	rig.set_bone_pose_rotation(2, Quaternion(Vector3.UP, .025 * sin(beat * .94)))
	rig.set_bone_pose_rotation(3, Quaternion.from_euler(Vector3(
		tilt - lean + .026 * sin(beat * 1.62), yaw, .027 * cos(beat * 1.12))))
	head.emote(beat, 0., maxf(.43, look.joy) + .058 * sin(beat * 1.76))
	_chest = rig.get_bone_global_pose(rig.get_bone_parent(_arms[0]))
	_local = (transform * rig.transform).affine_inverse()

func hold_at(left: bool, contact: Vector3, pitch: float, twist := .0) -> void:
	# Aim the palm (not the wrist joint) at the grip. Keep the fingers pitched
	# relative to the desk as the elbow opens or the worker leans forward.
	var shoulder := _arms[int(left)]
	var hand := Quaternion.from_euler(Vector3(pitch, twist, .0))
	var goal := _local * contact - hand * PALM
	var reach := goal - _chest * rig.get_bone_rest(shoulder).origin
	var upper := rig.get_bone_rest(shoulder + 1).origin
	var lower := rig.get_bone_rest(shoulder + 2).origin
	var span := clampf(reach.length(), absf(upper.length() - lower.length()) + .001,
		upper.length() + lower.length() - .001)
	var direction := reach.normalized()
	var pole := Vector3(.45 if left else -.45, -1., -.21)
	var bend := acos(clampf((upper.length_squared() + span * span - lower.length_squared())
		/ (2. * span * upper.length()), -1., 1.))
	var elbow := direction.rotated(direction.cross(pole).normalized(), bend)
	var arm := Quaternion(upper.normalized(), elbow)
	var forearm := Quaternion(lower.normalized(), (direction * span - elbow * upper.length()).normalized())
	rig.set_bone_pose_rotation(shoulder, _chest.basis.get_rotation_quaternion().inverse() * arm)
	rig.set_bone_pose_rotation(shoulder + 1, arm.inverse() * forearm)
	rig.set_bone_pose_rotation(shoulder + 2, forearm.inverse() * hand)
