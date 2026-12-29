# SPDX-License-Identifier: GPL-3.0-or-later
extends RefCounted
## One real hand, measured once in wrist space. The fitted palm pad and the
## last phalanx of the pointing finger are different ends of an IK chain.
const IK = preload("res://addons/avatar/limb_ik.gd")
const DIGITS := ["index","middle","ring","pinky","thumb"]
const PAD_RADIUS := .0165 # 10.5 mm rubber shaft plus 6 mm finger pad
var wrist: int
var elbow: int
var shoulder: int
var side: String
var sign_x: float
var grip := Vector3.ZERO
var index_pad := Vector3.ZERO
var index_tip := Vector3.ZERO
var ready := false
var _ik: IK
var _rig: Skeleton3D
var _axes := Basis.IDENTITY
var _digits := PackedInt32Array()
var _bind: Array[Quaternion] = []
var _wrap: Array[Quaternion] = []
var _seats: Array[Seat] = []
var _neutral: Quaternion
var _roll: Quaternion
var _upper_rest: Quaternion
var _arm: float
var _fore: Vector3
var _target: Basis
var _delta: Vector3
var _pad: Vector3
var radius: float


# One rigid middle phalanx in the coordinates of the curled base joint.
# Cached with the grasp. At the wrist stop the palm still hits the centre
# but the shaft is no longer parallel to the row of knuckles.
class Seat:
	var joint: Basis
	var root: Vector3
	var start: Vector3
	var end: Vector3
	var outward: Vector3
	var reach: float

	func _init(frame: Basis, base: Vector3, first: Vector3, next: Vector3) -> void:
		joint = frame.orthonormalized().transposed()
		root = joint * base
		start = joint * first
		end = start + joint * next
		outward = start.normalized()
		reach = minf(outward.dot(start), outward.dot(end))

	func clear_shaft(pose: Quaternion, shaft: Vector3, clearance: float) -> Quaternion:
		var axis := joint * shaft
		var a := (root + start).slide(axis)
		var b := (root + end).slide(axis)
		var near := Geometry3D.get_closest_point_to_segment(Vector3.ZERO, a, b)
		if near.length_squared() >= clearance * clearance:
			return pose
		# Support both ends on the same tangent plane. Turn only the
		# base joint, leaving both of the fitted distal bends intact.
		var normal := near.normalized()
		var height := clearance - normal.dot(root)
		if near.is_zero_approx() or height >= reach:
			normal = root.slide(axis).normalized()
			if normal.is_zero_approx():
				return pose
			height = clearance - normal.dot(root)
		var low := minf(normal.dot(start), normal.dot(end))
		# For m = normal + k*outward, |m| differs from 1 by at most k.
		# Thus low + k*reach covers height*|m| for either sign of height.
		var k := maxf(0., height - low) / maxf(.0001, reach - absf(height))
		var support := normal + outward * k
		if support.is_zero_approx():
			return pose
		return (pose * Quaternion(support.normalized(), normal)).normalized()


func _init(ik: IK, which: String) -> void:
	_ik = ik
	_rig = ik.rig
	side = which
	sign_x = 1. if side == "L" else -1.
	wrist = ik.bones.get("hand."+side,-1)
	elbow = ik.bones.get("forearm."+side,-1)
	shoulder = ik.bones.get("upper_arm."+side,-1)
	if mini(wrist,mini(elbow,shoulder)) < 0 or _rig.get_bone_parent(wrist) != elbow:
		return
	_upper_rest = _rig.get_bone_rest(shoulder).basis.get_rotation_quaternion()
	_arm = _rig.get_bone_rest(elbow).origin.length()
	_fore = _rig.get_bone_rest(wrist).origin
	radius = _arm+_fore.length()-.004
	_neutral = _rig.get_bone_rest(wrist).basis.get_rotation_quaternion()
	_roll = _rig.get_bone_rest(elbow).basis.get_rotation_quaternion()
	for finger: String in DIGITS:
		for j in range(1,4):
			var id: int = ik.bones.get("%s.%02d.%s"%[finger,j,side],-1)
			if id < 0:
				return
			_digits.append(id)
			_bind.append(_rig.get_bone_rest(id).basis.get_rotation_quaternion())
	var inverse := _rig.get_bone_global_rest(wrist).affine_inverse()
	var middle := inverse * _rig.get_bone_global_rest(_digits[3]).origin
	var row := inverse.basis * (_rig.get_bone_global_rest(_digits[0]).origin -
			_rig.get_bone_global_rest(_digits[9]).origin)
	if middle.length() < .01 or middle.cross(row).length_squared() < .00000001:
		return
	_axes = Basis.looking_at(middle,row)
	# The centre of a 20 mm thick handle lies beyond the skin of the
	# palm. Its width goes along the row of knuckles, towards the index.
	grip = middle*.83 + _axes.x*(sign_x*.021)
	var end := _rig.get_bone_global_rest(_digits[2])
	index_tip = Vector3.UP*clampf(_rig.get_bone_rest(_digits[2]).origin.length()*.87,.009,.019)
	index_pad = inverse * (end * index_tip)
	for i in range(0,12,3):
		_fit_digit(i,inverse)
	ready = true


func palm() -> Vector3:
	return _rig.get_bone_global_pose(wrist)*grip


func fingertip() -> Vector3:
	return _rig.get_bone_global_pose(_digits[2])*index_tip


# Resolve both shoulder sockets before placing a shared object. A pickup
# clip can carry one socket a long way forward and leave the other behind.
func prepare(goal: Vector3, rail: Basis, point: bool, weight: float) -> Vector3:
	var along := rail*Vector3(.58,.64,.60) if point else rail*Vector3(-.15*sign_x,0.,1.)
	_target = Basis.looking_at(along,rail.y)*_axes.transposed()
	_pad = index_pad if point else grip
	_delta = _target*_pad
	var clav := _rig.get_bone_parent(shoulder)
	var start := _rig.get_bone_pose_rotation(clav)
	var arm := _rig.get_bone_pose_rotation(shoulder)
	_ik.guide_shoulder(side,_rig.to_global(goal-_delta))
	if weight < 1.:
		_blend(clav,start,weight)
		_blend(shoulder,arm,weight)
	return _ik.point(shoulder)+_delta


func _blend(joint: int, start: Quaternion, weight: float) -> void:
	_rig.set_bone_pose_rotation(joint,start.slerp(_rig.get_bone_pose_rotation(joint),weight).normalized())


func _solve(goal: Vector3, weight: float) -> void:
	var upper := _rig.get_bone_pose_rotation(shoulder)
	var lower := _rig.get_bone_pose_rotation(elbow)
	var start := _rig.get_bone_pose_rotation(wrist)
	var pole := Vector3(.63*sign_x,-.98,-.29)
	# Solve the unloaded links from their bind rotations. A donor's axial
	# roll must not flip the thumb on the transition to PickUp_Table.
	_rig.set_bone_pose_rotation(shoulder,_upper_rest)
	_rig.set_bone_pose_rotation(elbow,_roll)
	_ik.reach(shoulder,elbow,wrist,_rig.to_global(goal-_delta),_rig.global_basis*pole)
	var arm := _rig.get_bone_global_pose(shoulder).basis.orthonormalized()
	var axis := _fore.normalized()
	var direction := (_ik.point(wrist)-_ik.point(elbow)).normalized()
	# The shortest swing from the requested hand line to the forearm puts
	# the pronation in the forearm. Return excess twist to the wrist.
	var neutral := _target*Basis(_neutral).transposed()
	var forearm := Basis(Quaternion(neutral*axis,direction))*neutral
	var local := (arm.transposed()*forearm).get_rotation_quaternion()
	var twist := _roll.inverse()*local
	var spin := wrapf(2.*atan2(Vector3(twist.x,twist.y,twist.z).dot(axis),twist.w),-PI,PI)
	local = (local*Quaternion(axis,clampf(spin,-1.30,1.30)-spin)).normalized()
	_rig.set_bone_pose_rotation(elbow,local)
	var bend := ((arm*Basis(local)).transposed()*_target).get_rotation_quaternion()
	var angle := _neutral.angle_to(bend)
	if angle > 1.35:
		bend = _neutral.slerp(bend,1.35/angle).normalized()
		# The effective lower link ends at the actual pad. A second wrist
		# solve followed by another bend clamp would lose that endpoint.
		var ray := goal-_ik.point(shoulder)
		var required := ray.length()-_arm+.0002
		if (_fore+bend*_pad).length() < required:
			var straight := Quaternion((_neutral*_pad).normalized(),axis)*_neutral
			var low := 0.
			var high := 1.
			for j in 7:
				var mid := (low+high)*.5
				if (_fore+bend.slerp(straight,mid)*_pad).length() < required:
					low = mid
				else:
					high = mid
			bend = bend.slerp(straight,high).normalized()
		_seat(ray,_fore+bend*_pad,pole)
	_rig.set_bone_pose_rotation(wrist,bend)
	if weight < 1.:
		_blend(shoulder,upper,weight)
		_blend(elbow,lower,weight)
		_blend(wrist,start,weight)
	_ik.shoulder_cap(side)


func _seat(ray: Vector3, link: Vector3, pole: Vector3) -> void:
	var base := _ik.point(shoulder)
	var axis := ray.normalized()
	var distance := clampf(ray.length(),absf(_arm-link.length())+.0001,_arm+link.length()-.0001)
	var extent := (_arm*_arm-link.length_squared()+distance*distance)/(2.*distance)
	var outward := pole.slide(axis).normalized()
	if outward.is_zero_approx():
		outward = Vector3.RIGHT.slide(axis).normalized()
	var mid := base+axis*extent+outward*sqrt(maxf(0.,_arm*_arm-extent*extent))
	_ik.aim(shoulder,elbow,mid)
	var current := _rig.get_bone_global_pose(elbow).basis.orthonormalized()
	var turn := Quaternion((current*link).normalized(),(base+ray-_ik.point(elbow)).normalized())
	var upper := _rig.get_bone_global_pose(shoulder).basis.orthonormalized()
	var pose := (upper.transposed()*Basis(turn)*current).get_rotation_quaternion()
	# A rotation about the fitted link keeps its pad fixed while limiting
	# the same local forearm spin as in the first pass.
	var q := _roll.inverse()*pose
	var spin := wrapf(2.*atan2(q.y,q.w),-PI,PI)
	if absf(spin) > 1.30:
		var half := .65*signf(spin)
		var v := Vector3(q.x,q.y,q.z)
		var n := link.normalized()
		var a := q.y*cos(half)-q.w*sin(half)
		var b := (q.w*n.y+v.cross(n).y)*cos(half)+v.dot(n)*sin(half)
		pose = pose*Quaternion(n,wrapf(2.*atan2(-a,b),-PI,PI))
	_rig.set_bone_pose_rotation(elbow,pose.normalized())


# Fit the resting wrap once about the measured knuckle axis. Keep the
# axial component of the links as well for a wrist at the bend limit.
func _fit_digit(first: int, inverse: Transform3D) -> void:
	var a := inverse*_rig.get_bone_global_rest(_digits[first])
	var b := inverse*_rig.get_bone_global_rest(_digits[first+1])
	var c := inverse*_rig.get_bone_global_rest(_digits[first+2])
	var hinge := _axes.y*(-sign_x)
	var bend := 1.06 if first != 0 else .98
	var tip := .85
	var root := (a.origin-grip).slide(hinge)
	var link := (b.origin-a.origin).slide(hinge)
	var middle := (c.origin-b.origin).slide(hinge).rotated(hinge,bend)
	var nail := (c.basis.y*clampf(c.origin.distance_to(b.origin)*.87,.009,.019)).slide(hinge)
	nail = nail.rotated(hinge,bend+tip)
	var low := .12
	var high := 1.12
	for j in 7:
		var angle := (low+high)*.5
		var p := root+link.rotated(hinge,angle)
		var q := p+middle.rotated(hinge,angle)
		var r := q+nail.rotated(hinge,angle)
		var gap := minf(_clearance(root,p),minf(_clearance(p,q),_clearance(q,r)))
		if gap > PAD_RADIUS:
			low = angle
		else:
			high = angle
	if side == "L":
		_seats.append(Seat.new(Basis(hinge,low)*a.basis,a.origin-grip,
				(b.origin-a.origin).rotated(hinge,low),(c.origin-b.origin).rotated(hinge,low+bend)))
	_wrap.append((_bind[first]*Quaternion((a.basis.inverse()*hinge).normalized(),low)).normalized())
	_wrap.append((_bind[first+1]*Quaternion((b.basis.inverse()*hinge).normalized(),bend)).normalized())
	_wrap.append((_bind[first+2]*Quaternion((c.basis.inverse()*hinge).normalized(),tip)).normalized())


static func _clearance(a: Vector3, b: Vector3) -> float:
	return Geometry3D.get_closest_point_to_segment(Vector3.ZERO,a,b).length()


func _curl(amount: float, point: bool, shaft := Vector3.ZERO) -> void:
	# The full grasp already has unit rotations. Interpolate only on the
	# approach. The pointing index stays on its measured open chain.
	var knuckle := 0
	for i in _digits.size():
		var pose := _bind[i]
		if i < 12 and (i >= 3 or not point):
			pose = pose.slerp(_wrap[i],.81) if point else _wrap[i]
			if shaft != Vector3.ZERO and i % 3 == 0:
				pose = _seats[knuckle].clear_shaft(pose,shaft,PAD_RADIUS)
				knuckle += 1
		var joint := _digits[i]
		if amount < 1.:
			pose = _rig.get_bone_pose_rotation(joint).slerp(pose,amount).normalized()
		_rig.set_bone_pose_rotation(joint,pose)


func _thumb(joint: int, goal: Vector3, limit: float, amount: float) -> void:
	var id := _digits[joint]
	var original := _rig.get_bone_pose_rotation(id)
	_ik.aim(id,_digits[joint+1],goal)
	var aimed := _rig.get_bone_pose_rotation(id)
	var mix := amount*minf(1.,limit/maxf(.001,original.angle_to(aimed)))
	_rig.set_bone_pose_rotation(id,original.slerp(aimed,mix).normalized())


func hold(centre: Vector3, rail: Basis, amount: float, press: float, shaped := false) -> void:
	_solve(centre,amount)
	# Reach open, then close as the handle seats against the palm.
	var closing := smoothstep(.53,.95,amount)
	var wrist_pose := _rig.get_bone_global_pose(wrist)
	var shaft := Vector3.ZERO
	if shaped and side == "L" and closing == 1.:
		var axis := (wrist_pose.basis.transposed()*rail.y).normalized()
		if axis.dot(_axes.y) < .9999:
			shaft = axis
	_curl(closing,false,shaft)
	# The opposing thumb bears on the operator side. Its small independent
	# press is on the rim, never through the screen or the book.
	var at := wrist_pose*grip
	_thumb(12,at + rail*Vector3(.007*sign_x,.014,-.023),.82,closing)
	_thumb(13,at + rail*Vector3(-.024*sign_x,.012-.008*press,-.022+.005*press),.93,closing)


func touch(p: Vector3, panel: Basis, amount: float) -> void:
	_solve(p,amount)
	_curl(amount,true)
	_thumb(12,palm()+panel*Vector3(.005,.01,-.024),.65,amount)
