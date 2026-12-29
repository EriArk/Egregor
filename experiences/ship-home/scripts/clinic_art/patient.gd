# SPDX-License-Identifier: GPL-3.0-or-later
extends "res://addons/avatar/limb_ik.gd"
## Only the currently presented rig is posed. Neither logical body nor camera
## is assigned here. Use the actual leg lengths, arm width and garment scale.
const Seq = preload("sequence.gd")
const SIDES := ["L","R"]
var visual: Node3D
var scale := Vector3.ONE
var _saved: Array[Transform3D] = []
var _metres := Transform3D.IDENTITY
var _legs: Array[Vector3i] = []
var _sole: Array[Vector3] = []
var _reach := .5

func attach(model: Node3D, skeleton: Skeleton3D) -> bool:
	if not is_instance_valid(model) or not model.transform.is_finite():
		return false
	visual = model
	scale = model.transform.basis.get_scale()
	if minf(scale.x,minf(scale.y,scale.z)) < .001:
		return false
	# The uncustomised ShipWalker has no rig. Its two boots travel on the
	# presentation root. In particular, do not replace it with an SDK actor.
	if skeleton == null:
		return true
	if not is_instance_valid(skeleton) or not model.is_ancestor_of(skeleton):
		return false
	_metres = Transform3D.IDENTITY
	var node: Node3D = skeleton
	while node != model:
		if not node:
			return false
		_metres = node.transform*_metres
		node = node.get_parent_node_3d()
	_metres = Transform3D(Basis.from_scale(scale),Vector3.ZERO)*_metres
	if not _metres.is_finite() or absf(_metres.basis.determinant()) < .000001:
		return false
	bind(skeleton)
	if not bones.has_all(["pelvis","chest","head","neck"]):
		return false
	_legs.clear()
	_sole.clear()
	for side: String in SIDES:
		for joint: String in ["thigh","shin","foot","upper_arm","forearm","hand"]:
			if not bones.has(joint+"."+side):
				return false
		var leg := Vector3i(bones["thigh."+side],bones["shin."+side],bones["foot."+side])
		_legs.append(leg)
		_sole.append(rig.get_bone_global_rest(leg.z).origin)
		var thigh := _metres.basis*rig.get_bone_global_rest(leg.x).basis
		var shin := _metres.basis*rig.get_bone_global_rest(leg.y).basis
		var length := (thigh*rig.get_bone_rest(leg.y).origin).length()
		length += (shin*rig.get_bone_rest(leg.z).origin).length()
		_reach = minf(_reach,maxf(.28,length))
	for i in rig.get_bone_count():
		_saved.append(rig.get_bone_pose(i))
	rig.reset_bone_poses()
	return true

func valid() -> bool:
	return is_instance_valid(visual) and (_saved.is_empty() or (is_instance_valid(rig)
		and rig.get_bone_count() == _saved.size() and visual.is_ancestor_of(rig)))

func release() -> void:
	if is_instance_valid(rig) and rig.get_bone_count() == _saved.size():
		for i in _saved.size():
			rig.set_bone_pose(i,_saved[i])
	_saved.clear()
	_legs.clear()
	_sole.clear()
	_reach = .5
	visual = null
	rig = null
	bones.clear()

# A locked foot stays where its last step ended. The leading foot takes
# one stride, then each trailing ankle two, closing with a single stride.
static func _offset(lead: bool, step: float) -> Vector3:
	var beat := step*5.
	var walk := 0.
	var lift := 0.
	for i in range(0 if lead else 1,5,2):
		var u := smoothstep(float(i),i+1.,beat)
		walk += u*(1. if i == 0 or i == 4 else 2.)
		lift += u*(1.-u)*.34
	var shoe := Seq.RISE*smoothstep(2.15,2.89,walk)
	return Vector3(0,shoe+lift-Seq.RISE*smoothstep(.63,.95,step),Seq.WALK*(step-.25*walk))

func _step(step: float) -> void:
	var hip: int = bones.pelvis
	var sink := 0.
	var inv := _metres.basis.inverse()
	# Lower the pelvis just enough for the planted boot, especially at
	# the rising edge of the footplate. No scaling or stretching a shin.
	for i in 2:
		var d := _offset(i == 0,step)
		var sag := _reach-sqrt(maxf(.001,_reach*_reach-d.z*d.z))
		sink = maxf(sink,sag-d.y)
	var shift := inv*Vector3(.019*sin(step*TAU*2.),-sink,0)
	var parent := rig.get_bone_parent(hip)
	if parent >= 0:
		shift = rig.get_bone_global_rest(parent).basis.inverse()*shift
	rig.set_bone_pose_position(hip,rig.get_bone_rest(hip).origin+shift)
	for i in 2:
		var leg := _legs[i]
		for joint: int in [leg.x,leg.y,leg.z]:
			rig.set_bone_pose_rotation(joint,rig.get_bone_rest(joint).basis.get_rotation_quaternion())
		if step <= 0. or step >= 1.:
			continue
		var goal := _sole[i]+inv*_offset(i == 0,step)
		reach(leg.x,leg.y,leg.z,rig.to_global(goal),rig.global_basis*(inv*Vector3.BACK))
		var ankle := rig.get_bone_global_pose(leg.y).basis.inverse()*rig.get_bone_global_rest(leg.z).basis
		rig.set_bone_pose_rotation(leg.z,ankle.orthonormalized().get_rotation_quaternion())

# Express a small deflection in anatomical axes, not the differing bone rolls.
func _turn(joint: int, rotation: Basis) -> void:
	var parent := rig.get_bone_parent(joint)
	var frame := _metres.basis.orthonormalized()
	if parent >= 0:
		frame *= rig.get_bone_global_rest(parent).basis.orthonormalized()
	var local := frame.transposed()*rotation*frame
	var rest := rig.get_bone_rest(joint).basis.orthonormalized()
	rig.set_bone_pose_rotation(joint,(local*rest).get_rotation_quaternion().normalized())

func pose(frame: Dictionary, upper: bool, still: bool) -> void:
	if _saved.is_empty():
		return
	var u: float = frame.progress
	var step: float = frame.step
	var down: float = frame.tilt
	var active: float = frame.energy
	var breath := 0. if still else sin(TAU*u*(1. if upper else 2.))*sin(u*PI)
	var swing := 0.
	if not upper:
		_step(step)
		swing = sin(step*TAU*2.5)*.18
	_turn(bones.chest,Basis(Vector3.RIGHT,-.022*breath+.028*active))
	_turn(bones.neck,Basis(Vector3.RIGHT,.062*down+.043*active))
	_turn(bones.head,Basis(Vector3.UP,.077*active)*Basis(Vector3.RIGHT,.023*breath))
	for i in 2:
		var side: String = SIDES[i]
		var arm: int = bones["upper_arm."+side]
		var sign_x := signf((_metres*rig.get_bone_global_rest(arm).origin).x)
		var fan := .051+.122*active+.048*down
		_turn(arm,Basis(Vector3.BACK,sign_x*fan)*Basis(Vector3.RIGHT,swing*sign_x-.034))
		_turn(bones["forearm."+side],Basis(Vector3.RIGHT,-.105-.082*active))
		shoulder_cap(side)
		close_fingers(side,.079+.042*down,.112+.072*down)
