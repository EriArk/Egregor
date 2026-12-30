# SPDX-License-Identifier: GPL-3.0-or-later
extends RefCounted
## Brief upper-body layer on the field passenger's own Idle. All targets are
## local to the stand, so the same reach works at the pier and inland.
const Citizen := preload("res://addons/avatar/chubriki/citizen.gd")
const Serving := preload("../cookware/serving.gd")
const END := 3.48
const U := Vector3.UP
const F := Vector3.BACK # SDK forward
# Open-hand support measured on hands_none, as in firstshift/performance.
const PAD := Vector3(-.0175615, -.0622417, -.012532)
var _actor: Node3D
var _id: String
var _seat: int
var _rig: Skeleton3D
var _player: AnimationPlayer
var _hands: MeshInstance3D
var _original: Mesh
var _mode := AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_IDLE
var _frame: Transform3D
var _inverse: Transform3D
var _yaw: float
var _forward: Vector3
var _across: Vector3
var _left: Quaternion
var _right: Quaternion
var _dish: Serving
var _bowl: bool
var _look: float


func bind(actor: Node3D, id: String, seat: int) -> bool:
	var person := actor.get_node_or_null("Chubrik") as Citizen
	if not person or person.look.get("id") != id or not is_instance_valid(person.rig) or not is_instance_valid(person.player):
		return false
	_actor = actor
	_id = id
	_seat = seat
	_rig = person.rig
	_player = person.player
	_hands = _rig.get_node_or_null("hands_" + person.hold) as MeshInstance3D
	_frame = person.transform * _rig.transform
	return _rig.find_bone("Wrist.L") == 12 and _rig.find_bone("Wrist.R") == 15 and present(actor)


func present(actor: Node) -> bool:
	return is_instance_valid(_actor) and actor == _actor and not actor.is_queued_for_deletion() \
			and actor.get_meta("traveller", "") == _id and (not _original or is_instance_valid(_dish)) \
			and is_instance_valid(_rig) and _rig.is_visible_in_tree() and _actor.is_ancestor_of(_rig) \
			and is_instance_valid(_hands) and _hands.mesh != null and _hands.is_visible_in_tree() \
			and is_instance_valid(_player) and _player.active and _player.current_animation == "Idle"


func start(dish: Serving, bowl: bool, guest: Vector3) -> void:
	_dish = dish
	_bowl = bowl
	_inverse = _frame.affine_inverse()
	_yaw = -.82 if _seat == 0 else .64
	var turn := Quaternion(U, _yaw)
	_forward = turn * F
	_across = (turn * Vector3.RIGHT) * (.073 if bowl else .087)
	_left = turn * _palm(1.)
	_right = turn * _palm(-1.)
	dish.rotation.y = _yaw
	_actor.add_child(dish)
	var toward := _actor.to_local(guest)
	_look = atan2(toward.x, toward.z)
	# The traveller's case is skinned into the glove. Swap only this instance.
	_original = _hands.mesh
	_hands.mesh = Citizen.GARMENTS.hands_none
	_mode = _player.callback_mode_process
	_player.callback_mode_process = AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_MANUAL


func finish() -> void:
	if not _original:
		return
	if is_instance_valid(_dish):
		_dish.hide()
		_dish.queue_free()
	if is_instance_valid(_hands):
		_hands.mesh = _original
	if is_instance_valid(_player):
		_player.callback_mode_process = _mode
		if _player.is_inside_tree() and is_instance_valid(_rig):
			_player.advance(0.)
	_original = null


func step(t: float, dt: float, reduced: bool) -> void:
	# Sample the unmodified animation first, including feet, hips and cloth.
	_player.advance(dt)
	if t <= 0. or t >= END:
		return
	var turn := smoothstep(0., .46, t) * (1. - smoothstep(2.98, END, t))
	var take := smoothstep(.13, .58, t) * (1. - smoothstep(2.94, 3.39, t))
	var lift := smoothstep(.65, 1.20, t) * (1. - smoothstep(2.38, 2.93, t))
	var study := smoothstep(.19, .67, t) * (1. - smoothstep(1.12, 1.59, t))
	var nod := sin(PI * smoothstep(1.55, 2.08, t)) if _seat == 0 else 0.
	var answer := sin(PI * smoothstep(1.24, 2.24, t)) if _seat == 1 else 0.
	var gain := .35 if reduced else 1.
	# Turn out of the equipment footprint before taking the load. Both
	# stands keep their authored yaw and both pairs of boots remain planted.
	var gaze := lerpf(clampf(_look, _yaw - .39, _yaw + .39), _yaw, study)
	var lean := .043 + gain * (.049 * study + .045 * nod)
	_upper(1, Vector3(lean, _yaw * .48, 0.), turn)
	_upper(2, Vector3(.6 * lean, _yaw, 0.), turn)
	_upper(3, Vector3(-.11 + .40 * study + .22 * nod * gain, gaze, -.09 * answer * gain), turn)
	if take > 0.:
		var rise := (.056 if _seat == 0 else .076) * lift + .024 * answer * gain
		_carry(.552 + rise - (.026 if _bowl else 0.), .305 - .017 * lift, take)
	_dish.reveal(smoothstep(.58, .73, t) * (1. - smoothstep(2.74, 2.94, t)))


func _upper(bone: int, angles: Vector3, weight: float) -> void:
	var parent := _rig.get_bone_global_pose(_rig.get_bone_parent(bone))
	var goal := parent.basis.get_rotation_quaternion().inverse() * Quaternion.from_euler(angles)
	_blend(bone, goal, weight)


func _blend(bone: int, goal: Quaternion, weight: float) -> void:
	_rig.set_bone_pose_rotation(bone, _rig.get_bone_pose_rotation(bone).slerp(goal, weight))


static func _palm(side: float) -> Quaternion:
	# Turn the pad upward, with the fingertips angled in under the foot.
	var normal := Vector3(-side, -.16, -.23).normalized()
	var across := normal.cross(Vector3.DOWN).normalized()
	var flat := Basis(across, normal, across.cross(normal)).transposed()
	return Quaternion(U, -.24 * side) * flat.get_rotation_quaternion()


func _carry(height: float, depth: float, weight: float) -> void:
	var chest := _rig.get_bone_global_pose(2)
	var centre := _frame * chest.origin + _forward * depth
	centre.y = height
	var a := _inverse * (centre + _across) - _left * PAD
	var b := _inverse * (centre - _across) - _right * Vector3(-PAD.x, PAD.y, PAD.z)
	# Like riders/guest, draw the rigid dish back by the larger reach deficit.
	# The SDK scales X and Z together, independently of the standing height.
	var back := _forward * maxf(_excess(10, a), _excess(13, b))
	_dish.position = centre - _frame.basis * back
	_arm(10, a - back, _left, weight)
	_arm(13, b - back, _right, weight)


func _excess(arm: int, target: Vector3) -> float:
	var reach := _rig.get_bone_rest(arm + 1).origin.length() + _rig.get_bone_rest(arm + 2).origin.length() - .003
	var delta := target - _rig.get_bone_global_pose(arm).origin
	var room := sqrt(maxf(0., reach * reach - delta.slide(_forward).length_squared()))
	return maxf(0., delta.dot(_forward) - room)


func _arm(arm: int, wrist: Vector3, hand: Quaternion, weight: float) -> void:
	var chest := _rig.get_bone_global_pose(2)
	var delta := wrist - chest * _rig.get_bone_rest(arm).origin
	var axis := delta.normalized()
	var upper := _rig.get_bone_rest(arm + 1).origin
	var lower := _rig.get_bone_rest(arm + 2).origin
	var span := clampf(delta.length(), .02, upper.length() + lower.length() - .001)
	var along := (upper.length_squared() - lower.length_squared() + span * span) / (2. * span)
	var pole := chest.basis * Vector3(.72 if arm == 10 else -.72, -1., -.21)
	var elbow := axis * along + pole.slide(axis).normalized() * sqrt(maxf(0., upper.length_squared() - along * along))
	var up := Quaternion(upper.normalized(), elbow.normalized())
	var down := Quaternion(lower.normalized(), (axis * span - elbow).normalized())
	_blend(arm, chest.basis.get_rotation_quaternion().inverse() * up, weight)
	_blend(arm + 1, up.inverse() * down, weight)
	_blend(arm + 2, down.inverse() * hand, weight)
