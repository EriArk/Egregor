# SPDX-License-Identifier: GPL-3.0-or-later
extends RefCounted
## Bound by Nearshore Day. Home owns routing, Walker owns input, and Day
## alone publishes measured results to the current authenticated profile.
const Track = preload("traverse.gd")
const Evidence = preload("evidence.gd")
const Outfit = preload("outfit.gd")
const Example = preload("example.gd")
const Markers = preload("markers.gd")
const Coach = preload("coach.gd")
const Traits = preload("../pilot_traits/effects.gd")
const Plan = Track.Plan
const P = Plan.POINTS
const Site = Plan.Site
const Lessons = Evidence.Where
const PROOF := {
	"equip":"suit_worn", "power":"charge_checked", "tool":"tool_drawn",
	"jump":"lifted", "dash":"dashed", "grapple":"anchor_tension",
	"boots":"boots_locked", "invert":"reverse_support", "glide":"jet_flight",
	"touchdown":"pad_contact", "return_pad":"start_contact"
}
var track := Track.new()
var evidence := Evidence.new()
var outfit := Outfit.new()
var example := Example.new()
var marks := Markers.new()
var coach := Coach.new()
var _day: WeakRef
var _pilot
var _owner := ""
var _h
var _w
var _isle
var _place := ""
var _record := false
var _declined := false
var _replay := false
var _repeated := {}
var _moves: Array[String] = []
var _chosen := ""
var _pending := {}
var _action := ""
var _drawn := ""
var _where_drawn := ""
var _loan
var _ticket := -1
var _prior := 0
var _meter := -1
var _boots_done := false
var _inverted := false
var _taut := false
var _release_roll := 0.
var _pivot_home := Vector3.ZERO
var _eye_delta := Vector3.ZERO
var _reduced := false
var _pointing := false
var _goal := ""
var _safe_exit := false
var _fit_attempt := 0


func _init() -> void:
	# The ledger also accepts voluntary actions. Only the four itinerary
	# rows guide the walker, including when Tavi starts a fresh practice.
	for row: Dictionary in Lessons.GOALS.values():
		if row.chapter == "suit":
			for id: String in row.facts:
				_moves.append(id)


func bind(day) -> void:
	detach()
	_day = weakref(day)
	_pilot = day.pilot
	_owner = _pilot.actor
	_h = day.h
	_w = _h.walker
	_w.equipment.equipped_changed.connect(_selected)


func detach() -> void:
	if is_instance_valid(_w) and is_instance_valid(_w.equipment) \
			and _w.equipment.equipped_changed.is_connected(_selected):
		_w.equipment.equipped_changed.disconnect(_selected)
	_clear(false)
	_isle = null
	_pilot = null
	_owner = ""
	_day = null
	_w = null
	_h = null
	_declined = false
	_place = ""
	track = Track.new()


func _owned() -> bool:
	if not _day or not is_instance_valid(_h) or not is_instance_valid(_w) or _h.walker != _w:
		return false
	var day = _day.get_ref()
	return day and _pilot and day.pilot == _pilot and _h.store.pilot == _pilot \
			and _pilot.actor == _owner and _h.profile == _pilot.profile \
			and _w.avatar_owner in ["",_pilot.profile] and day.ready()


func _ashore() -> bool:
	if not is_instance_valid(_h) or not _h.outside or _h.closing or not _day:
		return false
	var day = _day.get_ref()
	return day and day.ashore() and not day.opening.busy() and _owned() and _pilot.course.completed("rise")


func _free() -> bool:
	return _h._free_look() and not _h.speech.visible and not _h.menu.visible \
			and not _h.quick.visible and not _h.comms.visible and not _h.companion.panel.visible \
			and not _h.editing and not _h.riding and not _h.foot.wheel and not _w.gear_open \
			and not _h.crew.panel.visible and not _h.crew.seat and not _h.contact_ring.visible \
			and not _h.lift_passage.active and not _h.bay.active and not _h.fighter.active and not _h.eva.active \
			and not (_h.flight.market and _h.flight.market.modal) and not (_h.market_sheet and _h.market_sheet.visible) \
			and not _w.transfer.active and not _w.helm_transfer.active and not _w.seated \
			and _w.can_explore() and _w.vitals.health > 0.


func _locate(p: Vector3) -> String:
	if not p.is_finite():
		return ""
	var cut: AABB = Plan.BOUNDS.court
	if p.x >= cut.position.x and p.x <= cut.end.x and p.z >= cut.position.z and p.z <= cut.end.z:
		if p.y >= cut.position.y-.55 and (p.y <= cut.end.y+4. or _place == "court"):
			return "court"
	for place: String in ["academy","lab","dorm","quay"]:
		var d := p-Site.at(place)
		if absf(d.y) < 3.3 and absf(d.x) <= 4.45 and absf(d.z) <= 4.45:
			return place
	return ""


func _clear(local: bool) -> void:
	if is_instance_valid(_w):
		if track.valid() and (local or (track.locked and _locate(track.feet()) == "court")):
			_release()
		elif track.locked:
			# The exit owner may already have placed us on another deck.
			# Never move that body relative to an evicted island.
			_w.global_basis = Basis.IDENTITY
			_w.up_direction = Vector3.UP
			_w.equipment.finish_switch()
		elif track.hooked:
			_w.equipment.finish_switch()
	track.locked = false
	track.unhook()
	_neutral_lens()
	_end_loan()
	outfit.remove()
	marks.erase()
	example.clear()
	coach.reset()
	evidence.reset()
	_pending.clear()
	_action = ""
	_drawn = ""
	_meter = -1
	_record = false
	_repeated.clear()
	_replay = false
	_chosen = ""
	_goal = ""
	_pointing = false
	_safe_exit = false
	_fit_attempt = 0


func leave() -> void:
	# A refusal high on the bend must not turn into fall damage. Keep
	# protection only until that descent ends, without recording a step.
	var falling: bool = _place == "court" and track.valid() and (guided() or not _w.is_on_floor())
	_clear(true)
	_safe_exit = falling and track.valid() and track.feet().y > P.start.y+.3
	_declined = true


func guided() -> bool:
	return track.hooked or track.locked


func quiet() -> bool:
	return _declined and _place in ["court","academy"]


func eye_delta() -> Vector3:
	return _eye_delta


func coaching() -> bool:
	return _place in ["court","academy"] and not _declined and (guided() or _replay or not _goal.is_empty() \
			or not example.id.is_empty() or coach.has_notice() or not _pending.is_empty())


func choices() -> Array:
	return [
		{"id":"practice","title":Coach.text("I'll try it")},
		{"id":"show","title":Coach.text("Show me how")},
		{"id":"leave","title":Coach.text("Take a break")}
	]


func answer(answer_id: String) -> void:
	if not _ashore() or _place != "court":
		return
	match answer_id:
		"leave":
			leave()
		"practice","show":
			_declined = false
			_safe_exit = false
			_restart()
			_chosen = ""
			if answer_id == "show":
				demonstrate()
			else:
				example.clear()


func _finished() -> bool:
	return _pilot.course.chapter_done("suit")


func _restart() -> void:
	_replay = _finished()
	_repeated.clear()
	if _replay and outfit.wearing(_w):
		_repeated["equip"] = true


func _done(key: String) -> bool:
	return _repeated.has(key) if _replay else _pilot.course.completed(key)


func _wanted() -> String:
	if not _chosen.is_empty():
		return _chosen
	for key: String in _moves:
		if not _done(key):
			return key
	return ""


func demonstrate(id := "") -> bool:
	if not _ashore() or not track.valid() or _place not in ["court","academy"] \
			or not (id.is_empty() or PROOF.has(id)):
		return false
	var goal: String = id if not id.is_empty() else _wanted()
	if goal.is_empty():
		goal = "jump" if _place == "court" and outfit.wearing(_w) else "equip"
	if _place == "academy" and goal not in ["equip","power","tool"]:
		return false
	_declined = false
	if not _replay and _finished():
		_restart()
	_chosen = goal
	coach.reset()
	example.begin(_isle,_w,goal,_place == "academy")
	return true


func _publish(key: String, at: String) -> bool:
	# Commit the personal hand with the optional observation. On a retry
	# never pull a stowed tool back out or select a loan as personal gear.
	var gear = _pilot.gear
	var previous := {}
	if key == "tool" and _place == at and not gear.in_range():
		var device: String = _w.equipment.instance_id
		var id := Outfit.personal(gear,device)
		if not id.is_empty() and gear.hand() != id and Outfit.presented(_h,device):
			previous = gear.snapshot()
			if not gear.choose(id):
				return false
	if _day.get_ref().note(key,at,PROOF[key]):
		return true
	if not previous.is_empty() and _pilot and _pilot == _h.store.pilot and _pilot.gear == gear:
		gear.restore(previous,_owner)
	return false


func _result(key: String, at: String) -> void:
	if _declined or not _ashore() or not Lessons.at(key,at) or _pending.has(key):
		return
	for prerequisite: String in Lessons.STEPS[key].needs:
		if not _pilot.course.completed(prerequisite) and not _pending.has(prerequisite):
			return
	if _replay:
		# A replay is local, including optional readings absent from an
		# eight-fact save. Never publish a second visit or change its anchor.
		if not _done(key) or key == _chosen:
			_accepted(key)
		return
	if not _pilot.course.completed(key):
		if not _pending.is_empty() or not _publish(key,at):
			# Only retry measured facts in this session, on explicit request.
			_pending[key] = at
			return
	elif key != _chosen:
		return
	_accepted(key)


func _accepted(key: String) -> void:
	var practice := _replay
	if _replay:
		_repeated[key] = true
	if key == _chosen or (not _chosen.is_empty() and key in _moves and _chosen not in _moves):
		_chosen = ""
		example.clear()
	if _replay and _wanted().is_empty():
		_replay = false
		_repeated.clear()
		evidence.reset()
	coach.success(key)
	if key == "touchdown" and not practice and _place == "court" and track.pad() == "landing" and _finished() \
			and _day.get_ref().chosen in ["","lab"] and not _pilot.route.has("cleared") \
			and _pilot.course.current().get("place","") == "lab":
		coach.notice("Down the ramp to the lab")
	if key == "tool" and _loan_active():
		coach.notice("Loan scanner · returned on exit")
	if _h.sound.enabled:
		_h.sound.cue("toggle",-14.,1.18)


func _retry() -> void:
	for key: String in _pending.keys():
		if not _ashore():
			return
		if not _pilot.course.completed(key) and not _publish(key,_pending[key]):
			return
		_pending.erase(key)
		_accepted(key)


func _selected(id: String) -> void:
	_drawn = ""
	if not _isle or _declined or not track.valid() or not _ashore() or id.is_empty():
		return
	if _goal.is_empty() or (_done("tool") and _chosen != "tool"):
		return
	var at := _locate(track.feet())
	# Fenlo's bench owns its scanner selection and transaction in the lab.
	if at in ["academy","court"] and id in ["ship-field-scanner","ship-field-rod"]:
		_drawn = id
		_where_drawn = at


func _loan_active() -> bool:
	if not _loan or not _pilot or _loan != _pilot.gear or _loan.session() != _ticket or not _loan.in_range():
		return false
	var held: Dictionary = _loan.current()
	return held.get("sku","") == "scanner" and held.source == "loan" and held.condition > 0


func _end_loan() -> void:
	if not _loan:
		return
	var mine: bool = _loan.session() == _ticket and _loan.in_range()
	if mine:
		_loan.end_range()
	# A profile refresh can have ended this loan already. Never end a new
	# range session or stow a different pilot's active tool.
	if is_instance_valid(_h) and _pilot and _h.store.pilot == _pilot and not _pilot.gear.in_range() \
			and _h.kit.slot == 1 and (mine or Outfit.personal(_pilot.gear,"ship-field-scanner").is_empty()):
		_h.kit.stow()
		if _prior > 1 and _h.kit.available() and (_prior != 2 \
				or not Outfit.personal(_pilot.gear,"ship-field-rod").is_empty()):
			_h.kit.select_slot(_prior)
	_loan = null
	_ticket = -1
	_prior = 0


func _tool() -> void:
	if not _h.kit.available():
		return
	var gear = _pilot.gear
	var id := ""
	for sku: String in ["ship-field-scanner","ship-field-rod"]:
		if not Outfit.personal(gear,sku).is_empty():
			id = sku
			break
	if id.is_empty():
		if not _loan_active():
			if gear.in_range() or not gear.begin_range(["scanner"]):
				coach.notice("Finish the other loan first")
				return
			_loan = gear
			_ticket = gear.session()
			_prior = _h.kit.slot
		id = "ship-field-scanner"
	_h.kit.select_slot(_h.kit.IDS.find(id))
	if _w.equipment.instance_id != id:
		_end_loan()
		coach.notice("Try the other tool")


func _instruments() -> void:
	if not _drawn.is_empty():
		if _place != _where_drawn or _drawn != _w.equipment.instance_id:
			_drawn = ""
		elif Outfit.presented(_h,_drawn):
			var gear = _pilot.gear
			var device := _drawn
			_drawn = ""
			if (_loan_active() and device == "ship-field-scanner") \
					or not Outfit.personal(gear,device).is_empty():
				_result("tool",_place)
			elif _place in ["court","academy"]:
				coach.notice("Try the other tool")
	if _meter >= 0 and Engine.get_process_frames() != _meter:
		_meter = -1
		if _place not in ["academy","court"] or not _w.is_on_floor():
			return
		var reading := Outfit.reading(_h)
		if reading.x < 0:
			coach.notice("Clear the visor and check again")
		else:
			_result("power",_place)
			coach.charge(reading)


func _fit() -> void:
	if not outfit.fit(_w,_pilot.card.uniform):
		coach.notice("Check the fit at the mirror")
		return
	_result("equip",_place)


func tick(dt: float) -> void:
	var isle = _day.get_ref().grounds() if _ashore() else null
	if isle != _isle or (isle and not track.valid()):
		_clear(false)
		_isle = isle
		_place = ""
		_declined = false
		track = Track.new()
		if isle:
			track.bind(isle,_w.motor)
	if not isle:
		return
	var p := track.feet()
	var at := _locate(p)
	if _place == "court" and p.is_finite() and p.y < P.start.y-.55 \
			and _over_court(p) and _free() and not _declined and (guided() or _replay or not _goal.is_empty()):
		_recover()
		return
	if _place != at:
		if _place == "court" or (_place == "academy" and at != "court"):
			_safe_exit = false
			_release()
			_end_loan()
			example.clear()
			marks.erase()
			_neutral_lens()
			coach.reset()
			_chosen = ""
			_declined = false
			_replay = false
			_repeated.clear()
		_action = ""
		_drawn = ""
		_meter = -1
		_place = at
		evidence.reset()
		_goal = ""
		_pointing = false
	if _place not in ["court","academy"]:
		# The path between the two fittings remains walkable in the suit.
		if not _campus(p):
			if is_instance_valid(outfit.visual) or not _pending.is_empty():
				_clear(true)
		return
	if _declined:
		return
	_reduced = float(_h.preferences.values.get("Effect intensity",100.)) <= 35.
	if not _free():
		_action = ""
		_meter = -1
		coach.cancel_pointer()
		marks.show_goal(isle.origin,"",false)
		return
	coach.advance(dt)
	_goal = _wanted()
	if not _goal.is_empty() and _pilot.course.completed("equip") and not _replay \
			and not is_instance_valid(outfit.visual) and is_instance_valid(_w.visual) \
			and _fit_attempt != _w.visual.get_instance_id():
		_fit_attempt = _w.visual.get_instance_id()
		if not outfit.fit(_w,_pilot.card.uniform):
			coach.notice("Check the fit at the mirror")
	if is_instance_valid(outfit.visual):
		if outfit.wearing(_w):
			if not _done("equip") and not _pending.has("equip"):
				_result("equip",_place)
			outfit.animate(_w,dt,track.hooked,_reduced)
		else:
			outfit.remove()
			_fit_attempt = 0
	if _loan and (_h.kit.slot != 1 or not _loan_active()):
		_end_loan()
	_instruments()
	if not example.id.is_empty():
		example.advance(dt,_reduced)
		if example.error:
			coach.notice("Clear the lane and try again")
	_goal = _wanted()
	if _place == "court":
		# Facing the winch after release should not revive its finished cue.
		_pointing = false
		if not _goal.is_empty() and not guided() and not evidence.approaching() and p.x < P.anchor.x \
				and (_goal == "grapple" or (_w.pitch > .08 and not _done("grapple"))) and outfit.wearing(_w):
			var look := _view()
			_pointing = track.sight(look.origin,-look.basis.z,true).is_finite()
		var target := Coach.target(_cue(),p,track.locked,track.hooked or _pointing,
				_w.is_on_floor() and not evidence.approaching())
		marks.show_goal(isle.origin,target,_pointing or track.locked or evidence.approaching())


func _cue() -> String:
	# A real early flight takes precedence over directions back to the runway.
	return "touchdown" if evidence.approaching() and not _done("touchdown") else _goal


func _campus(p: Vector3) -> bool:
	return p.is_finite() and p.x >= -5. and p.x <= 45. and p.z >= -3. and p.z <= 18. \
			and p.y >= P.start.y-1. and p.y <= Plan.BOUNDS.court.end.y+4.


func _over_court(p: Vector3) -> bool:
	var cut: AABB = Plan.BOUNDS.court
	return p.x >= cut.position.x and p.x <= cut.end.x and p.z >= cut.position.z and p.z <= cut.end.z


func _view() -> Transform3D:
	# Includes shoulder offsets in third person and the live first-person lens.
	return _w.camera.get_camera_transform()


func _context() -> String:
	if _place not in ["court","academy"] or _declined:
		return ""
	if track.hooked or track.locked:
		return "release"
	if not _pending.is_empty():
		# A failed jump or flight write must not hide the dash or landing.
		return "retry" if _w.is_on_floor() and not evidence.approaching() else ""
	if _goal.is_empty():
		return ""
	var p := track.feet()
	var boots: bool = _place == "court" and p.x >= Plan.CENTER.x-Plan.RUN-.1 \
			and p.x < Plan.CENTER.x+.1 and absf(p.z-P.boots.z) <= Track.LANE+.2 and p.y < P.boots.y+.3
	if _pointing and outfit.wearing(_w) and (_goal == "grapple" or _w.pitch > .08):
		return "grapple"
	if not _w.is_on_floor():
		return ""
	if _goal in ["power","tool"]:
		return _goal
	if not outfit.wearing(_w) or _goal == "equip":
		return "equip"
	if boots:
		return "boots"
	# The gold ring still serves as a voluntary instrument station.
	# Inspecting the gauge is never inferred from movement or HUD visibility.
	if _place == "court" and _goal in ["jump","dash"] and Plan.support(p,Vector3.UP) == "start":
		if not _done("power"):
			return "power"
		if not _done("tool"):
			return "tool"
	if _place == "court" and _goal == "grapple":
		return "grapple"
	return ""


func handle(event: InputEvent) -> bool:
	if not _isle or not track.valid() or _declined or not _free() or _w.pad_overlay \
			or _w.parkour.mode != "" or _w.require_neutral or _h.foot.ability_held:
		return false
	var mapped := event.is_action_pressed("field_interact")
	if not mapped and not (event is InputEventScreenTouch or event is InputEventScreenDrag \
			or event is InputEventMouseButton):
		return false
	var action := _context()
	if not mapped:
		if not coach.pointer(event,_h.training,action):
			return false
		if not coach.tapped:
			return true
	if action.is_empty() or not _ashore() or not _h._station().is_empty():
		return false
	# Wait for a physics step to validate surfaces. Multiple events between
	# two steps cannot accept a second action or leak through to FieldKit.
	if _action.is_empty():
		_action = action
	return true


func _apply(action: String) -> void:
	if action != _context() or not _h._station().is_empty():
		return
	if action in ["power","tool"] and _goal in ["jump","dash"] and track.pad() != "start":
		return
	match action:
		"retry":
			_retry()
		"equip":
			_fit()
		"power":
			_meter = Engine.get_process_frames()
		"tool":
			_tool()
		"boots":
			if track.engage():
				_boots_done = false
				_inverted = false
				_prepare()
			else:
				coach.notice("Stand tall on the blue strip")
		"grapple":
			var view := _view()
			if track.cast(view.origin,-view.basis.z):
				_taut = false
				_prepare()
			elif track.motor.crouched:
				coach.notice("Stand up to cast the hook")
			elif track.obstructed:
				coach.notice("Line blocked. Step sideways")
			elif not track.in_range() or Coach.target("grapple",track.feet(),false,false) == "start":
				coach.notice("Aim from the gold ring")
			else:
				coach.notice("Face the orange hub from the runway")


func hint(ribbon) -> bool:
	if not coaching() or not track.valid() or not _free() or _h.foot.visible:
		return false
	if _place == "academy" and _goal not in ["equip","power","tool"] \
			and not coach.has_notice() and _pending.is_empty():
		return false
	var action := _context()
	if not action.is_empty() and not _h._station().is_empty():
		action = "clear"
	return coach.show(ribbon,_h,_cue(),action,track.feet(),track.locked,track.hooked,
			_pointing,evidence.approaching(),example,_taut,not _done("dash"))


func _prepare() -> void:
	_neutral_lens()
	evidence.reset()
	_h.kit.cancel_use()
	_w.clear_gesture()
	_w.footing.reset()
	_w.wake.clear()
	_w.shadow.hide()
	_w.behavior.interrupt()
	_w.equipment.stow_for_traversal()


func _release() -> void:
	if not (track.hooked or track.locked):
		return
	var rotated := track.locked
	var eye: Vector3 = _w.pivot.global_position
	var view: Basis = _w.pivot.global_basis
	var facing: Vector3 = _w.visual.global_basis.z
	var free := track.release()
	_w.equipment.finish_switch()
	_w.footing.reset()
	_w.air_time = 0.
	marks.cable(_isle.origin,Vector3.ZERO,Vector3.INF)
	if rotated:
		var back := view.z.slide(Vector3.UP)
		if back.length_squared() > .0025:
			_w.yaw = atan2(back.x,back.z)
		_w.pitch = _w.look_pitch(asin(clampf(-view.z.y,-1.,1.)))
		if facing.slide(Vector3.UP).length_squared() > .0025:
			_w.visual.rotation.y = atan2(facing.x,facing.z)
		var base := Basis.from_euler(Vector3(_w.pitch,_w.yaw,0.))
		_release_roll = base.x.signed_angle_to(view.x,base.z) if not _reduced else 0.
		_w.pivot.rotation = Vector3(_w.pitch,_w.yaw,_release_roll)
		if free:
			_eye_delta = eye-_w.pivot.global_position
			_pivot_home = _w.pivot.position
			_w.pivot.position = _pivot_home+_eye_delta
	evidence.reset()
	if not free:
		_recover()
	elif _place == "court" and _wanted().is_empty():
		# The line or reverse face can be the pilot's last missing fact.
		# Keep the descent protected even after the itinerary moves on.
		_safe_exit = track.feet().y > P.start.y+.3


func _neutral_lens() -> void:
	if is_instance_valid(_w) and is_instance_valid(_w.pivot):
		if not _eye_delta.is_zero_approx():
			_w.pivot.position = _pivot_home
		if _release_roll != 0.:
			_w.pivot.rotation.z = 0.
	_eye_delta = Vector3.ZERO
	_release_roll = 0.


func _recover() -> void:
	track.release()
	_w.global_basis = Basis.IDENTITY
	_w.up_direction = Vector3.UP
	_neutral_lens()
	_w.pivot.rotation = Vector3(_w.pitch,_w.yaw,0.)
	_w.stop_maneuvers()
	_w.pad_jet = false
	_w.field_sprinting = false
	_w.require_neutral = true
	_w.sticks.clear_history()
	_h.kit.cancel_use()
	marks.cable(_isle.origin,Vector3.ZERO,Vector3.INF)
	_record = false
	_action = ""
	evidence.reset()
	_safe_exit = false
	var safe := track.safe_feet()
	if safe.is_finite():
		_w.global_position = safe
		_w.reset_physics_interpolation()
		if not _wanted().is_empty():
			coach.notice("Back on firm ground. Try again")
	else:
		# Do not hold the player in mid-air on a vanished floor by
		# resetting the motor over and over. Let Home's rescue run.
		if track.feet().y < P.start.y-.55:
			_place = ""
		coach.notice("Clear the lane and try again")


func _pose(dt: float) -> void:
	var m := track.motor
	var on_rail := track.locked
	_w.is_moving = m.surface_speed > .1
	var face := m.ground_velocity
	if track.hooked:
		face = track.shore.to_global(track.hook)-_w.global_position
		m.gait = "run" if m.actual_speed > m.run_threshold else "idle"
	var turn := Traits.inverse(_pilot.career,"settlement","gravity_time",dt) if on_rail else dt
	if is_instance_valid(_w.skeleton):
		_w.behavior.face(turn,face,not _w.is_moving)
	elif face.length_squared() > .01:
		var local: Vector3 = _w.global_basis.inverse()*face
		_w.visual.rotation.y = lerp_angle(_w.visual.rotation.y,atan2(local.x,local.z),1.-exp(-turn*14.))
	if is_instance_valid(_w.motion):
		# SDK footing casts world-Y rays. Do not reach for the runway
		# through the underside. The whole rig shares the capsule normal.
		_w.motion.advance(dt,m.surface_speed,true,false,on_rail or _w.is_on_floor(),m.gait,
				Vector2.DOWN,_w.velocity.dot(_w.up_direction))
		_w.behavior.advance(dt,_w.motion,m.surface_speed)
		if track.hooked:
			_w.behavior.carry("R",track.socket()+face.normalized()*.38,0.)
		_w.behavior.correctives.apply(dt)
	_w.equipment.stow_for_traversal()
	if _w.sight.active:
		_w.sight.hide()
	# Walker's ordinary recovery follows its motor pass. Preserve those
	# same pool rates during a guided pass, including an empty battery.
	_w.energy_delay = maxf(0.,_w.energy_delay-dt)
	_w.shield_delay = maxf(0.,_w.shield_delay-dt)
	if _w.energy_delay == 0.:
		_w.vitals.restore(&"energy",10.*dt)
	if _w.shield_delay == 0.:
		_w.vitals.restore(&"shield",5.*dt)
	if _w.vitals.mana < _w.vitals.max_mana:
		_w.vitals.restore(&"mana",Traits.value(_pilot.career,"magic","recovery",1.5)*dt)


func _guided(dt: float, direction: Vector3) -> bool:
	if track.locked:
		# Confirm that the *next* swept contact holds on this strip as
		# well. Activating a boot and immediately releasing is not proof.
		var planted := track.support == "boots"
		if not track.ride(dt,direction):
			_recover()
			return true
		if not _boots_done and planted and track.support == "boots":
			_boots_done = true
			_result("boots","court")
		if _boots_done and not _inverted and track.inverted():
			_inverted = true
			_result("invert","court")
	elif track.hooked:
		if not track.pull(dt,direction):
			_release()
			if not _taut:
				coach.notice("Keep the line clear")
			return true
		marks.cable(track.shore,track.shore.to_local(track.socket()),track.hook)
		if not _taut and track.tension > 0. and track.line_taken >= .46 \
				and track.lifted > .12 and not _w.is_on_floor():
			_taut = true
			_result("grapple","court")
	else:
		return false
	_pose(dt)
	return true


func before(dt: float, direction: Vector3, active: bool, request: StringName,
		jump: bool, drop: bool) -> bool:
	_record = false
	if not _isle or _declined or _place not in ["academy","court","quay"] or dt <= 0.:
		return false
	if not track.valid() or not _ashore():
		_clear(false)
		return false
	if not _eye_delta.is_zero_approx():
		_eye_delta = _eye_delta.move_toward(Vector3.ZERO,dt*3.6)
		_w.pivot.position = _pivot_home+_eye_delta
	if _release_roll != 0.:
		_release_roll = move_toward(_release_roll,0.,dt*7.5)
		_w.pivot.rotation.z = _release_roll
	if not active or not _free() or not _w.field_controls or _w.diving:
		_action = ""
		evidence.reset()
		return track.hooked or track.locked
	if not _action.is_empty():
		var action := _action
		_action = ""
		if action != "release":
			_apply(action)
		else:
			_release()
			return false
	if track.locked or track.hooked:
		if not outfit.wearing(_w) or jump or drop or request == &"jetpack":
			_release()
			return false
		return _guided(dt,direction)
	var homeward := _place == "court" and evidence.on_return() and not _done("return_pad")
	if _goal.is_empty() and not homeward and (_place != "quay" or (_done("jump") and _done("dash"))):
		return false
	evidence.begin(track,dt,_place,jump)
	_record = true
	return false


func after(impact: float) -> float:
	var observed := _record
	_record = false
	if (not observed and _place != "court") or not track.valid():
		return impact
	var feet := track.feet()
	var inside := _place == "court" and _over_court(feet)
	var training := inside and not _declined \
			and (not _goal.is_empty() or _replay or not _pending.is_empty() or _safe_exit)
	# Classify a fall before we publish any footprint, even if the
	# walker is waiting for a held button to be released after a pause.
	var hard: bool = _w.motor.landed and maxf(impact,_w.motor.landing_speed) > 10.
	if training and (feet.y < P.start.y-.55 or hard) and (observed or (_ashore() and _free())):
		_recover()
		return 0.
	if _safe_exit and _w.is_on_floor():
		_safe_exit = false
		if inside:
			impact = minf(impact,10.)
	if not observed:
		return impact
	if hard and inside:
		# A voluntary walk back is no longer a coached flight. A hard
		# impact must still break the measured trip to the start.
		evidence.reset()
		return impact
	var now := _locate(feet)
	var homeward := _done("touchdown") or _pending.has("touchdown")
	var events := evidence.finish(track,_w,now,homeward)
	for key: String in events:
		_result(key,now)
	if not training:
		return impact
	if not _w.is_on_floor() and not events.is_empty() and _wanted().is_empty():
		_safe_exit = true
	if _w.motor.landed:
		if evidence.problem in ["landing","glide"]:
			coach.notice("Aim for the high ring" if evidence.problem == "landing" else "Fly forward under thrust")
		# The catch mat cushions an actual touchdown. It never grants one.
		return minf(impact,10.)
	if evidence.problem == "dash":
		coach.notice("Dash in open air")
	return impact
