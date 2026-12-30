# SPDX-License-Identifier: GPL-3.0-or-later
extends "res://addons/avatar/character_motor.gd"
## The boot rolls around a low, square lip. The capsule centre need not reach
## the upper tread in one tick, especially when starting on a light stick.
const UP := Vector3.UP
# The grass lies .16 below the main plaza and .171 below district paving.
const MAX_STEP := .18
const SKIN := .004
const MIN_COS := .24
# Cabin structure, island walks and the expedition floor. Furniture, the
# exterior hull and ferry have separate layers. Always sweep the full mask.
const FLOORS := 1 | 8 | (1 << 19)
const People = preload("people_contact.gd")
const Person = People.Person
var _people := People.new()
var allow_steps := true
var step_height := 0.
var _contact := KinematicCollision3D.new()
var _support := KinematicCollision3D.new()
var _ray := PhysicsRayQueryParameters3D.new()

func _init() -> void:
	# The same physical profile is used by the walker and isolated road tests.
	standing_height = 1.3
	crouch_height = .85
	radius = .25
	run_speed = 3.45
	sprint_speed = 7.4
	run_threshold = 1.62
	gait_on_surface = true
	# Both takeoffs use the same impulse. Keep local gravity and analogue
	# steering in control of the arc, including a jump from a standstill.
	jump_speed = 5.2

func bind(character: CharacterBody3D) -> void:
	super.bind(character)
	_ray.exclude = [character.get_rid()]
	_ray.hit_from_inside = true

func reset() -> void:
	super.reset()
	_people.reset()
	step_height = 0.

func _fixed(target: Object) -> bool:
	var surface := target as StaticBody3D
	if not surface or surface is AnimatableBody3D:
		return false
	if (surface.collision_layer & FLOORS) == 0 or not surface.constant_linear_velocity.is_zero_approx() \
			or not surface.constant_angular_velocity.is_zero_approx():
		return false
	if surface.name == &"Footing" or surface.name == &"DeckFittings":
		return false
	var node: Node = surface
	while node:
		if node.is_in_group(&"egregore_person") or node.has_meta(&"item") or node.has_meta(&"wayfarer_lift"):
			return false
		node = node.get_parent()
	return true

func _floor_at(point: Vector3) -> Dictionary:
	_ray.from = point + UP*.055
	_ray.to = point - UP*(MAX_STEP+.035)
	var hit := body.get_world_3d().direct_space_state.intersect_ray(_ray)
	if hit.is_empty() or hit.normal.y < .85 or not _fixed(hit.collider):
		return {}
	return hit

# Require two distinct walking surfaces. A rail, spike or stack of shallow
# shelves has no usable footprint, even if it shares a body with the street.
func _tread(rim: Vector3, inward: Vector3, obstacle: Object) -> float:
	_ray.collision_mask = body.collision_mask
	var top := _floor_at(rim + inward*.052)
	if top.is_empty() or top.collider != obstacle:
		return INF
	var low := _floor_at(rim - inward*.065)
	if low.is_empty():
		return INF
	# Compare the two planes at the edge. On an uninterrupted slope the
	# rays return different heights, but the extrapolated levels coincide.
	var upper: float = top.normal.dot(top.position-rim)/top.normal.y
	var lower: float = low.normal.dot(low.position-rim)/low.normal.y
	var rise := upper-lower
	if rise < .015 or rise > MAX_STEP+.001:
		return INF
	var across := UP.cross(inward)*radius*.62
	var heel := rim + inward*radius*.76
	for side in 2:
		var foot := _floor_at(heel + across*(side*2-1))
		if foot.is_empty() or absf(top.normal.dot(foot.position-top.position)) > .015:
			return INF
	return rim.y+upper

func _planted(pose: Transform3D) -> bool:
	pose.origin.y += SKIN
	return body.test_move(pose, -UP*(SKIN+.012), _support, body.safe_margin) \
			and _support.get_normal().y >= MIN_COS and _fixed(_support.get_collider())

func _rim_normal(pose: Transform3D) -> Vector3:
	if not _planted(pose):
		return Vector3.ZERO
	var normal := _support.get_normal()
	if normal.y >= .9999:
		return Vector3.ZERO
	var high := _tread(_support.get_position(), -normal.slide(UP).normalized(), _support.get_collider())
	return normal if absf(high-pose.origin.y) <= MAX_STEP+SKIN else Vector3.ZERO

func _rise(pose: Transform3D, travel: Vector3) -> float:
	if not body.test_move(pose, travel, _contact, body.safe_margin):
		return 0.
	var normal := _contact.get_normal()
	var rim := _contact.get_position()
	var obstacle := _contact.get_collider()
	if normal.y < MIN_COS or not _fixed(obstacle):
		return 0.
	# A long stride can finish one rounded contact and meet the next
	# riser. Look just over the first crown, still measuring all heights
	# and sweeping the full path from the original planted pose.
	if normal.y > .9 and travel.length_squared() > SKIN*radius:
		var crown := maxf(0.,rim.y-pose.origin.y)+SKIN
		if crown <= MAX_STEP+SKIN and body.test_move(pose.translated(UP*crown),travel,_support,body.safe_margin) \
				and _support.get_normal().y < .9:
			normal = _support.get_normal()
			rim = _support.get_position()
			obstacle = _support.get_collider()
			if not _fixed(obstacle):
				return 0.
	if normal.y < MIN_COS or normal.y >= .9999 or rim.y > pose.origin.y+MAX_STEP+SKIN:
		return 0.
	var inward := -normal.slide(UP).normalized()
	# Even a shallow tangent can launch the sole above the next tread.
	# Once the centre crosses the contact, measure the actual destination.
	if normal.y > .9 and normal.dot(body.get_floor_normal()) > .9999 \
			and (pose.origin+travel-rim).dot(inward) < 0.:
		return 0.
	if travel.dot(inward) <= 0. or not _planted(pose):
		return 0.
	var high := _tread(rim, inward, obstacle) - pose.origin.y
	if high <= 0. or high > MAX_STEP+.001:
		return 0.
	# Check the entire standing/crouching capsule to the lip before the
	# first increment. A low ceiling must stop us on the approach side.
	var lift := UP*(high+SKIN)
	if body.test_move(pose, lift):
		return 0.
	var above := pose.translated(lift)
	var over := travel + inward*maxf(0.,(rim-pose.origin-travel).dot(inward))
	if body.test_move(above, over, null, body.safe_margin, true):
		return 0.
	# Measure the height under this tick's destination, not the full riser.
	# Keep the original horizontal displacement and require actual contact.
	if not body.test_move(above.translated(travel), -lift-UP*SKIN, _support, body.safe_margin):
		return 0.
	if _support.get_collider() != obstacle or _support.get_normal().y < MIN_COS:
		return 0.
	var dy := lift.y + _support.get_travel().y
	if dy <= 0. or dy > high+SKIN:
		return 0.
	var rise := minf(dy+SKIN,lift.y)
	if body.test_move(pose.translated(UP*rise),travel,null,body.safe_margin,true):
		return 0.
	return rise

# At either end of a step the rounded sole can touch a corner steeper
# than the walkable plane. Only vertical contact with a measured corner
# can use a wider angle. Horizontal travel keeps the SDK's angle.
func _settle(pose: Transform3D) -> void:
	var depth := minf(MAX_STEP+SKIN,body.floor_snap_length)
	if not body.test_move(body.global_transform, -UP*depth, _contact, body.safe_margin, true):
		return
	var normal := _contact.get_normal()
	if normal.y < MIN_COS or not _fixed(_contact.get_collider()) or not _planted(pose):
		return
	var slope := body.floor_max_angle
	var snap := body.floor_snap_length
	# Near the floor limit, two casts of different lengths can classify
	# the same corner differently. Validate it on either side of the limit
	# and use the exact same vertical sweep for the snap.
	if normal.y < cos(slope-.03):
		var high := _tread(_contact.get_position(), -normal.slide(UP).normalized(), _contact.get_collider())
		if absf(high-pose.origin.y) > MAX_STEP+SKIN:
			return
		body.floor_max_angle = maxf(slope,acos(normal.y)+.03)
	body.floor_snap_length = depth
	body.apply_floor_snap()
	body.floor_max_angle = slope
	body.floor_snap_length = snap

# The rounded sole and torso can meet with an exactly vertical normal.
# Resolve that contact before move_and_slide can award a floor/air step.
func _shoulder(was_on_floor: bool) -> bool:
	if body.velocity.y >= 0. or body.floor_snap_length <= 0. or _mobility != &"" \
			or body.motion_mode != CharacterBody3D.MOTION_MODE_GROUNDED or not body.up_direction.is_equal_approx(UP):
		return false
	if was_on_floor:
		# Also release an old snap from a ledge. No extra cast on a walk.
		if body.get_slide_collision_count()==0:
			return false
		var last := body.get_last_slide_collision()
		if last.get_normal().y < .01 or not last.get_collider() is Person:
			return false
	var dt := body.get_physics_process_delta_time()
	var motion := body.velocity*dt
	if not body.test_move(body.global_transform,motion,_contact,body.safe_margin,true):
		return false
	var person := _contact.get_collider() as Person
	var normal := _contact.get_normal()
	if not person or normal.y < .01:
		return false
	var start := body.global_position
	body.move_and_collide(motion,false,body.safe_margin,true)
	var travelled := body.global_position-start
	var left := clampf(1.-travelled.dot(motion)/motion.length_squared(),0.,1.)
	var horizontal := body.velocity.slide(UP)
	var offset := (body.global_position-person.global_position).slide(UP)
	if offset.length()>.001 and horizontal.dot(offset)<0.:
		horizontal = horizontal.slide(offset.normalized())
	var slip := horizontal
	if slip.is_zero_approx():
		_ray.collision_mask = body.collision_mask
		slip = _people.slip(body,person,collider.shape as CapsuleShape3D,_floor_at)*1.05
	else:
		_people.reset()
	# Spend only the unused fraction of this tick along the tangent.
	# Never convert fall speed to a lateral impulse or carry passive drift.
	var down := minf(-body.velocity.y,maxf(0.,slip.dot(normal)/normal.y))
	body.velocity = (slip-UP*down)*left
	body.motion_mode = CharacterBody3D.MOTION_MODE_FLOATING
	super._move_and_measure(false)
	body.motion_mode = CharacterBody3D.MOTION_MODE_GROUNDED
	body.velocity = horizontal-UP*down
	ground_velocity = (body.global_position-start).slide(UP)/dt
	actual_speed = ground_velocity.length()
	surface_speed = actual_speed
	return true

func _move_and_measure(was_on_floor: bool) -> void:
	step_height = 0.
	if (body.collision_mask & Person.PERSON_LAYER) and _shoulder(was_on_floor):
		return
	# traverse() disables snap, including the grapple and gravity boots.
	if not allow_steps or not was_on_floor or body.velocity.y > 0. or _mobility != &"" \
			or body.floor_snap_length <= 0. or not body.up_direction.is_equal_approx(UP) \
			or body.motion_mode != CharacterBody3D.MOTION_MODE_GROUNDED \
			or not body.get_platform_velocity().is_zero_approx() or not body.get_platform_angular_velocity().is_zero_approx():
		super._move_and_measure(was_on_floor)
		if landed:
			_people.reset()
		return
	var pose := body.global_transform
	var normal := body.get_floor_normal()
	var travel := body.velocity.slide(UP)*body.get_physics_process_delta_time()
	var idle := travel.is_zero_approx()
	var rise := 0. if idle else _rise(pose,travel)
	var slope := body.floor_max_angle
	var rim := Vector3.ZERO
	if rise == 0. and normal.y < .9999 and (idle or travel.dot(normal) >= 0.):
		rim = _rim_normal(pose)
	var rolling := rise > 0. or rim != Vector3.ZERO or normal.y < cos(slope)
	var constant_speed := body.floor_constant_speed
	if idle and rim != Vector3.ZERO:
		# Retain the SDK's downward pressure. With zero horizontal input
		# floor_stop_on_slope can then hold the verified contact at rest.
		body.floor_max_angle = maxf(slope,acos(rim.y)+.02)
	elif rolling:
		# A departing sole is not a ramp. Projecting the next diagonal
		# stride onto its old tangent would steer us along the stair.
		if rise > 0.:
			body.move_and_collide(UP*rise)
		body.velocity.y = 0.
		body.floor_constant_speed = false
	super._move_and_measure(was_on_floor)
	if idle and rim != Vector3.ZERO:
		body.floor_max_angle = slope
	elif rolling:
		body.floor_constant_speed = constant_speed
	if not body.is_on_floor() and body.velocity.y <= 0.:
		_settle(pose)
	if body.is_on_floor() and (rolling or normal.dot(body.get_floor_normal()) < .999):
		var dy := body.global_position.y-pose.origin.y
		if absf(dy) <= MAX_STEP+SKIN:
			step_height = dy
			if rolling:
				surface_speed = actual_speed
