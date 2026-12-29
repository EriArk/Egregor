# SPDX-License-Identifier: GPL-3.0-or-later
extends RefCounted
## Last upper-body pass, after SDK movement and footing. The SDK owns the
## skeleton, its bind pose, bone lengths, clothing and the next motion sample.
const Behavior = preload("res://addons/avatar/avatar_behavior.gd")
const SIDES := ["R", "L"]
var _rig: Skeleton3D
var _ik: Behavior
var _joints: Array[int] = []
var _source: Array[Quaternion] = []
var _result: Array[Quaternion] = []
var _applied := false
var _palm: Dictionary = {}
var _axes: Dictionary = {}
var _span: Dictionary = {}


func _attach(skeleton: Skeleton3D, behavior: Behavior) -> bool:
	if not is_instance_valid(skeleton) or not is_instance_valid(behavior) or behavior.rig != skeleton:
		return false
	var names := ["pelvis", "chest", "neck", "head"]
	for side: String in SIDES:
		for bone: String in ["clavicle", "upper_arm", "forearm", "hand", "index.01", "middle.01", "pinky.01"]:
			names.append(bone + "." + side)
	for key: String in names:
		if behavior.bones.get(key, -1) < 0 or skeleton.find_bone(key) != behavior.bones[key]:
			return false
	for side: String in SIDES:
		var hand: int = behavior.bones["hand." + side]
		var elbow: int = behavior.bones["forearm." + side]
		var arm: int = behavior.bones["upper_arm." + side]
		if skeleton.get_bone_parent(hand) != elbow or skeleton.get_bone_parent(elbow) != arm \
				or skeleton.get_bone_parent(arm) != behavior.bones["clavicle." + side]:
			return false
		var wrist := skeleton.get_bone_global_rest(hand)
		var index := skeleton.get_bone_global_rest(behavior.bones["index.01." + side])
		var little := skeleton.get_bone_global_rest(behavior.bones["pinky.01." + side])
		var across := wrist.basis.inverse() * (index.origin - little.origin)
		var offset := behavior.palm_offset(side)
		if offset.length() < .001 or across.slide(offset.normalized()).length() < .001:
			return false
		_palm[side] = offset
		_axes[side] = Basis.looking_at(offset, across).transposed()
		_span[side] = skeleton.get_bone_rest(elbow).origin.length() + skeleton.get_bone_rest(hand).origin.length()
	for key: String in behavior.bones:
		if key in ["chest", "neck", "head"] or (key.right(2) in [".L", ".R"] and \
				key.get_slice(".", 0) in ["clavicle", "upper_arm", "shoulder_blend", "forearm", "hand",
				"thumb", "index", "middle", "ring", "pinky"]):
			_joints.append(behavior.bones[key])
	_source.resize(_joints.size())
	_result.resize(_joints.size())
	_rig = skeleton
	_ik = behavior
	return true


func _detach() -> void:
	begin_frame()
	_rig = null
	_ik = null
	_joints.clear()
	_source.clear()
	_result.clear()
	_palm.clear()
	_axes.clear()
	_span.clear()


## Normally called before the next motion.advance(). Also safe when a caller
## has already sampled a different animation or replaced the actor's model.
func begin_frame() -> void:
	if not _applied:
		return
	_applied = false
	if not is_instance_valid(_rig):
		return
	for i in _joints.size():
		var joint := _joints[i]
		if _rig.get_bone_pose_rotation(joint).is_equal_approx(_result[i]):
			_rig.set_bone_pose_rotation(joint, _source[i])


func _capture() -> void:
	for i in _joints.size():
		_source[i] = _rig.get_bone_pose_rotation(_joints[i])


func _finish_pose() -> void:
	for i in _joints.size():
		_result[i] = _rig.get_bone_pose_rotation(_joints[i])
	_applied = true


func _point(key: String) -> Vector3:
	return _rig.to_global(_ik.point(_ik.bones[key]))


func _center() -> Vector3:
	return (_point("upper_arm.L") + _point("upper_arm.R")) * .5


func _size() -> float:
	return clampf((_span.R + _palm.R.length()) * _rig.global_basis.y.length() / .38, .72, 1.23)


func _palm_at(side: String) -> Vector3:
	var wrist := _rig.get_bone_global_pose(_ik.bones["hand." + side])
	return _rig.to_global(wrist * _palm[side])


## The imported presenter faces +Z, weapons and the camera face -Z. At a
## vertical shot the avatar's lateral axis disambiguates roll, even upside down.
func _view(forward: Vector3, up: Vector3) -> Basis:
	var f := forward.normalized()
	var right := f.cross(up)
	if right.length_squared() < .0001:
		right = -_rig.global_basis.x.slide(f)
		if right.length_squared() < .0001:
			right = _rig.global_basis.z.slide(f)
	right = right.normalized()
	return Basis(right, right.cross(f).normalized(), -f)


func _turn(joint: int, rotation: Basis) -> void:
	var parent := _rig.get_bone_global_pose(_rig.get_bone_parent(joint)).basis.orthonormalized()
	var local := _rig.global_basis.orthonormalized() * parent
	var correction := (local.transposed() * rotation * local).get_rotation_quaternion()
	_rig.set_bone_pose_rotation(joint, (correction * _rig.get_bone_pose_rotation(joint)).normalized())


func _bone_axes(joint: int) -> Basis:
	var rest := _rig.get_bone_global_rest(joint).basis.orthonormalized()
	return (_rig.global_basis * _rig.get_bone_global_pose(joint).basis * rest.transposed()).orthonormalized()


func _look(view: Basis, flat: Basis, twist: float, lean: float, weight: float) -> void:
	var pitch := asin(clampf(-view.z.dot(flat.y), -1., 1.))
	# When looking over the crown, share the last degrees with the thorax.
	# This preserves the neck limit and keeps the pelvis planted on its own
	# gravity plane. The lateral turn fades before the vertical singularity.
	var overhead := smoothstep(.78,1.52,pitch)
	var lift := pitch * .23 + lean + .17*overhead
	_turn(_ik.bones.chest, Basis(flat.y, twist * weight) * Basis(flat.x, lift * weight))
	# Cancel only the part of the running/crouching lean that would pull the
	# face off the sight. Keep the pelvis, base of the spine and feet untouched.
	var head := _bone_axes(_ik.bones.head)
	var local := head.transposed() * -view.z
	var yaw := clampf(atan2(local.x, local.z), -1.08, 1.08)
	yaw *= smoothstep(.015, .24, view.z.slide(flat.y).length())
	var nod := clampf(asin(clampf(local.y, -1., 1.)), -1.03, 1.13)
	var turn := Basis(head.y, yaw * weight) * Basis(head.x, -nod * weight)
	var q := turn.get_rotation_quaternion()
	if overhead > 0.:
		# The body can have a roll component while airborne. Raising about
		# head.x alone would then point sideways, even with no view yaw.
		var axis := head.z.cross(-view.z)
		if axis.length_squared() > .00001:
			var arc := minf(head.z.angle_to(-view.z),1.13)
			var overhead_turn := Quaternion(axis.normalized(),arc*weight)
			q = q.slerp(overhead_turn,overhead)
	_turn(_ik.bones.neck, Basis(Quaternion.IDENTITY.slerp(q, .36)))
	_turn(_ik.bones.head, Basis(Quaternion.IDENTITY.slerp(q, .64)))


## Project one rigid item, not two independent hands. Wrist reach describes
## balls in grip space. When both limits bind, use the intersection circle.
static func _fit(p: Vector3, a: Vector3, ra: float, b: Vector3, rb: float) -> Vector3:
	var one := a + (p - a).limit_length(ra)
	if one.distance_squared_to(b) <= rb * rb:
		return one
	var two := b + (p - b).limit_length(rb)
	if two.distance_squared_to(a) <= ra * ra:
		return two
	var distance := a.distance_to(b)
	if distance < .00001:
		return a + (p - a).limit_length(minf(ra, rb))
	var axis := (b - a) / distance
	if distance >= ra + rb:
		return a + axis * ra
	var along := (ra * ra - rb * rb + distance * distance) / (2. * distance)
	var center := a + axis * along
	var radial := (p - center).slide(axis).normalized()
	return center + radial * sqrt(maxf(0., ra * ra - along * along))


func _prepare(side: String, contact: Transform3D, flat: Basis, style: String) -> Dictionary:
	var s := 1. if side == "R" else -1.
	var pole := flat * Vector3(s * .69, -1., .41)
	var towards := (contact.origin - _point("upper_arm." + side)).normalized()
	var axis := -flat.z
	var row := contact.basis.y
	match style:
		"trigger":
			axis = contact.basis * Vector3(-s * .17, .13, -1.)
		"cradle":
			axis = contact.basis * Vector3(-s * .59, .27, -.78)
			row = -contact.basis.z
			pole = flat * Vector3(s * .38, -1., .26)
		"draw":
			axis = contact.basis * Vector3(-s * .22, .04, -1.)
			pole = flat * Vector3(s * .85, .05, 1.)
		"cuff", "fist":
			axis = towards - flat.z * .48 + flat.y * .37 - flat.x * s * .32
			row = flat.y - flat.x * s * .49
		"load":
			axis = towards - flat.z * .46 - flat.x * s * .48
			row = flat.y
		"staff", "blade":
			axis = towards * .65 - flat.z * .66 - flat.x * s * .38 + flat.y * .29
			if style == "staff":
				axis -= flat.x * s * .24
		"shield":
			axis = -contact.basis.z - contact.basis.x * s * .44
	axis = axis.normalized()
	if row.slide(axis).length_squared() < .09:
		row = flat.y if absf(axis.dot(flat.y)) < .9 else -flat.z
	var orient := Basis.looking_at(axis, row)
	var offset: Vector3 = axis * _palm[side].length() * _rig.global_basis.y.length()
	_ik.guide_shoulder(side, contact.origin - offset)
	var shoulder := _point("upper_arm." + side)
	var radius: float = _span[side] * _rig.global_basis.y.length() * .955
	return {"side":side, "pole":pole, "axes":orient, "delta":offset, "style":style,
		"center":shoulder + offset, "radius":radius}


func _place(hand: Dictionary, goal: Vector3, trigger: float, relaxed: float) -> void:
	var side: String = hand.side
	var upper: int = _ik.bones["upper_arm." + side]
	var lower: int = _ik.bones["forearm." + side]
	var wrist: int = _ik.bones["hand." + side]
	_ik.reach(upper, lower, wrist, goal - hand.delta, hand.pole)
	var forearm := (_point("hand." + side) - _point("forearm." + side)).normalized()
	var target: Basis = hand.axes * _axes[side]
	# Distribute pronation along the forearm. Rotating around the actual
	# elbow-wrist axis changes neither the reach nor the position of the elbow.
	var lower_basis := (_rig.global_basis * _rig.get_bone_global_pose(lower).basis).orthonormalized()
	var neutral := lower_basis * _rig.get_bone_rest(wrist).basis.orthonormalized()
	var turn := (target * neutral.transposed()).get_rotation_quaternion()
	if turn.w < 0.:
		turn = -turn
	var twist := 2. * atan2(Vector3(turn.x, turn.y, turn.z).dot(forearm), turn.w)
	_turn(lower, Basis(forearm, clampf(twist * .68, -1.43, 1.43)))
	lower_basis = (_rig.global_basis * _rig.get_bone_global_pose(lower).basis).orthonormalized()
	var bend := (lower_basis.transposed() * target).get_rotation_quaternion()
	var rest := _rig.get_bone_rest(wrist).basis.get_rotation_quaternion()
	var angle := rest.angle_to(bend)
	var fore := _rig.get_bone_rest(wrist).origin
	var palm: Vector3 = _palm[side]
	if angle > 1.36:
		bend = rest.slerp(bend, 1.36 / angle).normalized()
		# Near extension an angled wrist shortens the effective forearm.
		# Unbend just enough to reach the handle, without stretching a bone.
		var distance := _rig.to_local(goal).distance_to(_ik.point(upper))
		var need := distance - _ik.point(lower).distance_to(_ik.point(upper)) + .0002
		if (fore + bend * palm).length() < need:
			var aligned := Quaternion((rest * palm).normalized(), fore.normalized()) * rest
			var lo := 0.
			var hi := 1.
			for i in 6:
				var t := (lo + hi) * .5
				if (fore + bend.slerp(aligned, t) * palm).length() < need:
					lo = t
				else:
					hi = t
			bend = bend.slerp(aligned, hi).normalized()
	_rig.set_bone_pose_rotation(wrist, bend)
	# Re-solve using the bent wrist and palm as one rigid distal link.
	var distal := fore + bend * palm
	if angle > 1.36:
		_recenter(upper, lower, distal, goal, hand.pole)
	_limit_roll(lower, distal.normalized())
	_ik.shoulder_cap(side)
	_fingers(hand, trigger, relaxed)


func _recenter(upper: int, lower: int, distal: Vector3, goal: Vector3, pole: Vector3) -> void:
	var a := _ik.point(upper)
	var arm := a.distance_to(_ik.point(lower))
	var ray := _rig.to_local(goal) - a
	var axis := ray.normalized()
	if axis.is_zero_approx():
		return
	var reach := clampf(ray.length(), absf(arm - distal.length()) + .0001, arm + distal.length() - .0001)
	var along := (arm * arm - distal.length_squared() + reach * reach) / (2. * reach)
	var bend := (_rig.global_basis.inverse() * pole).slide(axis).normalized()
	if bend.is_zero_approx():
		bend = axis.cross(Vector3.UP if absf(axis.y) < .9 else Vector3.RIGHT).normalized()
	var elbow := a + axis * along + bend * sqrt(maxf(0., arm * arm - along * along))
	_ik.aim(upper, lower, elbow)
	var start := _rig.global_basis * _rig.get_bone_global_pose(lower).basis * distal
	var end := _rig.to_global(a + axis * reach) - _rig.to_global(_ik.point(lower))
	_turn(lower, Basis(Quaternion(start.normalized(), end.normalized())))


func _limit_roll(lower: int, axis: Vector3) -> void:
	# Same rest-relative Y limit as avatar_locomotion. Twist around the
	# elbow-to-palm axis instead of local Y to preserve contact exactly.
	var pose := _rig.get_bone_pose_rotation(lower)
	var q := _rig.get_bone_rest(lower).basis.get_rotation_quaternion().inverse() * pose
	var spin := wrapf(2. * atan2(q.y, q.w), -PI, PI)
	if absf(spin) <= 1.31:
		return
	var half := clampf(spin, -1.31, 1.31) * .5
	var v := Vector3(q.x, q.y, q.z)
	# Solve (q * correction).y / (q * correction).w = tan(half).
	var a := q.y * cos(half) - q.w * sin(half)
	var b := (q.w * axis.y + v.cross(axis).y) * cos(half) + v.dot(axis) * sin(half)
	var correction := wrapf(2. * atan2(-a, b), -PI, PI)
	_rig.set_bone_pose_rotation(lower, (pose * Quaternion(axis, correction)).normalized())


func _fingers(hand: Dictionary, trigger: float, relaxed: float) -> void:
	var side: String = hand.side
	var s := 1. if side == "R" else -1.
	var tight := .98 if hand.style in ["fist", "cuff"] else .79
	if hand.style == "cradle":
		tight = .61
	tight *= 1. - .84 * relaxed
	_ik.close_fingers(side, tight * .63, tight * 1.19)
	if hand.style in ["trigger", "draw"]:
		var bend := .19 + trigger * .32 if hand.style == "trigger" else .83
		for j in range(1, 4):
			var index: int = _ik.bones.get("index.0%d." % j + side, -1)
			if index >= 0:
				var rest := _rig.get_bone_rest(index).basis.get_rotation_quaternion()
				_rig.set_bone_pose_rotation(index, rest * Quaternion(Vector3.BACK, -s * bend * (1. - relaxed)))
	var thumb: int = _ik.bones.get("thumb.01." + side, -1)
	var next: int = _ik.bones.get("thumb.02." + side, -1)
	if thumb >= 0 and next >= 0:
		var pad: Vector3 = _palm_at(side) + hand.axes * Vector3(-s * .018, .026, .012)
		var start := _rig.get_bone_rest(thumb).basis.get_rotation_quaternion()
		_ik.aim(thumb, next, _rig.to_local(pad))
		_rig.set_bone_pose_rotation(thumb, start.slerp(_rig.get_bone_pose_rotation(thumb), tight * .68))


## Both contact positions are expressed in world metres before applying IK.
func _solve(plan: Dictionary, flat: Basis) -> void:
	var lead: Transform3D = plan.grip
	var other: Transform3D = plan.other
	var primary := _prepare(plan.side, lead, flat, plan.style)
	var support := _prepare("L" if plan.side == "R" else "R", other, flat, plan.helper)
	var goal := lead.origin
	var offset := other.origin - goal
	if plan.linked:
		goal = _fit(goal, primary.center, primary.radius, support.center - offset, support.radius)
		other.origin = goal + offset
	else:
		goal = primary.center + (goal - primary.center).limit_length(primary.radius)
		other.origin = support.center + (other.origin - support.center).limit_length(support.radius)
	_place(primary, goal, plan.trigger, 0.)
	_place(support, other.origin, 0., plan.relax)
	lead.origin = _palm_at(primary.side)
	other.origin = _palm_at(support.side)
	# A hollow bracer surrounds the actual forearm, not the barrel axis.
	if plan.style == "cuff":
		lead.basis = _view(lead.origin - _point("forearm." + primary.side), flat.y)
		other.basis = _view(other.origin - _point("forearm." + support.side), flat.y)
	plan.grip = lead
	plan.other = other
