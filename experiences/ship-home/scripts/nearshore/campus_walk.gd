# SPDX-License-Identifier: GPL-3.0-or-later
extends RefCounted
## Kit speaks on the way to the sail. Only Day can witness the crossing.
## A detour, the order of the sights and a missed line have no save effects.
const Site = preload("site.gd")
const Voice = preload("campus_walk_voice.gd")
const Voices = preload("../academy_day/voices.gd")
const Language = preload("../game_language.gd")
const HELLO := 1
const COUNCIL := 2
const FERRY := 4
const YARD := 8
const SAIL := 16
const WELCOME := 32
const SIGHTS := COUNCIL | FERRY | YARD
var _voice := Voice.new()
var _pilot := 0
var _actor := ""
var _ward := 0
var _offered := 0
var _heard := 0
var _quayside := false
var _returning := false
var _pending := false
var _recap_time := -1.


func speaking() -> bool:
	return _voice.active()


func reset() -> void:
	_voice.clear()
	_pilot = 0
	_actor = ""
	_ward = 0
	_offered = 0
	_heard = 0
	_quayside = false
	_returning = false
	_pending = false
	_recap_time = -1.


static func _local(day, isle) -> bool:
	if not is_instance_valid(isle) or day._ward != isle.get_instance_id() or day.grounds() != isle \
			or not day.ashore() or not day.ready() or not day.in_school() or day.opening.busy():
		return false
	var h = day.h
	return h.profile == day.pilot.profile and h.store.pilot == day.pilot and not h.flight.remote_helm \
			and is_instance_valid(h.walker) and isle.trail != null \
			and h.walker.avatar_owner in ["",day.pilot.profile] and isle.origin.is_inside_tree() \
			and isle.trail.frame == isle.origin and day.pilot.course.completed("settle")


func _same(pilot) -> bool:
	return _pilot == pilot.get_instance_id() and _actor == pilot.actor


func _bind(day) -> void:
	if not _same(day.pilot):
		reset()
		_pilot = day.pilot.get_instance_id()
		_actor = day.pilot.actor
	if _ward != day._ward:
		_voice.clear()
		_pending = false
		_recap_time = -1.
		_ward = day._ward


static func _porch(isle, feet: Vector3, place: String) -> bool:
	var room: Node3D = isle.rooms.get(place)
	if not is_instance_valid(room) or room.is_queued_for_deletion() or room.get_parent() != isle.origin:
		return false
	var p := room.transform.affine_inverse() * feet
	# Leave the public bell crossing free for the downhill path. Either
	# Academy entrance, including the side apron, takes the short route.
	return absf(p.y) < .55 and maxf(absf(p.x),absf(p.z)) < 5.85


# Only a suggestion for Targets.current's reach branch. Approach follows
# the graph to quay, then the single straight public edge to launch. The
# latter is a corner, never a new map stop or a pin on the boarding lift.
func target(day, isle, feet: Vector3) -> Dictionary:
	if not feet.is_finite() or not _local(day,isle) or day.pilot.course.completed("reach") \
			or not _same(day.pilot) or _ward != day._ward or _returning \
			or _porch(isle,feet,"academy") or not day.chosen.is_empty():
		return {}
	var trail = isle.trail
	if (trail.destination >= 0 and not trail.guiding_course()) or not trail.corners.has("launch") \
			or not trail.stops.has("quay") or not isle.yard.get("points",{}).has("deck"):
		return {}
	var stand: Vector3 = trail.guide.get_point_position(trail.corners.launch)
	var deck: Vector3 = isle.yard.points.deck
	return {"stop":"quay","id":"quay_view","target":stand,"landmark":deck+Vector3.UP*2.4,"available":false}


func step(day, isle, dt: float, feet: Vector3) -> void:
	if not day.pilot or not day.pilot.course.completed("settle") or day.pilot.course.completed("equip"):
		if _pilot: reset()
		return
	var reached: bool = day.pilot.course.completed("reach")
	if reached and not _pending and not _voice.active() and _recap_time < 0.:
		return
	if not feet.is_finite() or not _local(day,isle):
		_voice.clear()
		_pending = false
		_recap_time = -1.
		return
	_bind(day)
	var h = day.h
	_heard |= _voice.advance(h,dt)
	if reached:
		if h.speech.visible and h.speech.page.identity == Voice.KIT:
			_pending = false
			_observe_recap(h.speech,dt)
		else:
			_recap_time = -1.
			if _pending:
				_welcome(day,isle,feet)
		return
	if h.riding or h.walker.seated or isle.tram.riding() or not h.walker.is_on_floor():
		return
	var quay := Site.at("quay")
	var by_water := feet.distance_squared_to(quay) < 6.4*6.4 and absf(feet.y-quay.y) < .65
	_quayside = _quayside or (by_water and feet.z > quay.z-2.)
	var view := by_water and feet.distance_squared_to(Site.at("launch")) < 2.1*2.1
	var door := _porch(isle,feet,"academy")
	# Turning back from the ferry or coming in via the Academy itself
	# also retires the scenic leg. Never send a walker back for a line.
	_returning = _returning or door or view or (_quayside and feet.z < Site.at("low").z-.6)
	if door or _voice.active() or not day.chosen.is_empty() or (isle.trail.destination >= 0 and not isle.trail.guiding_course()):
		return
	# Both ramps meet at the Council turn. Leave the descent to the ferry
	# and the hull so a runner can hear the Council line on the way back.
	var cue := 0
	var lower := feet.distance_squared_to(Site.at("low")) < 5.2*5.2 and absf(feet.y-quay.y) < 1.
	if (_returning and (by_water or lower)) or (by_water and feet.x < quay.x-1.6):
		cue = YARD
	elif by_water or lower:
		cue = FERRY
	elif feet.distance_squared_to(Site.at("loans")) < 6.*6. \
			or (_returning and feet.distance_squared_to(Site.at("fountain")) < 5.*5.):
		cue = COUNCIL
	elif _returning and (feet.distance_squared_to(Site.at("promenade")) < 7.*7. \
			or feet.distance_squared_to(Site.at("lamp")) < 9.*9.):
		cue = SAIL
	elif not _returning and (_porch(isle,feet,"dorm") or feet.distance_squared_to(Site.at("almond")) < 4.*4.):
		var room: Node3D = isle.rooms.get("dorm")
		if is_instance_valid(room) and day.admission.granted("dorm"):
			var p := room.transform.affine_inverse()*feet
			if maxf(p.x,p.z) > day.AcademyWalls.DEPTH:
				cue = HELLO
	if cue and not (_offered & cue) and _voice.free_to_speak(day,isle):
		_say(day,cue,_line(cue,day,isle))


# Called only on the successful edge, never when restoring an old reach.
func arrived(day, isle) -> void:
	if not _local(day,isle) or not day.pilot.course.completed("reach") or day.pilot.course.completed("equip"):
		return
	_bind(day)
	if _offered & WELCOME:
		return
	_voice.clear()
	_pending = true
	_welcome(day,isle,isle.origin.to_local(day.h.walker.global_position))


func _welcome(day, isle, feet: Vector3) -> void:
	if not _porch(isle,feet,"academy"):
		_pending = false
		return
	var kit: Node3D = day._cast.get("academy")
	if not is_instance_valid(kit) or kit != isle.company.actor("academy") or kit.is_queued_for_deletion() \
			or not kit.is_visible_in_tree() or not isle.origin.is_ancestor_of(kit) \
			or kit.get_meta("traveller","") != Voice.KIT or not _voice.free_to_speak(day,isle):
		return
	var recap := _recap(_heard)
	_say(day,WELCOME,recap if not recap.is_empty() else _next(),kit)
	_pending = false


func _say(day, cue: int, text: String, actor: Node3D = null) -> void:
	var chat: Dictionary = day.pilot.course.conversation("academy")
	if _voice.say(day.h,chat,text,cue,actor):
		_offered |= cue


# Talk owns its clock. Turning past our first page also counts when the
# player chose to reveal it immediately.
func _observe_recap(talk, dt: float) -> void:
	if _recap_time < 0. or not talk.is_visible_in_tree() or not is_finite(dt):
		return
	_recap_time += clampf(dt,0.,.2)
	var page = talk.page
	if page.page == 0 and (not page.full() or _recap_time < Voice.MIN_READ):
		return
	if page.pages.front() == _recap(_heard):
		_heard |= WELCOME
	_recap_time = -1.


# Also works after a reload or if another conversation won the doorway.
# Keep Kit's real name, voice, choices and callback. A previous conversation
# before settling in says nothing about which landmarks the pilot saw.
func catch_up(chat: Dictionary, day) -> void:
	if chat.get("identity") != Voice.KIT or not _local(day,day.grounds()) \
			or not day.pilot.course.completed("reach") or day.pilot.course.completed("equip"):
		return
	_bind(day)
	var recap := _recap(_heard)
	if not recap.is_empty() and not chat.pages.has(recap):
		chat.pages.push_front(recap)
		_recap_time = 0.
	var old := Voices._text(Voices.PEOPLE.academy.arrived)
	var at: int = chat.pages.find(old)
	if at >= 0:
		chat.pages[at] = _next()


static func _t(source: String) -> String:
	return Language.t(source,"campus-walk")


static func _line(cue: int, day, isle) -> String:
	match cue:
		HELLO: return _t("Meet me under the turquoise sail at the Academy. Come through the harbour. I’ll show you a way home.")
		COUNCIL: return _t("I keep the Atlas open when I pick a job at the Council. How far would you fly for it?")
		FERRY: return _t("By the scales, there’s a timetable for the Alder ferry. That’s your way home without a ship.")
		YARD:
			if day.parked() and day.boarding.bound(day,day.h.studio.dock_gate,isle.slip.gangway_order()):
				return _t("See that Wayfarer on the slipway? Guess who gets the helm on the trial flight. You do!")
			return _t("See the slipway under the crane across the quay? That’s where Brin and the crew build our ships.")
		_: return _t("Back up the hill! Aim for the turquoise sail. The Academy entrance is right under it.")


static func _next() -> String:
	return _t("There you are! Head out to the courtyard. Tavi’s got a training suit waiting for you.")


static func _recap(heard: int) -> String:
	if heard & WELCOME or (heard & SIGHTS) == SIGHTS:
		return ""
	var parts := PackedStringArray()
	if not (heard & FERRY):
		parts.append(_t("The Alder ferry leaves by the scales."))
	if not (heard & COUNCIL):
		parts.append(_t("Contracts and the Atlas are at the Council."))
	if not (heard & YARD):
		parts.append(_t("You can see the Wayfarer slipway from the quay."))
	return (" " if Language.current() not in ["ja","zh_Hans"] else "").join(parts)
