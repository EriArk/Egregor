# SPDX-License-Identifier: GPL-3.0-or-later
extends "../riders/guest.gd"
## The same passenger at work. Targets are in standing actor metres.
## The pilot and deck can be thousands of metres from the global origin.
const RIGHT_PALM := Vector3(-PALM.x, PALM.y, PALM.z)
const FIST := Quaternion(Vector3.RIGHT, -1.44)
const REACH := Quaternion(Vector3.UP, -.18) * FIST
const OPEN := Quaternion(Vector3.UP, -PI * .5) * Quaternion(Vector3.BACK, PI)
var _span := .0


func prepare() -> void:
	# The stock idle is only used during dress. The rig and parcel are
	# posed by the quay from here on, without advancing the platform tick.
	_span = rig.get_bone_rest(11).origin.length() + rig.get_bone_rest(12).origin.length() - .003


func balance(weight: float, crouch: float, lean: float, twist: float) -> void:
	rig.set_bone_pose_position(0, Anatomy.rest(0) + Vector3(weight, -crouch, .005))
	_ankle(4, 1.)
	_ankle(7, -1.)
	rig.set_bone_pose_rotation(1, Quaternion.from_euler(Vector3(lean * .54, twist * .41, weight * 2.3)))
	rig.set_bone_pose_rotation(2, Quaternion.from_euler(Vector3(lean * .46, twist * .59, -weight * 2.9)))


func _ankle(leg: int, side: float) -> void:
	# Small hip shift while bracing. Fold the knee forwards, preserving
	# the rest transforms of both boots, including their orientation.
	var start := rig.get_bone_global_pose(0) * rig.get_bone_rest(leg).origin
	var delta := Anatomy.rest(leg + 2) - start
	var distance := delta.length()
	var axis := delta / distance
	var thigh := rig.get_bone_rest(leg + 1).origin
	var shin := rig.get_bone_rest(leg + 2).origin
	var along := (thigh.length_squared() - shin.length_squared() + distance * distance) / (2. * distance)
	var pole := Vector3(side * .115, .0, 1.)
	var knee := axis * along + (pole - axis * pole.dot(axis)).normalized() * sqrt(maxf(.0, thigh.length_squared() - along * along))
	var upper := Quaternion(thigh.normalized(), knee.normalized())
	var lower := Quaternion(shin.normalized(), (delta - knee).normalized())
	rig.set_bone_pose_rotation(leg, upper)
	rig.set_bone_pose_rotation(leg + 1, upper.inverse() * lower)
	rig.set_bone_pose_rotation(leg + 2, lower.inverse())


func watch(clock: float, angles: Vector3, speech: float, smile: float) -> void:
	# Angles already include the trunk turn. Keep the traveller's own
	# blinking, facial silhouette and voice shapes from the SDK.
	var chest := rig.get_bone_global_pose(2).basis.get_rotation_quaternion()
	rig.set_bone_pose_rotation(3, chest.inverse() * Quaternion.from_euler(angles))
	citizen.head.emote(phase + clock, speech, smile)


func eyes() -> Vector3:
	var frame: Transform3D = citizen.transform * rig.transform * rig.get_bone_global_pose(3)
	return frame * (citizen.head.transform * Vector3(.0, -.011, .124))


func hold_staff(staff: MeshInstance3D, centre: Vector3, roll: float, swivel: float) -> void:
	# A fixed palm-to-grip frame, even as the short shaft swings.
	# Tip the staff back as the forearm rises. Keeping it vertical
	# through the high signal would bend the wrist by a right angle.
	var rake := -.47 * smoothstep(.575, .76, centre.y)
	var turn := Quaternion(FORWARD, roll) * Quaternion(U, swivel) * Quaternion(Vector3.RIGHT, rake)
	var point := _place(13, centre, turn * FIST, RIGHT_PALM)
	staff.transform = Transform3D(Basis(turn), point)


func guide(centre: Vector3, open: float, sweep: float) -> void:
	var palm := Quaternion(FORWARD, sweep) * REACH.slerp(OPEN, open)
	_place(10, centre, palm, PALM)


func _place(arm: int, centre: Vector3, turn: Quaternion, palm: Vector3) -> Vector3:
	# Narrow and broad builds share the gesture. The arm can stop a
	# little early, but the signal must never leave the hand.
	var shoulder := rig.get_bone_global_pose(arm).origin
	var request := _to_rig * centre - turn * palm
	var wrist := shoulder + (request - shoulder).limit_length(_span)
	_pose(arm, wrist, turn)
	return (citizen.transform * rig.transform) * (wrist + turn * palm)
