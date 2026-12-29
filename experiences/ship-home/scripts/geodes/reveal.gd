# SPDX-License-Identifier: GPL-3.0-or-later
extends RefCounted
## Plan a small, fixed-lens orbit once per stopped pilot. The host owns
## playback, visibility, time, interrupt and the ordinary walker camera.
const FOV := 56.
const SWEEP := .192 # 11 degrees end to end
var station: String
var feet: Vector3
var _feature: Vector3
var _pivot: Vector3
var _arm: Vector3
var _focus: Vector3
var _turn: float
var _water: bool


func _init(room: Node3D, which: String, pilot: Vector3, mask: int) -> void:
	station = which
	feet = pilot
	_water = which == "spring"
	_feature = room.fall if _water else room.ore
	var across := (_feature - feet).slide(Vector3.UP).normalized()
	var tangent := across.cross(Vector3.UP)
	if tangent.z < 0.:
		tangent = -tangent
	# Face back over the pool from the far shore. At the ore look down
	# the descending path, leaving the deeper chamber visible beyond it.
	if _water:
		tangent = -tangent
	_turn = signf(tangent.cross(across).y) * SWEEP
	_focus = _feature + Vector3.UP * (clampf(_feature.distance_to(feet)*.32, 1.86, 3.1) if _water else 1.59)
	_pivot = feet.lerp(_feature, .27 if _water else .41)
	var space := room.get_world_3d().direct_space_state if room.is_inside_tree() else null
	var query := PhysicsShapeQueryParameters3D.new()
	var lens := SphereShape3D.new()
	lens.radius = .28
	query.shape = lens
	query.collision_mask = mask
	# A narrow spur at the frame edge can clear every central ray yet
	# fill the foreground during the arc. Prefer an open first two metres.
	var window := PhysicsShapeQueryParameters3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(2.88, 1.46, 1.75)
	window.shape = box
	window.collision_mask = mask
	var choices := [-.66, -.78, -.47, -.29] if _water else [.23, -.04, -.29, -.52]
	# Give a high outcrop room above the pilot's head, especially when
	# the pilot stops on the downhill side of the station.
	var rise := _feature.y - feet.y
	var range_m := 3.42 if _water else 4.39 + 1.08 * maxf(.0, rise - .25)
	var lift := 1.89 if _water else 2.24 + .39*rise
	var best := -1
	var fallback := Vector3.ZERO
	for side: float in [1., -1.]:
		for x: float in choices:
			var back := tangent * (side * sqrt(1. - x*x)) + across * x
			_arm = feet - _pivot + back * range_m + Vector3.UP * lift
			# Never switch sides half way through. Prefer the whole path
			# that clears rock at both ends, then the preferred composition.
			var quality := _review(room, space, query, window, mask)
			if quality == 4:
				return
			if quality > best:
				best = quality
				fallback = _arm
	_arm = fallback


func pose(u: float) -> Transform3D:
	var t := smoothstep(0., 1., u)
	var eye := _pivot + _arm.rotated(Vector3.UP, _turn * (t - .5))
	eye.y += (.22 if _water else -.15) * (t - .5)
	# Bisect sight lines rather than distances. The pilot is still in
	# the frame when the spray is on the opposite side of a wide lake.
	var portrait := (feet + Vector3.UP * .94 - eye).normalized()
	var detail := (_focus - eye).normalized()
	var view := portrait.lerp(detail, .48 + .06*t)
	return Transform3D(Basis.looking_at(view, Vector3.UP), eye)


func _visible(room: Node3D, space: PhysicsDirectSpaceState3D, from: Vector3,
		to: Vector3, mask: int, margin: float) -> bool:
	var ray := PhysicsRayQueryParameters3D.create(room.to_global(from), room.to_global(to), mask)
	var hit := space.intersect_ray(ray)
	return hit.is_empty() or hit.position.distance_to(ray.to) < margin


func _review(room: Node3D, space: PhysicsDirectSpaceState3D, query: PhysicsShapeQueryParameters3D,
		window: PhysicsShapeQueryParameters3D, mask: int) -> int:
	var quality := 4
	# These times split the eased angle into roughly equal quarters.
	# The inflated probe spans the gaps around the near plane.
	for t: float in [0., 1./3., .5, 2./3., 1.]:
		var shot := pose(t)
		var eye := shot.origin
		var bed: float = room.ground_at(Vector2(eye.x, eye.z))
		if not is_finite(bed) or eye.y < bed + .59:
			return 0
		if space:
			query.transform = room.global_transform * shot
			if not space.intersect_shape(query, 1).is_empty():
				return 0
			if not _visible(room, space, eye, feet + Vector3.UP*.84, mask, .055):
				return 0
			window.transform = query.transform.translated_local(Vector3.FORWARD * 1.14)
			if not space.intersect_shape(window, 1).is_empty():
				quality = mini(quality, 2)
			var contact := _feature + Vector3.UP * (.43 if _water else 1.38)
			if not _visible(room, space, eye, contact, mask, .26 if _water else 1.52):
				quality = 1
		var inverse := shot.affine_inverse()
		var top := _feature + Vector3.UP * (3.38 if _water else 3.02)
		for p: Vector3 in [feet, feet + Vector3.UP*1.42, _feature, top]:
			var v := inverse * p
			if absf(v.x) > -v.z*.76 or absf(v.y) > -v.z*.468:
				quality = mini(quality, 3)
	return quality
