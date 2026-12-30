# SPDX-License-Identifier: GPL-3.0-or-later
extends RefCounted
## Short, interruptible physical actions. The course accepts results from
## the owner after the action. Looking around or waiting never earns credit.
const Grounds = preload("grounds.gd")
const Site = Grounds.Site
const Recovery = preload("body_wait.gd")
enum { FREE, CHUTE, BENCH, RISE, EXAM, WATCH, EDIT }
var roll := preload("first_light.gd").new()
var _retry := 0.
var mode := FREE
var _age := 0.
var _skip := false
var _kind := ""
var _patient := 0
var _room := 0
var _shot: Camera3D
var _lens: Camera3D
var _seated := Vector3.ZERO
var _posed := false
var showing_desk := false
var _shoulder := 0.
var glance := Vector2.ZERO

func look(amount: Vector2) -> void:
	glance = (glance + amount).clamp(Vector2(-1.55,-.7),Vector2(1.55,.7))

func busy() -> bool:
	return mode != FREE

func waiting() -> bool:
	return mode == BENCH

func previewing() -> bool:
	return mode == WATCH or mode == EDIT


func fitting() -> bool:
	return mode == EDIT


func rewind() -> void:
	if mode == EDIT:
		mode = WATCH
		_skip = false
		_retry = 0.


func chosen(h, isle: Grounds) -> void:
	if mode != EDIT or not isle or not h.day.ready() or h.day.pilot.needs_look():
		return
	# The editor and its copied skeleton are still on screen. Prepare the
	# real actor and landing camera before handing the viewport back.
	mode = CHUTE
	_hold(h)
	_look(h.walker,Vector3(.32,0.,1.))
	h.walker.global_position = isle.origin.to_global(isle.portal.release)
	h.walker.reset_physics_interpolation()
	h.walker.before_arrival = false
	roll.arrival(h)
	_camera(h)
	_sit(h)
	_portrait(h,isle,0.)
	_shot.reset_physics_interpolation()


func _watch(h, isle: Grounds, dt: float) -> void:
	# No avatar, camera or course work until the scene is fully bound.
	if not h.day.ready() or not h.arrival_identity_resolved or h.paused:
		return
	if not h.day.pilot.needs_look():
		mode = EDIT
		chosen(h,isle)
		return
	if mode == WATCH:
		if not roll.watch and not roll.intro(h,isle):
			mode = EDIT
		elif not _skip and not roll.tick(h,dt):
			return
		mode = EDIT
		_skip = false
		roll.book(h)
	if mode == EDIT and h.day.desk.kind.is_empty():
		_retry = maxf(0.,_retry-dt)
		if _retry > 0.: return
		if not is_instance_valid(roll.keys):
			roll.book(h)
		if not h.day.desk.open("appearance"):
			_retry = 1.
			# Keep a usable scene if the model is being replaced. No
			# registration, fall or false acceptance of a default look.
			h.game_hud.show()
			h.notify(preload("../academy_day/intake.gd").t("Loading your character. The fitting room will reopen on its own."))


func examining() -> bool:
	return mode == EXAM and _kind == "stabilize"

func skip() -> void:
	# A medical reading has to finish. Fast forward remains available for
	# previously committed procedures and the portal arrival.
	if not examining():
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

func arrive(h, isle: Grounds, pilot, recovery := "") -> void:
	var w = h.walker
	w.velocity = Vector3.ZERO
	w.require_neutral = true
	h.wait_neutral = true
	w.stop_maneuvers()
	w.before_arrival = false
	var at: String = pilot.anchor if recovery.is_empty() else recovery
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
	if mode == CHUTE and pilot.needs_look():
		mode = WATCH if pilot.card.draft.is_empty() else EDIT
		w.before_arrival = true
		_retry = 0.
		if is_instance_valid(w.visual):
			w.visual.hide()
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
	# Reveal the seated pair from the open side of the mat. The speaker
	# faces the pilot. The earlier view from the cart hid his face.
	var mat: Vector3 = isle.portal.landing
	var pair := smoothstep(.2,1.,fall)
	var standing := smoothstep(0.,.52,_age) if mode == RISE else 0.
	var together := mat + Vector3(-.97,1.0,2.08)
	var between := mat + Vector3(.61,.34,.27)
	# When Ves indicates reception, see past his arm to its actual east
	# doors. The striped market canopy is on the opposite side of the gate.
	var entry: Vector3 = Site.frame("reception") * Vector3(4.75,.91,0.)
	var rail := mat + Vector3(2.59,1.27,2.57)
	eye = eye.lerp(together.lerp(rail,_shoulder),pair)
	focus = focus.lerp(between.lerp(mat.lerp(entry,.62),_shoulder),pair)
	eye.y += standing*.48
	focus.y += standing*.55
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
	if busy() or not isle or (kind == "stabilize" and not h.day.can_examine(isle)):
		return false
	var w = h.walker
	if is_instance_valid(w.motion):
		w.motion.pose_at_rest()
	if not isle.med.begin(kind,w.visual,w.skeleton):
		return false
	_hold(h)
	if kind == "stabilize":
		_patient = h.day.pilot.get_instance_id()
		_room = isle.get_instance_id()
	_kind = kind
	mode = EXAM
	_camera(h)
	return true

func step(h, isle: Grounds, dt: float) -> String:
	var w = h.walker
	if mode == FREE:
		return ""
	if Recovery.missing(h):
		Recovery.show(h)
		return ""
	if previewing():
		_watch(h,isle,dt)
		return ""
	if mode == CHUTE:
		if not h.arrival_identity_resolved: return ""
		if not is_instance_valid(roll.keys): roll.arrival(h)
		if roll.moving(h,dt): _skip = true
	if mode == EXAM:
		var frame := isle.reading
		if examining() and (frame.is_empty() or isle.get_instance_id() != _room \
				or not h.day.can_examine(isle) or h.day.pilot.get_instance_id() != _patient):
			leave(h,isle)
			return "interrupted"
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
		if frame.done or (_skip and not examining()):
			var result := "stable" if _kind == "stabilize" else "treated"
			leave(h,isle)
			return result
		return ""
	var initial := not is_instance_valid(_shot)
	if initial:
		_camera(h)
		if not _posed:
			_sit(h)
	# The editor can set up the camera while Start still has the pause.
	# Play the gate exactly on the first running frame, also on resume.
	if mode == CHUTE and _age == 0.:
		if h.paused or dt <= 0.: return ""
		isle.gate.pulse()
		if not _skip:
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
			roll.finish(h)
			isle.gate.touchdown()
			h.sound.quay.cue("mat",w.global_position)
			mode = BENCH
			_age = 0.
			_skip = false
			return "landed"
	elif mode == BENCH:
		var indicate: bool = showing_desk and (not h.speech.visible or h.speech.page.last())
		var still: bool = float(h.preferences.values.get("Effect intensity",100.)) <= 35.
		var goal := 1. if indicate else 0.
		_shoulder = goal if still else move_toward(_shoulder,goal,dt*1.45)
		if not h.speech.visible and not h.paused:
			look(Input.get_vector("look_left","look_right","look_up","look_down",.2) * dt * 1.92)
		_portrait(h,isle,1.)
		if initial:
			_shot.reset_physics_interpolation()
	elif mode == RISE:
		glance = glance.move_toward(Vector2.ZERO,dt*6.)
		var t := 1. if _skip else smoothstep(0.,.52,_age)
		w.visual.position = _seated.lerp(Vector3.ZERO,t)
		_portrait(h,isle,1.)
		if t >= 1.:
			leave(h,isle)
			_look(w,Site.at("reception")-isle.portal.landing)
			return "stood"
	return ""

func leave(h, isle: Grounds) -> void:
	roll.finish(h)
	h.walker.before_arrival = false
	if previewing() and is_instance_valid(h.walker.visual):
		h.walker.visual.show()
	_return_view()
	if not busy():
		return
	var w = h.walker
	if mode == EXAM:
		if isle:
			isle.med.release()
		_patient = 0
		_room = 0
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
	showing_desk = false
	_shoulder = 0.
	_posed = false
	_skip = false
	_kind = ""
