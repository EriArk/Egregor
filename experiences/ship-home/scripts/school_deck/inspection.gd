# SPDX-License-Identifier: GPL-3.0-or-later
extends RefCounted
## Home owns time, controls, prompts, the companion, the lifts and the seat.
## This observer never grants a ship. It uses the same physical, personal
## Wayfarer for both the yard trial and the captain's subsequent visits.
const Fit = preload("fittings.gd")
const Readings = preload("readings.gd")
const Rack = preload("rack.gd")
const Route = Readings.Route
const Pilot = preload("../nearshore/profile.gd")
const Memory = preload("../companion_memory.gd")
const PREFIX := "school_deck/"
const RAIL := ["armory", "stow", "take", "next", "prev"]
const CHECKS := {
	"hold": "hold_inspected", "locker": "locker_inspected", "systems": "fittings_checked",
	"fuel": "reserve_checked", "rescue": "rescue_checked",
}

signal accepted(event_id: String)
signal save_failed(event_id: String)

var fit := Fit.new()
var rack := Rack.new()
var _ship
var _pilot: Pilot
var _course
var _kit
var _book
var _language := ""
var _assist := false
var _saved_assist: Variant
var _writing := false
var _stopped := ""
var _last_room := ""
var _reading := ""
var _replay := false
var _lesson := {}
var _focus := ""

static func t(source: String) -> String:
	return Fit.t(source)

func setup(ship) -> void:
	if _ship == ship:
		return
	detach()
	if is_instance_valid(fit.root):
		fit.root.free()
	_ship = ship
	fit.mount(ship.service_meshes)
	refresh()

func detach() -> void:
	_pilot = null
	_kit = null
	_course = null
	_book = null
	_stopped = ""
	_last_room = ""
	_reading = ""
	_replay = false
	_focus = ""
	_lesson.clear()
	rack.clear()
	if is_instance_valid(fit.root):
		fit.show_owner("", false)

func _passenger(p: Pilot) -> bool:
	var feed = _ship.computer.captain_freight
	if feed.has_flight and (feed.transit.following or feed.transit.control == "remote"):
		return true
	return p.world.Line.travelling(p.world.passage) or p.world.passage.get("phase") in ["visiting", "transfer"]

func _owner() -> Pilot:
	if not is_instance_valid(_ship) or _ship.closing or not _ship.cabin_ready:
		return null
	var h = _ship
	var p: Pilot = h.store.pilot
	if not p or not h.store.writable or h.store.owner != h.profile or h.profile != p.profile \
			or h.flight.avionics.world != p.world or h.crew.bridge.guest or h.crew.seat != 0 \
			or h.flight.remote_helm or h.store.model != h.flight.Fleet.HOME \
			or h.flight.hull_type != h.store.model or h.art.trim.industrial or not p.active():
		return null
	return null if _passenger(p) else p

static func _verified(p: Pilot, stage: String, serial: String) -> bool:
	if serial.is_empty() or serial != p.course.serial():
		return false
	var order: Dictionary = p.world.keel.display(p.actor)
	var issued := stage == "issued"
	return order.get("serial") == serial and order.get("origin") == Route.HOME \
		and order.get("booked") == true and order.get("stage") == stage \
		and order.get("owner") == ("pilot" if issued else "yard") \
		and order.get("issued") == issued and p.course.graduated == issued

func refresh() -> void:
	if _writing or not is_instance_valid(fit.root):
		return
	var p := _owner()
	if not p or not p.course.completed("match_hull"):
		if _pilot:
			detach()
		return
	var stage := "issued" if p.course.graduated else ("trial" if p.course.completed("helm") else "painted")
	var serial: String = p.world.keel.display(p.actor).get("serial","")
	if not _verified(p, stage, serial):
		detach()
		return
	if p != _pilot:
		detach()
		_assist = _ship.flight.assisted
		_saved_assist = _ship.preferences.values.get("Landing assist")
		_pilot = p
	_focus = ""
	_course = p.course
	_kit = p.gear
	_book = p.world.keel
	_language = Fit.L.current()
	fit.show_owner(serial, p.course.graduated)
	rack.sync(p.gear, fit)

func _bound() -> bool:
	if _writing:
		return false
	var p := _owner()
	if p != _pilot or (p and (p.course != _course or p.gear != _kit or p.world.keel != _book \
			or _language != Fit.L.current())):
		if not p or not p.course.completed("match_hull"):
			if _pilot:
				detach()
			return false
		refresh()
	if not _pilot or _pilot != p or fit.number.text.is_empty():
		return false
	if rack.needs_sync(p.gear):
		rack.sync(p.gear, fit)
	return true

func _aboard() -> bool:
	var h = _ship
	return not h.outside and not h.viewing_exterior and not h.riding and not h.lift_passage.active \
		and not h.walker.helm_transfer.active and not h.eva.active and not h.fighter.active \
		and not h.rover.driving and not h.frontier.active and not h.harbour.active \
		and not h.transit_locked and not h.suspended_for_focus and h.store.shore_berth < 0 \
		and h.store.recall.is_empty()

# Inventory stays paused. Validate the actual ship again when confirming,
# so opening a folio never confers remote access or a lesson credit.
func personal_storage() -> bool:
	return _bound() and _pilot.course.graduated and _aboard() and _ship._on_deck(true) \
		and _verified(_pilot, "issued", fit.number.text)

# Away from Threshold the installed plate and local clamps replace the
# yard's ramp sign. A transfer, a visit or a different ship is not a stop.
func trial_berth(p: Pilot) -> bool:
	if not p or p.course.graduated or not p.course.completed("helm") \
			or not p.course.completed("match_hull") or not p.course.completed("clearance") \
			or not _bound() or _pilot != p or not _verified(p,"trial",fit.number.text):
		return false
	var h = _ship
	var f = h.flight
	if f.mode != f.Mode.BERTH or f.berth < 0 or f.berth >= f.Regions.BERTH_CONTACT.size() \
			or h.store.berth != f.berth or h.visit_berth() != f.berth \
			or h.store.shore_berth not in [-1,f.berth] or not h.store.recall.is_empty() \
			or h.transit_locked or h.eva.active or h.rover.driving or h.fighter.active \
			or h.bay.active or f.expedition.away() or f.expedition.pending >= 0:
		return false
	var port: int = f.Regions.BERTH_CONTACT[f.berth]
	return h.passage_site() == port and f.avionics.sector == f.Regions.CONTACTS[port].sector \
		and f.location.distance_to(f.landing_point(f.berth)) < .02 and f.velocity.is_zero_approx()

func _at_yard() -> bool:
	return Route.at_yard(_ship.flight) and _ship.visit_berth() == Route.BERTH \
		and _ship.passage_site() == Route.HOME

func _floor() -> bool:
	return _ship.walker.is_on_floor() and _ship.walker.position.is_finite()

func _walking() -> bool:
	var h = _ship
	return _aboard() and h._on_deck() and _floor() and not h.speech.visible \
		and not h.quick.visible and not h.comms.visible and not h.companion.panel.visible \
		and not h.dock.visible and not h.galley.visible and not h.foot.wheel

# Both the active plate reading and the dock lift speak to Brin. They
# share the same ownership and movement checks, before either yard debit.
func assigned_at_yard(p: Pilot) -> bool:
	if _writing or not p or _owner() != p or not _ship.outside or not _at_yard() \
			or not _ship.store.recall.is_empty() or _ship.eva.active or _ship.rover.driving \
			or _ship.fighter.active or _ship.transit_locked:
		return false
	if _ship.store.shore_berth >= 0 and _ship.store.shore_berth != _ship.flight.berth:
		return false
	return true

func assigned(p: Pilot) -> bool:
	return assigned_at_yard(p) and (p.course.graduated or (p.course.completed("clearance") and p.course.completed("hull")))

func at_gangway(p: Pilot) -> bool:
	return assigned(p) and _floor() and not _ship.paused and not _ship.riding \
		and not _ship.walker.seated and not _ship.walker.stationary and not _ship.lift_passage.active \
		and not _ship.suspended_for_focus

static func order_matches(p: Pilot, serial: String) -> bool:
	if p.course.graduated:
		return _verified(p,"issued",serial)
	# A saved paid stage predating permission must not be charged twice.
	var stage := "framed" if p.course.recorded("hull") else "reserved"
	if p.course.recorded("match_hull"):
		stage = "trial" if p.course.recorded("helm") else "painted"
	return _verified(p, stage, serial)

func match_plate(serial: String) -> bool:
	var p := _owner()
	if not assigned(p) or p.course.recorded("match_hull") or not _ship.riding \
			or _ship.lift_passage.gate != _ship.studio.dock_gate or not _ship.lift_passage.occupied \
			or _ship.lift_passage.phase < 1. or not _verified(p, "framed", serial):
		return false
	_writing = true
	var ok := p.witness("match_hull", "yard", "plate_matched", serial)
	_writing = false
	if ok:
		refresh()
		accepted.emit("match_hull")
	else:
		_failure("match_hull")
	return ok

func _failure(key: String) -> void:
	_ship.notify(t("Could not save. Try the same action again."))
	save_failed.emit(key)

func _witness(key: String, proof: String) -> bool:
	if not _bound() or not _aboard() or not _at_yard() or _pilot.course.completed(key) \
			or _pilot.course.graduated or fit.number.text != _pilot.course.serial():
		return false
	_writing = true
	var ok := _pilot.witness(key, "deck", proof, fit.number.text)
	_writing = false
	if not ok:
		_failure(key)
		return false
	_focus = ""
	_course = _pilot.course
	if _stopped == key:
		_stopped = ""
	if key == "helm":
		refresh()
	accepted.emit(key)
	return true

# Invoke from _helm_ready, after the actual seat transfer (also quick helm).
# A saved trial may have resumed between ports. It need not take the seat
# a second time, but can never start its first trial away from the yard.
func helm_ready() -> String:
	if not _bound() or not _aboard() or _pilot.course.graduated or not _ship.walker.seated \
			or not _ship.walker.position.is_equal_approx(_ship.walker.PILOT_ORIGIN):
		return ""
	if not _pilot.course.completed("helm") and (_ship.paused or not _witness("helm", "pilot_seated")):
		return ""
	if not _bound() or not _verified(_pilot, "trial", fit.number.text):
		return ""
	return fit.number.text

# One player's actual saved CompanionMemory, never the transient intro,
# nickname editor text, automatic wake, a default display name or a visitor.
func linked() -> bool:
	if not _bound() or not _aboard():
		return false
	var link = _ship.companion
	var memory = link.memory
	var record := Memory.read(_ship.store.companion)
	if not link.started or not memory.allowed() or memory.owner != _pilot.profile \
			or not record.get("met", false) or not record.get("intro", false):
		return false
	var saved: String = record.get("nickname", "")
	return memory.option_for("nickname") == saved and memory.option_for("met") \
		and memory.name_for() == (Memory.t("Little fox") if saved.is_empty() else saved)

# The native card owns both the keyboard and Memory.save. Do not turn
# 'name entered' into 'met'. An existing verified greeting survives a retry.
func _observe_companion() -> bool:
	if _pilot.course.completed("fox") or _stopped == "fox" or not _ship.store.companion.get("met", false) or not linked():
		return false
	if not _witness("fox", "companion_linked"):
		_stopped = "fox"
	return true

func _room() -> String:
	var h = _ship
	var at: Vector3 = h.walker.position
	if absf(at.y-Fit.Art.LOWER_Y) <= .19:
		var xz := Vector2(at.x, at.z)
		if xz.distance_to(Fit.Studio.EXIT_CENTER) > Fit.Studio.EXIT_RADIUS+.12 \
				and xz.distance_to(Fit.Art.LIFT) > Fit.Art.SHAFT_RADIUS+.12 \
				and xz.distance_to(Vector2(0, .55)) < 6.31:
			return "lower"
	elif absf(at.y) <= .19 and is_instance_valid(h.studio.bed_niche):
		var local: Vector3 = h.studio.bed_niche.to_local(h.walker.global_position)
		if absf(local.x) < 1.19 and local.z >= .48 and local.z < 1.99 \
				and Vector2(at.x, at.z).distance_to(Fit.Art.LIFT) > Fit.Art.SHAFT_RADIUS+.12:
			return "cabin"
	return ""

func tick(_delta: float) -> void:
	if not _bound():
		return
	var h = _ship
	var previous: bool = _assist
	var was_saved: Variant = _saved_assist
	_assist = h.flight.assisted
	_saved_assist = h.preferences.values.get("Landing assist")
	if _pilot.course.graduated or not _aboard() or not _at_yard():
		_last_room = ""
		_reading = ""
		return
	if h.walker.seated:
		_last_room = ""
		_reading = ""
		if not h.paused and not h.speech.visible and not h.companion.panel.visible and not h.comms.visible:
			_observe_companion()
		return
	# A preference becomes authoritative only after preferences.save + apply.
	# Restoration on bind and every choice made while seated belong elsewhere.
	if previous != _assist and was_saved == previous and _saved_assist == _assist \
			and not _pilot.course.completed("assist"):
		_witness("assist", "aid_selected" if _assist else "manual_selected")
		return
	if h.paused or h.speech.visible or h.companion.panel.visible or h.comms.visible:
		if h.companion.panel.visible and _stopped == "fox":
			_stopped = ""
		return
	if _observe_companion():
		return
	if _native_reading() or not _walking():
		return
	var room := _room()
	if room == _last_room:
		return
	_last_room = room
	if room != "" and not _pilot.course.completed(room):
		if not _witness(room, "lower_reached" if room == "lower" else "cabin_entered"):
			_stopped = room

func retry() -> bool:
	if not _bound() or not _aboard() or not _floor() or not _at_yard() or _stopped.is_empty() \
			or _ship.walker.seated or _ship.walker.stationary or _pilot.course.graduated:
		return false
	var id := _stopped
	_stopped = ""
	if id == "fox":
		return _observe_companion() and _pilot.course.completed("fox")
	if id != _room():
		return false
	if _witness(id, "lower_reached" if id == "lower" else "cabin_entered"):
		return true
	_stopped = id
	return false

# A normal physical workstation can satisfy the same inspection. DeckAccess
# validates the owner's exact socket, hull, reader and proximity. A portable
# page, Stations selection, desk tab or an old Training flag has no binding.
# Return the *live* reading once, on leaving the unit, in the shared notice.
func _native_reading() -> bool:
	var pc = _ship.computer
	var key := ""
	if pc.visible and pc.access.device != "" and not _ship.walker.seated:
		_reading = ""
		var device: String = pc.access.device
		if device == "cargo" and pc.page == 1 and not pc.splitter.visible:
			key = "hold"
		elif device == "splitter" and pc.splitter.visible and not pc.splitter.from_hold:
			key = "rescue"
		elif pc.engineering.visible and pc.engineering.station == device:
			if device == "fuel-loop":
				key = "fuel"
			elif device in Readings.Parts.KITS:
				key = "systems"
		if key != "" and not _pilot.course.completed(key) and pc.access.valid(_ship) \
				and not Readings.read(_ship, key).is_empty():
			_reading = key
		return true
	if _reading.is_empty():
		return false
	key = _reading
	_reading = ""
	if not _walking() or _pilot.course.completed(key) or not _near_device(key, false):
		return false
	_check_device(key)
	return true

func _check_device(key: String) -> void:
	var line := Readings.read(_ship, key)
	if line.is_empty():
		_ship.notify(t("No reading. Check the unit again."))
		return
	if not _pilot.course.completed(key) and not _witness(key, CHECKS[key]):
		return
	_ship.notify(line)

func _point(key: String) -> Vector3:
	var h = _ship
	var service = h.studio.service
	match key:
		"plate": return fit.number.global_position
		"prev", "next":
			return fit.rack.to_global(Vector3(-Fit.SELECTOR if key == "prev" else Fit.SELECTOR, 1.08, .156))
		"stow", "take", "armory": return fit.rack.to_global(Vector3(0, 1.04, .215))
		"hold": return service.targets.cargo
		"locker": return h.studio.booth.to_global(Vector3(0, 1.23, .14))
		"systems": return service.sockets.to_global(Vector3(0, 1.17, .45))
		"fuel": return service.targets["fuel-loop"]
		"rescue": return service.targets.splitter
		"fox": return h.companion.pad.global_position + Vector3.UP*.13
		"cabin": return h.studio.bed_niche.to_global(Vector3(0, .92, .48))
		"helm": return h.walker.PILOT_ORIGIN + Vector3.UP*.87
		"lift": return Vector3(Fit.Art.LIFT.x, h.walker.position.y, Fit.Art.LIFT.y)
		"dock_lift": return Vector3(Fit.Studio.EXIT_CENTER.x, Fit.Art.LOWER_Y, Fit.Studio.EXIT_CENTER.y)
	return Vector3.ZERO

func _facing(to: Vector3) -> bool:
	var w = _ship.walker
	var ray: Vector3 = to-w.global_position
	var ahead := Vector2(-sin(w.yaw), -cos(w.yaw))
	return ahead.dot(Vector2(ray.x, ray.z).normalized()) >= .38

# The outer reading zone leaves the original reader, hold-to-remove and
# quick approach intact. Do not claim the opposite side of any instrument.
func _near_device(key: String, outer: bool) -> bool:
	var h = _ship
	var service = h.studio.service
	var frame: Node3D
	match key:
		"hold": frame = service.cargo
		"locker": frame = h.studio.booth
		"systems": frame = service.sockets
		"fuel", "rescue": frame = h.studio.machines.panels.get("fuel-loop")
	if not is_instance_valid(frame) or not frame.is_visible_in_tree():
		return false
	var feet: Vector3 = h.walker.global_position
	var relative := frame.to_local(feet)
	if absf(relative.y) > .32 or relative.z < .24:
		return false
	var at := _point(key)
	var gap := Vector2(feet.x-at.x, feet.z-at.z).length()
	if gap > (1.78 if key == "locker" else 1.55):
		return false
	if not outer:
		return true
	if not _facing(at):
		return false
	if key == "locker":
		return Vector2(relative.x, relative.z).length()*Fit.Art.BOOTH_SCALE >= 1.33
	if key == "rescue" and relative.x < .535:
		return false
	if key == "fuel" and relative.x >= .535:
		return false
	return service.nearest(Vector2(feet.x, feet.z), false, h.walker.pitch) == ""

func _nearby() -> String:
	if not _bound() or not _walking():
		return ""
	var h = _ship
	var at: Vector3 = h.walker.position
	if h.lift_passage.available(h.studio.deck_gate, at) or h.lift_passage.available(h.studio.dock_gate, at):
		return ""
	var below := absf(at.y-Fit.Art.LOWER_Y) < .24
	if below and fit.root.is_visible_in_tree():
		var relative := fit.rack.to_local(h.walker.global_position)
		if absf(relative.x) < .96 and relative.z >= .31 and relative.z <= 1.71 \
				and _facing(_point("armory")):
			# The far lip of the right selector overlaps the last column of
			# service sockets. Always leave the native .85 m region intact.
			if h.studio.service.nearest(Vector2(at.x,at.z), false, h.walker.pitch) != "":
				return ""
			if Rack.first_lesson(_pilot) and not _at_yard():
				return ""
			if rack.wall_changed():
				rack.sync(_pilot.gear, fit)
			if (not _pilot.course.graduated and not _pilot.course.completed("armory")) or _pilot.gear.in_range():
				return "armory" if _at_yard() else ""
			if absf(relative.x) > .395:
				return "prev" if relative.x < 0. else "next"
			return rack.action()
		var offset := fit.number.to_local(h.walker.global_position)
		if absf(offset.x) < 1.26 and offset.z > .12 and offset.z < 1.63 and _facing(_point("plate")):
			return "plate"
	if not _at_yard() or (_pilot.course.graduated and not _replay):
		return ""
	for key: String in (["hold", "systems", "rescue", "fuel"] if below else ["locker"]):
		if (_replay or not _pilot.course.completed(key)) and _near_device(key, true):
			return key
	return ""

func station() -> String:
	var key := _nearby()
	# Keep a held touch from a previous pilot or detent from moving a new item.
	return "" if key.is_empty() else PREFIX+key+"/"+str(rack.version)

func target(id: String) -> Vector3:
	return _point(id.trim_prefix(PREFIX).get_slice("/", 0))

func caption(id: String) -> String:
	var key := id.trim_prefix(PREFIX).get_slice("/", 0)
	if key in RAIL:
		return rack.caption(key)
	match key:
		"plate": return t("Read the builder’s plate")
		"hold": return t("Check the cargo rack")
		"locker": return t("Check personal storage")
		"systems": return t("Read the module sockets")
		"rescue": return t("Check emergency equipment")
		"fuel": return t("Check return fuel")
	return ""

func interact(id: String) -> bool:
	if not id.begins_with(PREFIX):
		return false
	if id != station():
		return true
	var key := id.trim_prefix(PREFIX).get_slice("/", 0)
	match key:
		"plate":
			if _verified(_pilot, "issued" if _pilot.course.graduated else ("trial" if _pilot.course.completed("helm") else "painted"), fit.number.text):
				_ship.notify("%s · %s\n%s" % [fit.holder.text, fit.number.text, t("The yard’s first gravity collar cast in miniature, right down to the three copper patches.")])
		"armory":
			rack.sync(_pilot.gear, fit)
			if not _pilot.course.graduated and not _pilot.gear.in_range() and not _pilot.course.completed("armory"):
				if not _witness("armory", "rack_inspected"):
					return true
			_ship.notify(rack.status())
		"prev", "next":
			rack.turn(-1 if key == "prev" else 1, fit)
			_ship.notify(rack.caption(rack.action()))
		"stow", "take":
			var first := key == "stow" and Rack.first_lesson(_pilot)
			if _pilot.course.graduated and not _verified(_pilot, "issued", fit.number.text):
				return true
			if first and not _at_yard():
				return true
			_writing = true
			var ok := rack.move(_pilot, fit.number.text, key == "stow")
			_writing = false
			_focus = ""
			_course = _pilot.course
			rack.sync(_pilot.gear, fit)
			if ok:
				_ship.notify(rack.result(key == "stow"))
				if first:
					accepted.emit("stow")
			else:
				_failure(key)
		_:
			if key in CHECKS:
				_check_device(key)
	return true

# Read-only equivalences for the existing Training book. Never promote the
# old 'page visited' flags to a course-3 proof, or convert a hold inspection
# into a paid delivery, boarding pass or a finished expedition.
func known(lesson: String) -> bool:
	if not is_instance_valid(_ship) or _ship.closing or _ship.crew.bridge.guest or _ship.crew.seat or _ship.flight.remote_helm:
		return false
	var p: Pilot = _ship.store.pilot
	if not p or not p.active() or p.profile != _ship.profile or _ship.store.owner != p.profile \
			or p.world != _ship.flight.avionics.world or _passenger(p):
		return false
	match lesson:
		"deck": return p.course.completed("helm")
		"fuel": return p.course.completed("fuel") or p.course.completed("dock")
		"walk": return p.course.chapter_done("suit")
		"flight": return p.course.completed("undock") and p.course.completed("heading") \
				and p.course.completed("thrust") and p.course.completed("brake")
	return false

func voyage_entry(chapter: String) -> String:
	if chapter in ["walk", "deck"] and known("walk") and known("deck") and _ship.store.pilot.course.graduated:
		return "booking"
	return chapter

func replay(value: bool) -> void:
	_replay = value and _bound() and _pilot.course.graduated

func _next() -> String:
	var below: bool = _ship.walker.position.y < -1.
	# Docking alone is not evidence of flying the ship. After an entirely
	# automated trip a local acceleration or brake check may still be due.
	if not _pilot.course.chapter_done("pilot"):
		return "up" if below else "helm"
	return "dock_lift" if below else "down"

func _direction(key: String) -> String:
	match key:
		"lower": return t("Step clear of the lift onto the lower deck.")
		"hold": return t("Face the cargo shelves on the port side.")
		"armory": return t("Find the brass weapon hooks on the starboard wall.")
		"stow":
			if _pilot.gear.in_range():
				return t("Return loan gear at the range first.")
			if rack.action() == "take":
				return t("Take a weapon down, then hang it back up.")
			return t("Pick a weapon with the side dials. Hang it on the centre catch.")
		"systems": return t("Check the six sockets beside the weapon rack.")
		"rescue": return t("Check the emergency splitter beside the fuel gauge.")
		"fuel": return t("Read the fuel gauge next to the splitter.")
		"dock_lift": return Pilot.Course.Guide.route("Take the dock lift back to the island.")
		"up": return t("Take the turquoise lift up to the cabin.")
		"down": return t("Take the lift beside the bunk down to the hold.")
		"fox":
			if _stopped == "fox":
				return t("Visit the fox again to save your greeting.")
			if _ship.companion.memory.option_for("presence") == 3:
				return t("Choose text or headset at the charging cradle to greet the fox.")
			return t("Greet the fox at the cradle to the right of the receiver. You can give it a name.")
		"cabin": return t("Walk up to the bunk at the back of the cabin.")
		"locker": return t("Check the locker between the bunk and the aquarium.")
		"helm": return t("Take the centre seat beyond the bridge desk.")
	return ""

# Training can ask for the current page while paused. That is a read-only
# explanation without a hot key. No station use or lesson can run from it.
func card(book := false) -> Dictionary:
	if not _bound() or _pilot.course.graduated or not _at_yard() or _ship.walker.seated:
		return {}
	if not (_aboard() if book and _ship.paused else _walking()):
		return {}
	var next := _next()
	var key: String = _pilot.course.current().get("id", "helm") if next in ["down", "dock_lift"] else "helm"
	if key != _focus:
		_focus = key
		_lesson = _pilot.course.lesson(key)
	var step := _lesson.duplicate()
	var goal := "lift" if next in ["up", "down"] else next
	step.hint = _direction(next)
	step.action = goal
	step.target = _point(goal) if goal != "lower" else Vector3(0, Fit.Art.LOWER_Y, 2.38)
	var station_id := "pilot" if goal == "helm" else goal
	step.key = _ship.prompts.action_symbol() if not book and _ship._station() == station_id else ""
	step.landmark = step.hint
	return step

func hint() -> String:
	return card().get("hint", "")
