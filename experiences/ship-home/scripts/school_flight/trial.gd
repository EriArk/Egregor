# SPDX-License-Identifier: GPL-3.0-or-later
extends RefCounted
## Observe the real helm and enforce the yard route before a shift is paid.
## Nothing here advances a separate lesson clock or survives a session.
const Route = preload("route.gd")
const Guide = preload("guidance.gd")
const Course = preload("../academy_day/course.gd")
const Plan = Course.Plan
const Deck = preload("../school_deck/inspection.gd")
const ASSIST := {"manual": "manual_selected", "assisted": "aid_selected", "auto": "auto_selected"}
const LOCK := {"manual": "dock_locked", "assisted": "assisted_lock", "auto": "auto_lock"}

signal accepted(event_id: String)
signal save_failed(event_id: String)

# Enable only where the normal helm action calls operate() before opening
# Landing. Other hosts keep the existing Atlas and landing selector bindings.
var direct_controls := false
var _ship
var _pilot
var _flight
var _actor := ""
var _serial := ""
var _paused := false
var _writing := false
var _pending := {}
var _base: Course
var _preview: Course
var _resume := {}
var _course := -1
var _plotted_after_brake := false
var _paid := -1
var _locked := ""
var _inherited := false
var _sampling := false
var _frame := {}
var _drive := false
var _braking := false
var _manual := false
var _trimmed := false
var _powered := false
var _translated := false


func enter(ship, serial: String) -> bool:
	if _writing:
		return false
	if _ship == ship and not serial.is_empty() and serial == _serial and _owns_helm() and _matching_plate():
		return true
	if _pilot:
		leave()
	if not is_instance_valid(ship) or not ship.store.pilot or serial.is_empty():
		_resume.clear()
		return false
	_ship = ship
	_flight = ship.flight
	_pilot = ship.store.pilot
	_actor = _pilot.actor
	_serial = serial
	if not _owns_helm() or not _matching_plate():
		_reset()
		return false
	# Do not sign the previous helm's departure, charge, crossing or final.
	_inherited = _manoeuvring()
	if _resume.get("owner") == _binding():
		_pending = _resume.pending
		_revalidate()
		if Route.selected(_flight) == _resume.course:
			_course = _resume.course
			_plotted_after_brake = _resume.after_brake
		if _inherited and _resume.manoeuvre == _manoeuvre():
			_inherited = false
			_paid = _resume.paid
	_resume.clear()
	_flight.avionics.course_set.connect(_plotted)
	return true


func _manoeuvring() -> bool:
	return _flight.mode in [_flight.Mode.LANDING, _flight.Mode.DEPARTING] \
		or _flight.avionics.charge > 0.0 or _flight.avionics.transit > 0.0


func _owns_ship() -> bool:
	if not is_instance_valid(_ship) or not is_instance_valid(_flight) or not _pilot:
		return false
	var store = _ship.store
	if _ship.flight != _flight or store.pilot != _pilot or not store.writable \
			or not _ship.cabin_ready or _ship.closing or _ship.transit_locked or _ship.crew.seat != 0 \
			or store.shore_berth >= 0 or not store.recall.is_empty() \
			or _ship.profile != _pilot.profile or store.owner != _ship.profile \
			or _pilot.actor != _actor or not _pilot.world or _pilot.world != _flight.avionics.world \
			or store.model != _flight.Fleet.HOME or _flight.hull_type != store.model \
			or _ship.crew.bridge.guest or _flight.remote_helm or _ship.outside \
			or _ship.day.pilot != _pilot or _ship.art.trim.industrial \
			or _ship.fighter.active or _ship.eva.active:
		return false
	var passage: Dictionary = _pilot.world.passage
	if _pilot.world.Line.travelling(passage) or passage.get("phase") in ["visiting", "transfer"]:
		return false
	var feed = _ship.computer.captain_freight
	if feed.has_flight and (feed.transit.following or feed.transit.control == "remote"):
		return false
	return not _pilot.course.graduated and _pilot.course.completed("helm") and _pilot.active()


func _owns_helm() -> bool:
	return _owns_ship() and _ship.walker.seated and not _ship.walker.helm_transfer.active \
		and _ship.walker.position.is_equal_approx(_ship.walker.PILOT_ORIGIN)


func _matching_plate() -> bool:
	# The fitted plate is independent of both the supplied serial and the
	# course. Never refresh it from the order in the middle of a check.
	var plate = _ship.day.deck.fit.number
	return is_instance_valid(plate) and plate.text == _serial and Deck.order_matches(_pilot, _serial)


func _binding() -> Array:
	return [_ship.get_instance_id(), _flight.get_instance_id(), _pilot.get_instance_id(),
		_pilot.world.get_instance_id(), _ship.day.deck.fit.number.get_instance_id(), _actor, _serial]


func _manoeuvre() -> Array:
	var a = _flight.avionics
	return [_flight.mode, _flight.berth, _flight.destination, a.sector, a.route,
		a.charge > 0.0, a.transit > 0.0, _flight.landing.site, _flight.landing.method]


func _watching() -> bool:
	if _paused or _writing or not _owns_helm() or _ship.paused or _ship.suspended_for_focus:
		return false
	var plate = _ship.day.deck.fit.number
	return is_instance_valid(plate) and plate.text == _serial and _flight.expedition.pending < 0


func active() -> bool:
	if not _watching():
		return false
	# Day also consults active() from the physical launch interlock. A stop
	# for service or a missed final still needs a departure. A real lock
	# at the yard (even one awaiting a save retry) only needs Brin.
	if _flight.mode == _flight.Mode.BERTH:
		return _matching_plate() and _flight.berth == _ship.store.berth \
			and Route.allowed_leg(_flight, _progress()) \
			and (_flight.berth != Route.BERTH or (Route.at_yard(_flight) and not _observed("dock")))
	return true


func pause(value: bool) -> void:
	_paused = value
	_sampling = false
	_trimmed = false
	_powered = false
	_locked = ""


func leave() -> void:
	# Home calls this for a normal stand, a reversed seat transfer, a
	# profile switch and a remote takeover. Keep no live pilot references.
	# Only the same still-bound installation can resume the exact leg.
	var saved := {}
	if not _writing and _owns_ship() and _matching_plate():
		# An autopilot continues to fly while the pilot walks the deck.
		# Check a newly chosen route even if it has not begun charging.
		_guard_shift()
		saved = {"owner": _binding(), "pending": _pending, "course": _course,
			"after_brake": _plotted_after_brake, "paid": _paid,
			"manoeuvre": _manoeuvre() if not _inherited and _manoeuvring() else []}
	_reset()
	_resume = saved


func _reset() -> void:
	if is_instance_valid(_flight) and _flight.avionics.course_set.is_connected(_plotted):
		_flight.avionics.course_set.disconnect(_plotted)
	_ship = null
	_flight = null
	_pilot = null
	_actor = ""
	_serial = ""
	_pending = {}
	_base = null
	_preview = null
	_resume.clear()
	_frame.clear()
	_course = -1
	_plotted_after_brake = false
	_paid = -1
	_inherited = false
	pause(false)


# Use the real course rules for a failed write and its immediate successors.
# A historical, recorded result may become active when its gap closes. It
# must never become another witness or a permanently failing queue entry.
func _revalidate() -> void:
	_base = null
	_preview = null
	if _pending.is_empty():
		return
	var draft := Course.new()
	if not draft.restore(_pilot.course.snapshot(), _actor):
		_pending.clear()
		return
	for id: String in _pending.keys():
		if not Plan.STEPS.has(id) or Plan.STEPS[id].chapter != "pilot" \
				or not _pending[id] is Dictionary or not draft.record(id, _pending[id]):
			_pending.erase(id)
	if not _pending.is_empty():
		_base = _pilot.course
		_preview = draft


func _progress() -> Course:
	if not _pending.is_empty() and _base != _pilot.course:
		_revalidate()
	return _preview if _preview else _pilot.course


func _observed(id: String) -> bool:
	return _progress().completed(id)


func _witness(id: String, proof: String, place := "flight") -> void:
	if not _pilot or _writing or not Plan.STEPS.has(id) or Plan.STEPS[id].chapter != "pilot":
		return
	var day := _progress()
	if day.recorded(id) or not day.available(id) or not Plan.at(id, place) or not Plan.accepts(id, proof) \
			or not _watching() or not _matching_plate():
		return
	var detail := {"actor": _actor, "serial": _serial, "place": place, "proof": proof}
	if _preview and not _preview.record(id, detail):
		return
	_pending[id] = detail
	if not _preview:
		_commit(id)


func _commit(id: String) -> bool:
	if _writing or not _pending.has(id) or not _owns_helm() or not _matching_plate():
		return false
	var detail: Dictionary = _pending[id]
	if _pilot.course.recorded(id) or not _pilot.course.feedback(id, detail).ok:
		_revalidate()
		return not _pending.has(id)
	_writing = true
	var saved: bool = _pilot.witness(id, detail.place, detail.proof, _serial)
	_writing = false
	if saved:
		_pending.erase(id)
		_revalidate()
		accepted.emit(id)
	else:
		_revalidate()
		if _pending.has(id):
			save_failed.emit(id)
	return saved


func has_pending() -> bool:
	if _pilot and not _writing and not _pending.is_empty() and _base != _pilot.course:
		_revalidate()
	return not _pending.is_empty()


func retry() -> bool:
	# Opening Start can retry while the world is paused. It cannot
	# produce evidence or choose which observation to sign.
	if _writing or not _owns_helm() or _pending.is_empty() or not _matching_plate():
		return false
	_revalidate()
	for id: String in _pending.keys():
		if _pending.has(id) and not _commit(id):
			return false
	return _pending.is_empty()


# A selection only arms a check. Restore, a highlighted row, a rejected
# course, and an unflown selection cannot be evidence of a manoeuvre.
func _plotted(id: int) -> void:
	_course = -1
	_plotted_after_brake = false
	if not active() or _inherited or not _matching_plate() or Route.selected(_flight) != id:
		return
	if Route.on_course(_flight, id):
		_course = id
		# An early AP order can fly the speed exercise. It cannot be
		# banked as a heading. The later aligned jump is a new acceptance.
		_plotted_after_brake = _observed("brake")
	elif _flight.avionics.route < 0 and _flight.autopilot.service_port(_flight, id):
		# Speed changes en route to the local pump count too. Navigation
		# still requires the actual gate, even with this stop selected.
		_course = id


func _guard_shift() -> bool:
	var f = _flight
	var a = f.avionics
	if a.transit > 0.0 or (a.charge <= 0.0 and not f.autopilot.active()):
		return true
	var day := _progress()
	# Do not spend the outward jump on a missed exercise. An AP may
	# perform the entire climb and brake before it starts charging.
	var early: bool = a.charge > 0.0 and a.sector == Route.SECTOR and not day.completed("brake")
	if not early and Route.allowed_leg(f, day) and (a.charge <= 0.0 or _matching_plate()):
		return true
	# Both commands cancel a reversible charge through the drive's own
	# controls. Never touch a paid passage, the tank or a saved itinerary.
	if f.autopilot.active():
		f.autopilot.manual(f)
	else:
		a.jump()
	var id := Route.next_contact(f, day)
	a.say(day.current().hint if early else Guide.t("Atlas → %s") % Guide.Ports.port_name(id))
	return false


func before_tick() -> void:
	_sampling = false
	_locked = ""
	if not _watching():
		if _pilot and not _writing and not _owns_helm():
			leave()
		return
	var f = _flight
	var a = f.avionics
	if not _guard_shift():
		return
	if _inherited:
		if _manoeuvring():
			return
		_inherited = false
	if f.expedition.away() or f.expedition.pending >= 0 or a.raid.pulling or a.airlock_busy or a.plant.deployed:
		_course = -1
		_paid = -1
		_trimmed = false
		_powered = false
		return
	if _course >= 0 and Route.selected(f) != _course:
		_course = -1
		_plotted_after_brake = false
	if _course < 0 and f.autopilot.active() and _observed("heading") and Route.on_course(f, f.autopilot.destination):
		# A saved, already accepted course may resume with the same pilot.
		_course = f.autopilot.destination
	if f.mode != f.Mode.FLYING or f.autopilot.active() or a.charge > 0.0 or a.transit > 0.0:
		_powered = false
	if f.mode != f.Mode.FLYING or f.autopilot.active() or is_zero_approx(f.throttle):
		_trimmed = false
	if f.mode == f.Mode.BERTH:
		return
	_sampling = true
	_drive = false
	_translated = false
	_braking = false
	_manual = false
	_frame.mode = f.mode
	_frame.at = f.location
	_frame.speed = f.velocity.length()
	_frame.throttle = f.throttle
	_frame.sector = a.sector
	_frame.route = a.route
	_frame.transit = a.transit
	_frame.charge = a.charge
	_frame.fuel = a.fuel
	_frame.cruise = a.cruise
	_frame.boost = a.boost
	_frame.auto = f.autopilot.active()
	_frame.directed = _frame.auto and _course >= 0 and f.autopilot.destination == _course
	# A saved stop can explicitly include landing. A highlighted target
	# without that instruction never authorises an inherited final.
	_frame.auto_final = _frame.auto and f.autopilot.destination == Route.HOME \
		and a.sector == Route.SECTOR and a.itinerary.wants_landing(Route.HOME) and _observed("transit")


# Called with Home's filtered helm_sample, only on the manual physics path.
# The automatic brake on the Landing page is not a pilot braking command.
func controls(pad: Dictionary, stabilizing: bool) -> void:
	if not _sampling or _manual or _frame.mode != _flight.Mode.FLYING or pad.neutral:
		return
	_manual = true
	_braking = pad.brake or stabilizing
	# Keyboard trim persists after release. Count a later gain only if this
	# pilot actually set that throttle, never a restored or automatic one.
	if _braking or pad.thrust > 0.0:
		_trimmed = false
	elif not is_zero_approx(pad.trim):
		_trimmed = true
	_translated = not pad.get("translate", Vector2.ZERO).is_zero_approx()
	_drive = not _braking and (pad.thrust > 0.0 or _trimmed or _translated or _frame.boost > 0.0)


func after_tick() -> void:
	if not _sampling:
		return
	_sampling = false
	# Docking may already have plotted the next stop. A blocked departure
	# must not suppress the lock we just observed on this arrival.
	if not _watching():
		if not _owns_helm():
			leave()
		return
	var f = _flight
	var a = f.avionics
	if f.expedition.away() or a.raid.pulling:
		return
	if f.mode == f.Mode.BERTH:
		if not _locked.is_empty() and _observed("land") and Route.at_yard(f) and _ship.store.berth == Route.BERTH:
			_witness("dock", LOCK[_locked], "deck")
		_locked = ""
		_paid = -1
		_course = -1
		return
	if _frame.mode == f.Mode.DEPARTING:
		_departure()
		return
	if f.mode == f.Mode.LANDING:
		if _frame.mode == f.Mode.FLYING and _frame.auto and not (_frame.directed or _frame.auto_final):
			_inherited = true
			return
		_descent()
		return
	if _frame.mode != f.Mode.FLYING or f.mode != f.Mode.FLYING:
		return
	if _frame.transit > 0.0 or a.transit > 0.0:
		_passage()
		return
	if a.sector != _frame.sector:
		return
	# PassagePilot stops in place to align and may begin charging in
	# this very tick. Sample that brake before considering the heading.
	if _frame.charge <= 0.0:
		_motion()
	if a.charge > 0.0 and a.charge > _frame.charge:
		_navigation(true)
		return
	if _frame.charge > 0.0 or f.location == _frame.at:
		return
	_navigation(false)
	_approach()


func _departure() -> void:
	var f = _flight
	var a = f.avionics
	if f.berth != Route.BERTH or _ship.store.berth != f.berth or a.sector != Route.SECTOR or not a.enabled[0] \
			or a.drive_output() <= 0.0 or f.from.origin.distance_to(f.landing_point(f.berth)) > 0.02:
		return
	var rise: float = f.location.y - f.from.origin.y
	if f.mode in [f.Mode.DEPARTING, f.Mode.FLYING] and f.transition > 0.0 and rise > 0.0:
		_witness("start", "engines_running", "deck")
	if f.mode == f.Mode.FLYING and f.transition >= 1.0 and rise >= 5.99:
		_witness("undock", "berth_cleared")


func _motion() -> void:
	var f = _flight
	var a = f.avionics
	var speed: float = f.velocity.length()
	var moved: bool = f.location != _frame.at
	var manual: bool = _manual and not f.autopilot.active()
	var directed: bool = _frame.directed and f.autopilot.active() and f.autopilot.destination == _course
	var slowing: bool = manual and (_braking or (_powered and (not _drive or absf(f.throttle) < absf(_frame.throttle))))
	_powered = manual and _drive and (_translated or not is_zero_approx(f.throttle) or _frame.boost > 0.0)
	if not a.enabled[0] or a.drive_output() <= 0.0:
		_powered = false
		return
	if moved and (_powered or (directed and f.throttle > 0.0)) and speed >= Guide.THRUST and speed > _frame.speed:
		_witness("thrust", "speed_gained")
	elif _frame.speed >= Guide.BRAKE and speed < _frame.speed \
			and ((moved and (slowing or directed)) or (directed and f.autopilot.phase == "Aligning")):
		_witness("brake", "speed_reduced")
	# A toggle, a boost and swerving at cruise speed with the drive off are
	# different from paying for a powered cruise leg. A chosen AP can fly it.
	if moved and _frame.cruise and a.cruise and a.fuel < _frame.fuel and a.boost <= 0.0 \
			and absf(f.throttle) > 0.0 and speed > 0.0 and a.enabled[0] and a.enabled[4] \
			and ((manual and not _frame.auto) or directed):
		_witness("cruise", "cruise_engaged")


func _navigation(charging: bool) -> void:
	if _observed("heading") and _observed("fuel"):
		return
	var f = _flight
	var a = f.avionics
	# A real, newly charged jump also accepts an already plotted route
	# after a pause, early chart visit or change back to manual control.
	var contact := Route.selected(f) if charging and not _frame.auto else _course
	if not Route.on_course(f, contact) or (_frame.auto and not _frame.directed):
		return
	var local_leg: bool = a.route < 0
	var steering: bool = (_manual and not _frame.auto) or _frame.directed
	var toward: Vector3 = a.course_vector().normalized()
	var aligning: bool = (-f.attitude.z).dot(toward) >= 0.95
	var closing: bool = steering and f.velocity.dot(toward) > 0.0
	if not local_leg and _observed("brake") and not _observed("heading") and aligning \
			and (charging or (_plotted_after_brake and closing)):
		_witness("heading", "course_set")
	# Recompute, don't trust the old chart quotation. A charge drawing power
	# or an actual local run back to the pad validates the live reserve.
	if not _observed("fuel") and (charging or (local_leg and closing)):
		var plan := Route.quote(f, Route.HOME if a.sector == Route.LANTERN else contact)
		if not plan.is_empty() and plan.enough:
			_witness("fuel", "reserve_checked")


func _passage() -> void:
	var f = _flight
	var a = f.avionics
	if _frame.transit <= 0.0:
		_paid = -1
		if _frame.charge > 0.0 and a.transit > 0.0 and _frame.route == a.route \
				and (not _frame.auto or _frame.directed) and Route.on_course(f, Route.selected(f)) \
				and Route.corridor(_frame.sector, a.route) and a.Regions.linked(_frame.sector, a.route) \
				and is_equal_approx(_frame.fuel - a.fuel, a.JUMP_COST):
			# Even a short final charge still needs the accepted course. The
			# debit arms the gate observer, never an arrival on its own.
			_navigation(true)
			if _observed("heading") and _matching_plate():
				_paid = a.route
		return
	if _paid >= 0 and _frame.sector != a.sector and a.sector == _paid and _frame.route == _paid \
			and a.route == _paid and f.location.distance_to(a.ORIGINS[_paid] + a.ENTRY_OFFSET) < 0.02:
		_paid = -1
		_witness("transit", "gate_crossed")
	if a.transit <= 0.0:
		_paid = -1


func _on_final(yard_only := true) -> bool:
	var f = _flight
	var a = f.avionics
	var pad = f.landing
	if f.mode != f.Mode.LANDING or pad.site < 0 or pad.site >= f.BERTHS.size() or f.destination != pad.site:
		return false
	if yard_only and (pad.site != Route.BERTH or a.sector != Route.SECTOR or a.target != Route.HOME):
		return false
	return pad.stage != pad.FREE and pad.method in ASSIST and a.target == f.Regions.BERTH_CONTACT[pad.site] \
		and a.CATALOG[a.target].sector == a.sector and (a.CATALOG[a.target].kind != "station" or a.permit == a.target) \
		and pad.goal == f.landing_point(pad.site) \
		and pad.supports.size() == 4 and not pad.busy(f, pad.goal)


func _approach() -> void:
	# An island has no station radio permit. Enter its real, unobstructed
	# capture window on a closing trajectory. A selection at rest is silent.
	if _observed("approach") or not _observed("transit"):
		return
	var f = _flight
	if f.avionics.sector != Route.SECTOR or f.avionics.target != Route.HOME \
			or f.destination != Route.BERTH or f.avionics.route >= 0 or f.avionics.deployed \
			or not f.avionics.enabled[0] or f.clearance(true) != "":
		return
	var pad: Vector3 = f.landing_point(Route.BERTH)
	if f.location.distance_squared_to(pad) < _frame.at.distance_squared_to(pad) \
			and not f.landing.busy(f, pad) and ((_manual and not _frame.auto) or (_frame.directed and _course == Route.HOME)):
		_witness("approach", "cleared_approach")


func _descent() -> void:
	if (_observed("assist") and _observed("land")) or not _on_final(false):
		return
	var pad = _flight.landing
	# A real service stop can demonstrate the chosen aid, never the yard's
	# approach, touchdown or berth. Traffic holds are not pilot progress.
	if pad.traffic.waiting:
		return
	var moved: bool = _flight.location != _frame.at or pad.stage == pad.CAPTURE
	if moved:
		_witness("assist", ASSIST[pad.method])
	if pad.site != Route.BERTH or not _observed("transit") or _flight.avionics.sector != Route.SECTOR:
		return
	if moved and _flight.in_approach(Route.BERTH):
		_witness("approach", "cleared_approach")
	if pad.stage == pad.CAPTURE and pad.hold.is_empty() and _observed("approach"):
		_witness("land", "gear_contact")


# Synchronous hook at the physical lock, immediately BEFORE reset erases the
# landing method. Only after_tick may observe a real BERTH and publish dock.
func clamped() -> void:
	if not _sampling or not active() or not _on_final() or not _matching_plate():
		return
	var pad = _flight.landing
	if pad.stage != pad.CAPTURE or pad.lock_time < 0.26 or pad.offset.length() >= 0.012 \
			or _flight.velocity.length() >= 0.10 or not pad.hold.is_empty():
		return
	_descent()
	if _observed("land"):
		_locked = pad.method


# Called only for an explicit helm action, before the normal Landing sheet.
# True consumes this press, including a rejected approach with live feedback.
# An explicit landing choice never doubles as a navigation command.
func operate(method := "") -> bool:
	if not direct_controls or _writing or _paused or not _owns_helm() or _ship.training._covered():
		return false
	var f = _flight
	var a = f.avionics
	if f.mode == f.Mode.BERTH and method.is_empty() and not active():
		if not _matching_plate():
			a.say(Course.Guide.correction("serial", {}))
		elif has_pending():
			a.say(Guide.t("Save failed. Open Start to retry."))
		elif Route.at_yard(f) and _observed("dock"):
			a.say(Guide.t("Return to Brin at the yard."))
		else:
			a.say(Guide.t("Atlas → %s") % Guide.Ports.port_name(Route.next_contact(f, _progress())))
		return true
	if not active() or not _matching_plate():
		return false
	if f.mode != f.Mode.FLYING or _inherited or _manoeuvring() or f.autopilot.active() \
			or f.expedition.away() or f.expedition.pending >= 0 or a.raid.block() != "" or a.incoming > 0 \
			or a.airlock_busy or a.plant.deployed or a.deployed or not a.enabled[0]:
		return false
	if method.is_empty():
		var row := card()
		if row.get("action") == "course":
			# navigate_to emits course_set on acceptance. As on the Atlas,
			# relinquish mission guidance only after that succeeds.
			if a.navigate_to(row.contact):
				a.manual_course.emit()
			return true
		# Keep the normal landing selector, including the one-off Auto
		# option. It already opens on the saved manual/assisted choice.
		return false
	if method not in f.landing.METHODS or not f.landing.offer(f) or not _observed("transit") \
			or a.sector != Route.SECTOR or a.target != Route.HOME or f.destination != Route.BERTH:
		return false
	f.request_landing(method)
	return true


func return_to_yard() -> bool:
	if not active() or not _matching_plate() or _flight.mode != _flight.Mode.FLYING:
		return false
	var f = _flight
	var a = f.avionics
	if f.expedition.away() or f.expedition.pending >= 0 or a.charge > 0.0 or a.transit > 0.0 \
			or a.raid.block() != "" or a.airlock_busy or a.plant.deployed or a.deployed or not a.enabled[0]:
		return false
	var id := Route.return_contact(f)
	if id < 0:
		return false
	if id == Route.HOME and Route.local_recovery(f, Route.quote(f, id)):
		# Keep manual control in local range. Engage would refuse this leg.
		return a.navigate_to(id)
	if f.autopilot.active() and f.autopilot.destination == id and _course == id:
		return true
	return f.autopilot.engage(f, id)


func card() -> Dictionary:
	if _writing or not _owns_helm() or not _matching_plate():
		return {}
	var failure: String = _pending.keys()[0] if has_pending() else ""
	return Guide.card(_ship, _pilot.course, failure, _course, direct_controls)


func hint() -> String:
	if not active() or _ship.training._covered():
		return ""
	return card().get("hint", "")
