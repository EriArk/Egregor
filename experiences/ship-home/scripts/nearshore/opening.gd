# SPDX-License-Identifier: GPL-3.0-or-later
extends RefCounted
## Short, interruptible physical actions. The course accepts results from
## the owner after the action. Looking around or waiting never earns credit.
const Grounds = preload("grounds.gd")
const Site = Grounds.Site
enum { FREE, CHUTE, BENCH, RISE, EXAM }
var mode := FREE
var _age := 0.
var _skip := false
var _kind := ""
var _shot: Camera3D
var _lens: Camera3D
var _seated := Vector3.ZERO
var _posed := false
var glance := Vector2.ZERO

func look(amount: Vector2) -> void:
	glance = (glance + amount).clamp(Vector2(-1.55,-.7),Vector2(1.55,.7))

func busy() -> bool:
	return mode != FREE

func waiting() -> bool:
	return mode == BENCH

func skip() -> void:
	_skip = true

func _hold(h) -> void:
	var w = h.walker
	w.walking = false
	w.stationary = true
	w.velocity = Vector3.ZERO
	w.attend(null)
	h.prompts.clear_world()
	h.prompts.actions([])
	h.foot.reset()
	h.modifier = false
	_skip = false
	_age = 0.

func _camera(h) -> void:
	var w = h.walker
	if is_instance_valid(_shot):
		return
	_lens = w.get_viewport().get_camera_3d()
	if not is_instance_valid(_lens):
		_lens = w.camera
	_shot = Camera3D.new()
	_shot.name = "IntakeLens"
	_shot.top_level = true
	_shot.environment = _lens.environment
	_shot.attributes = _lens.attributes
	_shot.near = .043
	_shot.far = _lens.far
	w.add_child(_shot)
	_shot.cull_mask = _lens.cull_mask
	_shot.make_current()

func _return_view() -> void:
	if is_instance_valid(_shot):
		if _shot.current and is_instance_valid(_lens) and _lens.is_inside_tree():
			_lens.make_current()
		_shot.queue_free()
	_shot = null
	_lens = null

func _look(w, toward: Vector3) -> void:
	w.yaw = atan2(-toward.x,-toward.z)
	w.pitch = -.17
	w.pivot.rotation = Vector3(w.pitch,w.yaw,0.)
	w.visual.rotation.y = w.yaw+PI

func arrive(h, isle: Grounds, pilot) -> void:
	var w = h.walker
	w.velocity = Vector3.ZERO
	w.require_neutral = true
	h.wait_neutral = true
	w.stop_maneuvers()
	var at: String = pilot.anchor
	var foot: Vector3 = isle.portal.landing
	if pilot.course.completed("rise"):
		if Site.BUILDINGS.has(at) or Site.OUTDOORS.has(at):
			foot = Site.stop(at)
		w.global_position = isle.origin.to_global(foot + Vector3.UP*.09)
		var direction := isle.trail.staff(at)-foot if isle.trail.stops.has(at) else Vector3.BACK
		if at == "portal":
			direction = Vector3(-1.,0.,.32)
		_look(w,direction)
		w.reset_physics_interpolation()
		return
	_hold(h)
	_look(w,Vector3(.32,0.,1.))
	mode = BENCH if pilot.course.completed("fall") else CHUTE
	_posed = false
	w.global_position = isle.origin.to_global(foot if waiting() else isle.portal.release)
	w.reset_physics_interpolation()
	# Defer the lens and sound until the launch cover has released the scene.

func _sit(h) -> void:
	var w = h.walker
	_seated = Vector3.ZERO
	if is_instance_valid(w.skeleton) and is_instance_valid(w.motion):
		w.motion.pose_at_rest("Sitting_Idle")
		if w.pose.bones.has("pelvis"):
			var hip: Vector3 = w.skeleton.to_global(w.pose.point(w.pose.bones["pelvis"]))
			_seated.y = clampf(w.global_position.y+.125-hip.y,-.59,0.)
			w.visual.position = _seated
	_posed = true

func _portrait(h, isle: Grounds, fall: float) -> void:
	var eye: Vector3 = isle.portal.landing + Vector3(3.60,1.44,4.50)
	var focus: Vector3 = isle.portal.landing + Vector3(.53,.94,-.50)
	_shot.fov = 43.5
	if mode == CHUTE:
		focus += Vector3(-.31,.42,-.68)*(1.-fall)
		eye += Vector3(.18,.26,.30)*(1.-fall)
	# Frame the whole seated figure above the lower third as the pilot lands.
	focus.y -= .60 * smoothstep(.24,1.,fall)
	if mode == BENCH or mode == RISE:
		eye = isle.portal.landing + (eye-isle.portal.landing).rotated(Vector3.UP,-glance.x)
		eye.y += glance.y
		focus.y += .4*glance.y
	_shot.global_position = isle.origin.to_global(eye)
	_shot.look_at(isle.origin.to_global(focus))
	h.walker.visual.visible = true

func stand(h) -> void:
	if not waiting():
		return
	_hold(h)
	mode = RISE
	if is_instance_valid(h.walker.motion):
		h.walker.motion.pose_at_rest()

func examine(h, isle: Grounds, kind: String) -> bool:
	if busy() or not isle:
		return false
	var w = h.walker
	if is_instance_valid(w.motion):
		w.motion.pose_at_rest()
	if not isle.med.begin(kind,w.visual,w.skeleton):
		return false
	_hold(h)
	_kind = kind
	mode = EXAM
	_camera(h)
	return true

func step(h, isle: Grounds, dt: float) -> String:
	var w = h.walker
	if mode == FREE:
		return ""
	if mode == EXAM:
		var frame := isle.reading
		if frame.is_empty():
			leave(h,isle)
			return ""
		_shot.global_transform = isle.origin.global_transform * frame.camera
		_shot.fov = frame.fov
		if _age == 0.:
			_shot.reset_physics_interpolation()
		_age += dt
		w.visual.visible = true
		h.sound.quay.treatment(_kind,frame,w.visual.global_position)
		if frame.done or _skip:
			var result := "stable" if _kind == "stabilize" else "treated"
			leave(h,isle)
			return result
		return ""
	var initial := not is_instance_valid(_shot)
	if initial:
		_camera(h)
		if not _posed:
			_sit(h)
		if mode == CHUTE:
			isle.gate.pulse()
			h.sound.quay.cue("gate",isle.origin.to_global(isle.portal.center))
			h.sound.quay.cue("matter",w.global_position)
	_age += dt
	if mode == CHUTE:
		var u := 1. if _skip else clampf(_age / Grounds.Arrival.FALL_SECONDS,0.,1.)
		var mat: Vector3 = isle.portal.landing
		var release: Vector3 = isle.portal.release
		w.global_position = isle.origin.to_global(release.lerp(mat,u)+Vector3.UP*1.32*u*(1.-u))
		_portrait(h,isle,u)
		if initial:
			_shot.reset_physics_interpolation()
		if u >= 1.:
			isle.gate.touchdown()
			h.sound.quay.cue("mat",w.global_position)
			mode = BENCH
			_age = 0.
			_skip = false
			return "landed"
	elif mode == BENCH:
		if not h.speech.visible and not h.paused:
			look(Input.get_vector("look_left","look_right","look_up","look_down",.2) * dt * 1.92)
		_portrait(h,isle,1.)
		if initial:
			_shot.reset_physics_interpolation()
	elif mode == RISE:
		glance = glance.move_toward(Vector2.ZERO,dt*6.)
		var t := 1. if _skip else smoothstep(0.,.36,_age)
		w.visual.position = _seated.lerp(Vector3.ZERO,t)
		_portrait(h,isle,1.)
		if t >= 1.:
			leave(h,isle)
			_look(w,Vector3(-1.,0.,.32))
			return "stood"
	return ""

func leave(h, isle: Grounds) -> void:
	_return_view()
	if not busy():
		return
	var w = h.walker
	if mode == EXAM:
		if isle:
			isle.med.release()
		h.sound.quay.treatment(_kind,{},w.global_position)
	else:
		w.visual.position = Vector3.ZERO
	if is_instance_valid(w.motion):
		w.motion.pose_at_rest()
	w.stationary = false
	w.require_neutral = true
	w.velocity = Vector3.ZERO
	w.walking = not h.paused and not h.transit_locked
	h.wait_neutral = true
	mode = FREE
	glance = Vector2.ZERO
	_posed = false
	_skip = false
	_kind = ""
