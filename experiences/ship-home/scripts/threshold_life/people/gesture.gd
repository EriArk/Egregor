# SPDX-License-Identifier: GPL-3.0-or-later
extends RefCounted
## One cue on a resident's manual animation clock. The point stays in the
## world even when Talk turns the actor after the cue was given.
const Hand = preload("gesture_hand.gd")
const IK = Hand.IK
var _ik: IK
var _hands: Dictionary[String,Hand] = {}
var _arm: Hand
var _want := Vector3.INF
var _palm := false
var _show := Vector3.INF
var _offering := false
var _left := 0.
var _lift := 0.
var glance := Vector2.ZERO


func _init(ik: IK) -> void:
	_ik = ik


func request(world: Vector3, offer: bool) -> void:
	_want = world
	_palm = offer
	_left = 2.12 if offer else 1.86


func clear() -> void:
	_want = Vector3.INF
	_show = Vector3.INF
	_left = 0.
	_lift = 0.
	_arm = null
	glance = Vector2.ZERO


func active() -> bool:
	return _want.is_finite()


func advance(dt: float, reduced: bool, listening: bool) -> void:
	if not active():
		return
	var at := _ik.rig.to_local(_want)
	# Ves already leads with his left hand in Crouch_Idle. Elsewhere
	# favour the free shoulder on the destination side. Keep a dead band
	# across the centre so a turn in place cannot alternate hands.
	var side := "L" if _palm or at.x >= 0. else "R"
	if _arm and not _palm and absf(at.x) < .06:
		side = _arm.side
	var change := _arm != null and (_arm.side != side or _offering != _palm)
	if change or _left <= 0.:
		_lift = move_toward(_lift,0.,dt / (.23 if change else .39))
		if _lift <= 0.:
			_arm = null
			glance = Vector2.ZERO
			if _left <= 0.:
				clear()
		return
	if not _arm:
		if not _hands.has(side):
			_hands[side] = Hand.new(_ik,side)
		_arm = _hands[side]
		_offering = _palm
		_show = _want
	elif _show != _want:
		_show = _show.lerp(_want,1.-exp(-dt*18.))
	_lift = move_toward(_lift,1.,dt / (.48 if reduced else .36))
	# The landmark may be named on the next speech page. A break
	# between syllables is not a reason to drop the cue.
	if not listening:
		_left = maxf(0.,_left-dt)


# Apply a small rotation in skeleton space above the pelvis. The donor
# retains both feet, the pelvis height and the crouching contact.
func _turn(bone: int, delta: Quaternion) -> void:
	var rig := _ik.rig
	var parent := rig.get_bone_global_pose(rig.get_bone_parent(bone)).basis.get_rotation_quaternion()
	var pose := rig.get_bone_pose_rotation(bone)
	rig.set_bone_pose_rotation(bone,(parent.inverse()*delta*parent*pose).normalized())


func apply(helping: bool, reduced: bool) -> void:
	if not _arm or _lift <= 0.:
		return
	var at := _ik.rig.to_local(_show)
	var heading := atan2(absf(at.x),at.z) * _arm.sign_x
	var weight := smoothstep(0.,1.,_lift)
	var turn := 0. if _offering else clampf(heading*.32,-.76,.76)
	var lean := .0
	if helping:
		lean = .16 if _offering else .07
	# Open the chest just ahead of the elbow. Leave the head pass to
	# Resident so the speaker keeps eye contact through the reply.
	var body := smoothstep(0.,.84,_lift)
	var rotation := Quaternion(Vector3.UP,turn*body) * Quaternion(Vector3.RIGHT,lean*body)
	_turn(_ik.bones.spine,Quaternion.IDENTITY.slerp(rotation,.39))
	_turn(_ik.bones.chest,Quaternion.IDENTITY.slerp(rotation,.61))
	_arm.indicate(at,_offering,turn*body,weight)
	glance = Vector2.ZERO
	if not reduced and not _offering:
		var ray := at - _ik.point(_ik.bones.head) - Vector3.UP*.083
		glance = Vector2(clampf(heading,-.19,.19),clampf(-ray.y/maxf(.1,ray.length()),-.06,.09))*body
