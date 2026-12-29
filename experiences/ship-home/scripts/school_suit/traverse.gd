# SPDX-License-Identifier: GPL-3.0-or-later
extends RefCounted
## The pilot and the demonstrator use the same swept capsule. The SDK's
## ordinary step assumes +Y. Traverse retains its collision pass on the bend.
const Motor = preload("res://addons/avatar/character_motor.gd")
const Plan = preload("../practice_art/layout.gd")
const P = Plan.POINTS
const U := Vector3.UP
const RANGE := 15.0
const SPOOL_SPEED := 7.4
const GRIP := .085
const LANE := Plan.HALF_WIDTH - .4
var shore: Node3D
var yard
var court: StaticBody3D
var body: CharacterBody3D
var motor: Motor
var flat: Basis
var locked := false
var hooked := false
var obstructed := false
var hook := Vector3.INF
var line_taken := 0.
var lifted := 0.
var tension := 0.
var travel := 0.
var support := ""
var _previous := Vector3.INF
var _speed := Vector2.ZERO
var _length := 0.
var _entry := Vector3.ZERO
var _started := false
var _blocked := 0.


func bind(isle, controller: Motor) -> void:
	shore = isle.origin
	yard = isle.practice
	court = isle.field.bodies[0]
	motor = controller
	body = motor.body
	flat = Basis.looking_at(shore.global_basis.x.slide(U).normalized(), U)


func valid() -> bool:
	return is_instance_valid(shore) and is_instance_valid(court) and court.is_inside_tree() \
			and not shore.is_queued_for_deletion() and is_instance_valid(body) and body.is_inside_tree()


func feet() -> Vector3:
	return shore.to_local(body.global_position)


func ray(a: Vector3, b: Vector3) -> Dictionary:
	var query := PhysicsRayQueryParameters3D.create(a,b,body.collision_mask,[body.get_rid()])
	query.hit_from_inside = true
	return body.get_world_3d().direct_space_state.intersect_ray(query)


func floor_hit(on_metal := false) -> bool:
	if not body.is_on_floor():
		return false
	var up := body.up_direction
	if body.get_floor_normal().dot(up) < .94:
		return false
	var foot := body.global_position
	var hit := ray(foot + up*.14,foot - up*GRIP)
	return not hit.is_empty() and (not on_metal or hit.collider == court) \
			and hit.normal.dot(up) >= .94


func pad() -> String:
	var at: String = yard.support(feet(),shore.global_basis.inverse()*body.up_direction)
	return at if not at.is_empty() and floor_hit(at in ["reverse","landing"]) else ""


func boot_entry() -> bool:
	var at := feet()
	return not hooked and not locked and not motor.crouched and body.is_on_floor() \
			and (at - P.boots).y < .09 and absf(at.z - P.boots.z) <= LANE \
			and at.x >= Plan.CENTER.x - Plan.RUN and at.x <= Plan.CENTER.x \
			and pad() == "boots"


func engage() -> bool:
	if not boot_entry():
		return false
	_previous = feet()
	_entry = _previous
	# Catch the strip in stride, using the last swept ground velocity.
	var incoming := flat.inverse()*motor.ground_velocity
	_speed = Vector2(-incoming.z,incoming.x).limit_length(motor.run_speed)
	support = ""
	travel = 0.
	locked = true
	_started = true
	return true


func _align(pose: Transform3D) -> void:
	# Transport yaw, pitch and the visual root together. The right stick is
	# still read by Walker in the unfolded plane on every physics step.
	var frame := shore.global_basis * pose.basis
	body.global_basis = (frame * flat.inverse()).orthonormalized()
	body.up_direction = frame.y.normalized()


func ride(dt: float, direction: Vector3) -> bool:
	if not locked or not valid() or dt <= 0.:
		return false
	var point := feet()
	var s: float = yard.boot_distance(point)
	var pose: Transform3D = yard.boot_frame(s,point.z)
	if point.distance_to(_previous) > GRIP or point.distance_to(pose.origin) > GRIP:
		return false
	_align(pose)
	var axes := shore.global_basis * pose.basis
	var stick := flat.inverse() * direction
	var target := Vector2(-stick.z,stick.x).limit_length() * motor.run_speed
	var acceleration := motor.braking if target.is_zero_approx() else motor.acceleration
	_speed = _speed.move_toward(target,acceleration*dt)
	# Never integrate a virtual distance down the rail. These are only
	# bounds on the attempted velocity. Each next frame starts at real feet.
	var limit := minf(motor.run_speed,.16/dt)
	var ahead := clampf(_speed.x,maxf(-limit,-s/dt),minf(limit,(yard.BOOT_LENGTH-s)/dt))
	var across := clampf(_speed.y,(Plan.CENTER.z-LANE-point.z)/dt,(Plan.CENTER.z+LANE-point.z)/dt)
	var tangent := axes.x * across - axes.z * ahead
	# Inward normal is up. Preload the soles against the physical facets,
	# including the change of normal at the seams. Keep gravity local.
	var fall := maxf(.65,-body.velocity.dot(axes.y)) + motor.gravity*dt
	motor.traverse(tangent - axes.y*minf(2.8,fall),"walk",_started)
	_started = false
	if not body.is_on_floor():
		var snap := body.floor_snap_length
		body.floor_snap_length = GRIP
		body.apply_floor_snap()
		body.floor_snap_length = snap
	var next := feet()
	var now: float = yard.boot_distance(next)
	if next.distance_to(point) > dt*motor.run_speed+.065:
		return false
	_align(yard.boot_frame(now,next.z))
	support = pad()
	if support not in ["boots","reverse"]:
		return false
	if now > Plan.RUN+.12 and not floor_hit(true):
		return false
	var real := (body.get_real_velocity()-body.get_platform_velocity()).slide(body.up_direction)
	# SDK traverse reports the XZ component. A vertical step also has stride.
	motor.ground_velocity = real
	motor.actual_speed = real.length()
	motor.surface_speed = motor.actual_speed
	motor.gait = "idle" if motor.actual_speed < .08 else (
			"walk" if motor.actual_speed <= motor.run_threshold else "run")
	body.velocity = real
	travel += maxf(0.,now-s)
	_previous = next
	return true


func inverted() -> bool:
	return locked and support == "reverse" and body.is_on_floor() \
			and body.get_floor_normal().dot(shore.global_basis.y) < -.98 \
			and body.up_direction.dot(shore.global_basis.y) < -.98 \
			and travel >= Plan.ARC-.08 and feet().y - _entry.y > Plan.RADIUS*1.95


func socket() -> Vector3:
	return body.global_position + body.up_direction*motor.standing_height*.67


func _clear_hub(from: Vector3, point: Vector3) -> bool:
	var target := shore.to_global(point)
	var hit := ray(from,target + (target-from).normalized()*.14)
	return not hit.is_empty() and hit.collider == court and hit.position.distance_to(target) < .055 \
			and hit.normal.dot(shore.global_basis.x) < -.93


func in_range() -> bool:
	var local := shore.to_local(socket())
	var distance := local.distance_to(P.anchor)
	return local.x <= P.anchor.x-.8 and distance <= RANGE and distance >= 2.1


func sight(eye: Vector3, look: Vector3, assist: bool) -> Vector3:
	obstructed = false
	if locked or hooked or motor.crouched or not look.is_finite() or not eye.is_finite():
		return Vector3.INF
	if not in_range():
		return Vector3.INF
	var start := shore.to_local(eye)
	var dir := (shore.global_basis.inverse()*look).normalized()
	var hit: Dictionary = yard.anchor_hit(start,start+dir*(RANGE+4.))
	# A small angular capture zone helps a short stick and the shoulder
	# camera. Both rays must still hit the actual front of the hub.
	if hit.is_empty() and assist and dir.dot(start.direction_to(P.anchor)) > cos(deg_to_rad(11.)):
		hit = yard.anchor_hit(start,P.anchor+start.direction_to(P.anchor)*.1)
	if hit.is_empty():
		return Vector3.INF
	if not _clear_hub(eye,hit.position):
		obstructed = true
		return Vector3.INF
	var local := shore.to_local(socket())
	var grip: Dictionary = yard.anchor_hit(local,hit.position+local.direction_to(hit.position)*.1)
	if grip.is_empty() or not _clear_hub(socket(),grip.position):
		obstructed = true
		return Vector3.INF
	return grip.position


func cast(eye: Vector3, look: Vector3, assist := true) -> bool:
	var target := sight(eye,look,assist)
	if not target.is_finite():
		return false
	hook = target
	_entry = shore.to_local(socket())
	_previous = feet()
	_length = _entry.distance_to(hook)
	_blocked = 0.
	tension = 0.
	line_taken = 0.
	lifted = 0.
	hooked = true
	_started = true
	return true


func pull(dt: float, direction: Vector3) -> bool:
	if not hooked or not valid() or dt <= 0. or _previous.distance_to(feet()) > GRIP:
		return false
	var grip := socket()
	var cable := shore.to_global(hook)-grip
	var span := cable.length()
	if span < 1.75 or span > RANGE+.4 or not _clear_hub(grip,hook):
		return false
	var axis := cable/span
	_length = maxf(1.55,_length-SPOOL_SPEED*dt)
	var speed := body.velocity - U*motor.gravity*dt
	var radial := speed.dot(axis)
	var side := speed.slide(axis).move_toward(direction.slide(axis)*motor.run_speed*.5,dt*12.)
	tension = clampf((span-_length)*38. + (SPOOL_SPEED-radial)*6.,0.,60.)
	var approach := minf(SPOOL_SPEED,radial+tension*dt)
	motor.traverse(side+axis*approach,"pull",_started)
	_started = false
	var now := shore.to_local(socket())
	var gain := span-now.distance_to(hook)
	if gain > (SPOOL_SPEED+.4)*dt or not _clear_hub(socket(),hook):
		return false
	if tension > .05 and gain > 0.:
		line_taken += gain
	lifted = now.y-_entry.y
	_previous = feet()
	_blocked = _blocked+dt if gain < dt*.15 else 0.
	return _blocked < .26 and not body.is_on_ceiling()


func unhook() -> void:
	hooked = false
	hook = Vector3.INF


func release() -> bool:
	unhook()
	if not locked:
		return true
	locked = false
	support = ""
	var up := body.up_direction
	var center := body.global_position + up*motor.standing_height*.5
	var speed := body.velocity.slide(up)
	body.global_basis = Basis.IDENTITY
	body.up_direction = U
	# Turn about the capsule centre, not around feet touching a ceiling.
	# Reject a new overlap with the side wall, upper lip or another solid.
	var upright := center-U*motor.standing_height*.5
	for offset: float in [0.,.04,.14,.29]:
		var candidate := upright + up*offset
		if not motor.can_stand_at(candidate):
			continue
		body.global_position = candidate
		body.velocity = speed.limit_length(motor.run_speed)
		return true
	return false


func safe_feet() -> Vector3:
	var from := feet()
	var pads := [P.start,P.boots,P.catch_mat,P.ramp_foot]
	# If the nearest mat is blocked, try the next nearest clear footing.
	pads.sort_custom(func(a: Vector3, b: Vector3) -> bool:
		return a.distance_squared_to(from) < b.distance_squared_to(from))
	for p: Vector3 in pads:
		for offset: Vector3 in [Vector3.ZERO, Vector3.LEFT*.64, Vector3.RIGHT*.64, Vector3.BACK*.62]:
			var at := shore.to_global(p+offset)
			var hit := ray(at+U*.4,at-U*.32)
			if not hit.is_empty() and hit.normal.dot(U) > .94 and motor.can_stand_at(hit.position+U*.045):
				return hit.position+U*.045
	return Vector3.INF
