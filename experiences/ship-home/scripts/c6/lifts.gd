# SPDX-License-Identifier: GPL-3.0-or-later
extends RefCounted
## Local C6 interlock. Call from the physics owner; no input, camera, save,
## network or ship selection here. Other feet include culled visitors, in
## cabin coordinates. Only an actual rider is excluded from collision tests.
const Carriage := preload("carriage.gd")
const D := preload("decks.gd")
const U := Vector3.UP
const GROUND := 8
const EYE_CLEAR := 1.43
const OFFSET := .14

var bridge := Carriage.new(false)
var dock := Carriage.new(true)
var car: Carriage
var rider: CharacterBody3D
var active: bool:
	get: return car != null
var held := false
var reason: StringName
var origin := 0.
var target := 0.
var _occupied := false
var _feet: Vector3
var _space: PhysicsDirectSpaceState3D
var _probe := PhysicsShapeQueryParameters3D.new()
var _column := CylinderShape3D.new()
var _box := BoxShape3D.new()


func _init(room: Node3D) -> void:
	room.add_child(bridge)
	room.add_child(dock)


func can_depart() -> bool:
	return not active and is_instance_valid(dock) and dock.is_inside_tree() and dock.phase == 0. \
		and is_equal_approx(dock.platform.position.y, dock.upper)


## Walk on and off using the ordinary motor. No pulling a caller through
## the fence or moving a passenger from a lip onto the middle of the car.
func action(lift: Carriage, feet: Vector3) -> StringName:
	if active or not is_instance_valid(lift) or not feet.is_finite() or lift not in [dock, bridge]:
		return &""
	var y := lift.upper if absf(feet.y - lift.upper) < .045 else lift.lower
	if feet.y < y - .002 or feet.y >= y + .045:
		return &""
	var p := Vector3(feet.x, y, feet.z)
	var r := p.distance_to(lift.center(y))
	if is_equal_approx(y, lift.platform.position.y):
		return &"ride" if r <= OFFSET + .000001 else &""
	if r >= lift.radius + .30 and p.distance_to(lift.landing(y)) <= .18:
		return &"call"
	return &""


func _floor(p: Vector3, mask: int, plate := false) -> bool:
	var at := car.to_global(p)
	var up := car.global_basis.y
	var hit := _space.intersect_ray(PhysicsRayQueryParameters3D.create(
		at + up * .06, at - up * .06, mask))
	return not hit.is_empty() and up.dot(hit.normal) > .9 and at.distance_to(hit.position) < .006 \
		and (not plate or hit.collider == car.platform)


func _free(shape: Shape3D, p: Vector3, mask: int, motion := Vector3.ZERO) -> bool:
	_probe.transform = car.global_transform * Transform3D(Basis.IDENTITY, p)
	_probe.shape = shape
	_probe.collision_mask = mask
	_probe.motion = Vector3.ZERO
	if not _space.intersect_shape(_probe, 1).is_empty():
		return false
	if motion.is_zero_approx():
		return true
	_probe.motion = car.global_basis * motion
	return _space.cast_motion(_probe)[0] >= 1.


func _shaft(r: float, low: float, high: float, mask: int) -> bool:
	_column.radius = r
	_column.height = high - low
	return _free(_column, car.center((low + high) * .5), mask)


# Test a supported landing and the whole walk out, not just the end point.
# Probe the additional walking surface when the bottom is supplied by a port.
func _landing(y: float, others: PackedVector3Array) -> bool:
	var ground := car.outer and y == car.lower
	var dest := car.landing(y)
	if not ground and not D.supports(dest):
		return false
	for v: Vector3 in [Vector3.ZERO, Vector3.RIGHT, Vector3.LEFT, Vector3.BACK, Vector3.FORWARD]:
		if not _floor(dest + v * .23, GROUND if ground else 3):
			return false
	if ground:
		for i in 4:
			if not _floor(car.center(y) + car.entry * (car.radius + .025 + .085 * i), GROUND):
				return false
	if not rider:
		return true
	var start := car.center(y) + _feet.slide(U)
	for p in others:
		if absf(p.y - y) < 1.43 and Geometry3D.get_closest_point_to_segment(
				p.slide(U), start.slide(U), dest.slide(U)).distance_to(p.slide(U)) < .52:
			return false
	_column.radius = .25
	_column.height = 1.39
	var offset := U * .713
	var mask := 7 | GROUND | Carriage.EVA if ground else 7
	return _free(_column, dest + offset, mask) and _free(_column, start + offset, mask, dest - start)


func _clear(t: float, others: PackedVector3Array) -> StringName:
	var y := car.upper if t == 0. else car.lower
	var low := minf(y, car.platform.position.y)
	var high := maxf(y, car.platform.position.y)
	var a := minf(t, car.phase)
	var b := maxf(t, car.phase)
	var skirt := .14 if car.outer else .152
	var sliding := car.closed != car.closure(t)
	# Even after the passenger clears the upper lip, a late visitor may
	# have appeared on the shutter itself. Keep watching until it stops.
	var watch := maxf(high + EYE_CLEAR, car.upper + .20) if sliding else high + EYE_CLEAR
	for p in others:
		if not p.is_finite():
			return &"unknown"
		if p.y + EYE_CLEAR >= low - skirt and p.y <= watch \
				and Vector2(p.x, p.z).distance_to(car.axis) < car.radius + .30:
			return &"passenger"
	var skip: Array[RID] = car.mechanisms.duplicate()
	if rider:
		skip.append(rider.get_rid())
	_probe.exclude = skip
	# Only check the gates and seals that still have to move on this leg.
	# A blocked destination must not veto a clear retreat.
	if a < Carriage.GATE and not _free(car.gate_sweep, car.center(car.upper), 7):
		return &"gate"
	if not car.outer and b > Carriage.BOTTOM and not _free(car.gate_sweep, car.center(car.lower), 7):
		return &"gate"
	if sliding:
		if not _shaft(car.disk, car.upper - .11, car.upper + .20, 4):
			return &"passenger"
		_box.size = car.pocket.size
		if not _free(_box, car.pocket.get_center(), 7):
			return &"seal"
	if not _shaft(car.disk, low - skirt, high + EYE_CLEAR, 7):
		return &"shaft"
	if car.outer:
		# The coarse EVA spine above the lip belongs to another view.
		# Keep its belly check separate from the ground and cabin queries.
		if not _shaft(car.disk, low - skirt, minf(car.upper, high + EYE_CLEAR), Carriage.EVA) \
				or not _shaft(car.disk, maxf(low - skirt, car.lower + .009), high + EYE_CLEAR, GROUND):
			return &"outside"
		if t == 1.:
			for i in 9:
				var d := Vector3.ZERO if i == 8 else car.entry.rotated(U, TAU * i / 8.) * (car.disk - .02)
				if not _floor(car.center(y) + d, GROUND):
					return &"floor"
	if not _landing(y, others):
		return &"exit"
	return &""


func begin(lift: Carriage, actor: CharacterBody3D, others: PackedVector3Array,
		berthed := false) -> bool:
	if active:
		return false
	reason = &"unavailable"
	if not is_instance_valid(actor) or not actor.is_inside_tree() or not is_instance_valid(lift) \
			or not lift.is_inside_tree() or lift.get_world_3d() != actor.get_world_3d():
		return false
	var p := lift.to_local(actor.global_position)
	var use := action(lift, p)
	if use == &"":
		return false
	if lift.outer and not berthed:
		reason = &"berth"
		return false
	car = lift
	_space = car.get_world_3d().direct_space_state
	origin = car.phase
	target = 1. - origin
	rider = actor if use == &"ride" else null
	_feet = p - car.platform.position if rider else Vector3.ZERO
	var y := car.upper if absf(p.y - car.upper) < .045 else car.lower
	var ground := car.outer and y == car.lower
	var mask := 1 if rider else (GROUND if ground else 3)
	if not _floor(Vector3(p.x, y, p.z), mask, rider != null):
		reason = &"floor"
	else:
		reason = _clear(target, others)
		if reason == &"" and rider and not _landing(y, others):
			reason = &"exit"
	if reason != &"":
		rider = null
		car = null
		return false
	_occupied = rider != null
	if rider:
		rider.velocity = Vector3.ZERO
	held = false
	return true


func cancel() -> void:
	if active:
		target = origin


## True on a completed trip (including an empty call or a safe return).
## The caller suspends the rider's motor only while rider is non-null.
func advance(dt: float, others: PackedVector3Array, berthed := false) -> bool:
	if not active or not is_instance_valid(car) or not car.is_inside_tree() \
			or not is_finite(dt) or dt <= 0.:
		return false
	if car.outer and not berthed:
		reason = &"berth"
		held = true
		return false
	if _occupied and (not is_instance_valid(rider) or not rider.is_inside_tree() \
			or rider.get_world_3d() != car.get_world_3d()):
		_occupied = false
		rider = null
		cancel()
	reason = _clear(target, others)
	if reason != &"":
		if target == origin or _clear(origin, others) != &"":
			held = true
			return false
		cancel()
	held = false
	var step := minf(.05, dt) / (3.1 if car.outer else 2.75)
	var t := move_toward(car.phase, target, step)
	# One complete physics step locked before either edge starts moving.
	for edge: float in [Carriage.GATE, Carriage.BOTTOM]:
		if (car.phase - edge) * (t - edge) < 0.:
			t = edge
	car.pose(t)
	if rider:
		rider.velocity = Vector3.ZERO
		rider.global_position = car.to_global(car.platform.position + _feet)
	if t != target:
		return false
	rider = null
	car = null
	return true
