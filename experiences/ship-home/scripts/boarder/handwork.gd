# SPDX-License-Identifier: GPL-3.0-or-later
extends "../riders/guest.gd"
## The platform guest, now working at a fixed desk. Keep the seated SDK pose,
## clothes, face and original parcel. Only the hands need a new task.
const REST := Vector3(.151, .64, .234)
const RIGHT_PALM := Vector3(-PALM.x, PALM.y, PALM.z)
var grip := Vector3(-.145, .65, .21) # metres from the deck, in the chair frame
var salute := .0
var sweep := .0


func settle() -> void:
	# A freestanding stool exposes the back of the garden smock. Fold the
	# rear hem onto the cushion, with slack at the waist and sides.
	if citizen.look.coat != "garden":
		return
	const TUCK := [
		Vector2(.0, .017), Vector2(.006, .023), Vector2(.026, .037),
		Vector2(.063, .057), Vector2(.104, .083), Vector2(.143, .11)
	]
	for i in TUCK.size():
		var joint := Anatomy.CLOTH + 2 * i + 1
		var shift: Vector2 = TUCK[i]
		var bind := rig.get_bone_rest(joint).origin
		rig.set_bone_pose_position(joint, bind + Vector3(.0, shift.x, shift.y))


func _carry(_lift: float, _pitch: float, _turn: float, _rock: float) -> void:
	# The tool drives the right palm. Solve the changing reach entirely
	# in the original rig's bind space, even on a moving ship.
	var turn := Quaternion(U, .12) * Quaternion(Vector3.RIGHT, -1.44)
	_pose(13, _to_rig * (grip - position) - turn * RIGHT_PALM, turn)
	turn = Quaternion(U, -.12) * Quaternion(Vector3.RIGHT, -1.44)
	var at := REST
	if salute > .0:
		var raised := Quaternion(FORWARD, -.12 - .27 * sweep) * Quaternion(U, -PI * .5) * Quaternion(FORWARD, PI)
		turn = turn.slerp(raised, salute)
		at = at.lerp(Vector3(.238 + .014 * sweep, .817, .188), salute)
		at += Vector3(.035, .026, -.018) * sin(PI * salute)
	_pose(10, _to_rig * (at - position) - turn * PALM, turn)
