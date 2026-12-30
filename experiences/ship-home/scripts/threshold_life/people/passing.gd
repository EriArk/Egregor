# SPDX-License-Identifier: GPL-3.0-or-later
extends RefCounted
## One set of reservations per visible shortlist, all in shore metres.
## The surveyed path still owns the destination, grade and timetable.
const Body = preload("actor.gd")
const Walk = Body.Walk
const STREET := 8 # EgregoreFlight.WALK_LAYER
const SOLIDS := STREET | 16 # and ShipExterior.HULL_COLLISION
const CLEAR := Body.RADIUS + .25 + .02
const PASS := CLEAR + .10
const SIDE_SPEED := 1.08
const STATURE := Body.HEIGHT * 1.04

var places := PackedVector3Array()
var waiting := false
var _walker: CharacterBody3D
var _added := false
var _shore: Node3D
var _probe := PhysicsShapeQueryParameters3D.new()
var _floor := PhysicsRayQueryParameters3D.new()


func _init() -> void:
	var capsule := CapsuleShape3D.new()
	capsule.radius = Body.RADIUS
	capsule.height = 1.25
	_probe.shape = capsule
	_probe.collision_mask = SOLIDS
	_floor.collision_mask = STREET


func release() -> void:
	if _added and is_instance_valid(_walker):
		_walker.collision_mask &= ~Body.PERSON_LAYER
	_added = false
	_walker = null
	_shore = null
	places.clear()


func begin(shore: Node3D, walker: CharacterBody3D) -> void:
	places.clear()
	if not is_instance_valid(walker) or not walker.is_inside_tree() or (
			not (walker.collision_mask & STREET) or walker.get_world_3d() != shore.get_world_3d()):
		release()
		return
	if _walker != walker:
		release()
		_walker = walker
	_shore = shore
	# The hull, floor, spring arm and indoor masks belong to other systems.
	if not (walker.collision_mask & Body.PERSON_LAYER):
		walker.collision_mask |= Body.PERSON_LAYER
		_added = true
	places.append(shore.to_local(walker.global_position))


# The landing quilt descends 64 mm over 95 mm (normal.y = .829).
# A safe landing and the step off it must agree about that same surface.
func _floor_delta(space: PhysicsDirectSpaceState3D, point: Vector3, up: Vector3) -> float:
	_floor.from = point + up * .18
	_floor.to = point - up * .15
	var hit := space.intersect_ray(_floor)
	if hit.is_empty() or up.dot(hit.normal) < .80:
		return INF
	return up.dot(hit.position - point)


# Extra steps alone require a survey. Check the actual floor, the whole
# capsule, and the way across to it, including thin jambs and guard rails.
func _supported(origin: Vector3, at: Vector3) -> bool:
	var space := _shore.get_world_3d().direct_space_state
	var up := _shore.global_basis.y
	var point := _shore.to_global(at)
	if absf(_floor_delta(space,point,up)) > .12:
		return false
	_probe.transform = Transform3D(_shore.global_basis, point + up * .735)
	_probe.motion = Vector3.ZERO
	if not space.intersect_shape(_probe,1).is_empty():
		return false
	_probe.motion = _shore.global_basis * (origin - at)
	var sweep := space.cast_motion(_probe)
	return not sweep.is_empty() and sweep[0] >= 1.


func _clear(slot: int, a: Vector3, b: Vector3, gap := CLEAR) -> bool:
	var move := (b - a).slide(Vector3.UP)
	var length := move.length_squared()
	for i in places.size():
		if i == slot:
			continue
		var along := places[i] - a
		if absf(along.y) > STATURE:
			continue
		along.y = 0.
		var dot := along.dot(move)
		# At actual capsule contact a tangent or retreat is still possible.
		if dot <= 0. and length > .00000001:
			continue
		var closest := along - move * clampf(dot / maxf(length,.00000001),0.,1.)
		if closest.length_squared() < gap * gap:
			return false
	return true


func _enter(slot: int, path: Walk, at: Vector3) -> Vector3:
	if path.action == "fall":
		# Leave a shoulder's margin along the run. A pilot already walking
		# onto the mat gets priority, without a collider on the empty mat.
		var mat: Vector3 = path.steps[path.segment].look
		var start := Vector3(at.x,mat.y,at.z)
		if not _clear(slot,start,start,PASS) or not _clear(slot,start,mat,PASS):
			return Vector3.INF
		var pilot := places[0]
		var travel := (_shore.global_basis.inverse() * _walker.velocity).slide(Vector3.UP) * path.left
		if absf(pilot.y-mat.y) < STATURE and travel.length_squared() > .0001:
			pilot.y = mat.y
			if Geometry3D.get_closest_point_to_segment(mat,pilot,pilot+travel).distance_to(mat) < PASS:
				return Vector3.INF
	if _clear(slot,at,at):
		return at
	# Never put an occupied chair, a portal fall or a lift on another mark.
	if path.action in ["meal","fall","lift","ride"]:
		return Vector3.INF
	var side := (path.target - path.p).cross(Vector3.UP).normalized()
	if side.is_zero_approx():
		side = Vector3.RIGHT
	for turn: int in [0,4,1,-1,3,-3,2,-2]:
		var next := at + side.rotated(Vector3.UP,turn * PI / 4.) * PASS
		if path.action == "wait" and next.distance_squared_to(path.target) < at.distance_squared_to(path.target):
			continue
		if _clear(slot,next,next) and _supported(at,next):
			return next
	return Vector3.INF


# The guest can land short on the same line. At PASS the spare quilt still
# has over one capsule radius of flat cloth behind and to either side.
# Keep the surveyed vertical arc and shorten only the remaining travel.
func _descend(slot: int, path: Walk, prior: Vector3, offset: Vector3, dt: float) -> Vector3:
	var falling := path.action == "fall"
	var mat: Vector3 = path.steps[path.segment].look if falling else path.p
	# Reduced motion starts on the quilt. Don't relaunch on a settings change.
	if prior.is_equal_approx(mat):
		return prior
	var start := Vector3(prior.x,mat.y,prior.z)
	if offset.is_zero_approx() and _clear(slot,start,mat):
		return path.p
	var run := (Walk.Gate.GUEST_RELEASE - Walk.Gate.Landing.SPARE).slide(Vector3.UP)
	var near := mat + run.normalized() * PASS
	var left := path.left if falling else 0.
	var next := start.lerp(near,dt / (left + dt))
	# Even a last-frame obstruction cannot reverse the flight in one tick.
	next = start.move_toward(next,run.length() * dt / Walk.FALL)
	if not _clear(slot,start,next):
		next = start
	# Someone may have entered the run itself, before the bevel. Settle
	# onto the boards there instead of hovering at the quilt's height.
	var height := path.p.y - mat.y
	if height < .3:
		var space := _shore.get_world_3d().direct_space_state
		var delta := _floor_delta(space,_shore.to_global(next),_shore.global_basis.y)
		if is_finite(delta):
			next.y += delta * (1. - height / .3)
	next.y += height
	return next


func _pass(slot: int, path: Walk, offset: Vector3) -> Vector3:
	var ahead := (path.target - path.p).slide(Vector3.UP).normalized()
	var right := ahead.cross(Vector3.UP)
	var nearest := 1.56
	var drift := 0.
	for i in places.size():
		if i == slot:
			continue
		var d := places[i] - path.p
		if absf(d.y) > STATURE or d.length_squared() > 4.:
			continue
		var forward := d.dot(ahead)
		var side := d.dot(right)
		if forward < -PASS or forward >= nearest or absf(side) >= PASS:
			continue
		nearest = forward
		# Keep the chosen side through a meeting. Two walkers approaching
		# head-on both take their own right, even if the shortlist reorders.
		var prior := offset.dot(right)
		var sign_x := signf(prior) if not is_zero_approx(prior) else (1. if side <= .01 else -1.)
		drift = clampf(side + sign_x * PASS,-PASS,PASS)
	# Look half a step sideways before committing. In a tight passage
	# there may be no passing side at all. Don't alternate against the walls.
	if absf(drift) > .09 and offset.is_zero_approx():
		var reach := right * clampf(drift,-.32,.32)
		if not _supported(path.p,path.p + reach):
			if not _supported(path.p,path.p - reach):
				return Vector3.ZERO
			drift = -signf(drift) * PASS
	return right * drift * (1. - smoothstep(PASS,1.56,nearest))


# A refused step holds the route clock. Moving sideways while waiting is
# allowed, advancing through somebody or losing the corner is not.
func place(slot: int, path: Walk, prior: Vector3, offset: Vector3, dt: float, landing := false) -> Vector3:
	waiting = false
	var at := path.anchor()
	if not prior.is_finite():
		return _enter(slot,path,at)
	if dt <= 0.:
		return prior
	if landing:
		return _descend(slot,path,prior,offset,dt)
	# Rise and greet on the actual footprint. The first walking segment
	# can merge back into the lane, or pass the pilot on this same side.
	if path.action in ["steady","thank"]:
		return prior
	if path.action == "meal":
		if path.age < Walk.RISE and offset.length_squared() > .0036:
			# Finish a detour in the aisle before starting the sitting clip.
			waiting = true
			var approach := prior.move_toward(path.p,SIDE_SPEED * dt)
			return approach if _clear(slot,prior,approach) and _supported(prior,approach) else prior
		var aisle := path.p if path.left < Walk.RISE else at
		if _clear(slot,prior,aisle) and _clear(slot,prior,at):
			return at
		waiting = true
		return prior
	if path.action != "walk" and offset.is_zero_approx() and at.is_equal_approx(prior):
		return at
	var want := _pass(slot,path,offset) if path.action == "walk" else Vector3.ZERO
	var step := offset.move_toward(want,SIDE_SPEED * dt)
	var next := at + step
	if _clear(slot,prior,next):
		if (step.is_zero_approx() and offset.is_zero_approx()) or _supported(prior,next):
			return next
		# A bend may narrow the lane. Keep the available width if it
		# still clears the other person, otherwise wait on this side.
		if not offset.is_zero_approx():
			next = at + offset
			if _clear(slot,prior,next) and _supported(prior,next):
				return next
	waiting = true
	var side := prior + step - offset
	if path.action == "walk" and not side.is_equal_approx(prior) and (
			_clear(slot,prior,side) and _supported(prior,side)):
		return side
	return prior
