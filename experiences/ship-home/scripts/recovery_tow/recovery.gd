# SPDX-License-Identifier: GPL-3.0-or-later
extends RefCounted
## One local hull, one outstanding return. Zero hull IS the durable distress
## signal. A voluntary call additionally needs a confirmed, saved destination.
## A receipt is presentation only. It never issues cargo, cash or equipment.
const Log = preload("report.gd")
const Channel = preload("../nearshore/channel.gd")
const PATCH := 1.0

var requested := -1
var receipt := {}
var _radio := PackedStringArray()
var _heard := -1
var _save_failed := false


func restore(a, state: Dictionary) -> void:
	_radio.clear()
	_save_failed = false
	requested = -1
	var port: Variant = state.get("tow_to")
	if a.fuel < 1.0 and a.hull > 0.0 and Log.contact(a, port) and a.Regions.services_hulls(int(port)):
		requested = int(port)
	receipt = Log.read(a, state.get("recovery_tow"))
	_heard = -1
	if not receipt.is_empty() and Log.Bill._count(state.get("tow_heard"), 16):
		_heard = int(state.tow_heard)


func capture(state: Dictionary) -> void:
	if requested >= 0:
		state.tow_to = requested
	if not receipt.is_empty():
		state.recovery_tow = receipt.duplicate(true)
		if _heard >= 0:
			state.tow_heard = _heard


# The saved berth can be an island with no service, or lie across a jump.
# Prefer the last working local berth, otherwise the closest free local yard.
func destination(a) -> int:
	var f = a.f
	var last: int = a.Regions.BERTH_CONTACT[f.berth]
	var h = f.get_parent()
	if h and h.day.in_school():
		return Channel.HOME
	if f.mode == f.Mode.BERTH and a.Regions.services_hulls(last):
		return last
	var best := -1
	var distance := INF
	for id: int in a.Regions.PORT_CONTACT:
		if not a.Regions.services_hulls(id) or a.CATALOG[id].sector != a.sector:
			continue
		var pad: Vector3 = f.landing_point(a.CATALOG[id].site)
		if f.landing.busy(f, pad):
			continue
		if id == last:
			return id
		var gap: float = f.location.distance_squared_to(pad)
		if gap < distance:
			best = id
			distance = gap
	return best


func _owns(a, h) -> bool:
	return not a.f.remote_helm and (not h or (not h.crew.bridge.guest and h.store.owner == h.profile \
		and h.store.model == a.f.hull_type and h.store.shore_berth < 0 and h.store.recall.is_empty()))


# Ordinary thrust, the training offcut and manual conversion remain available.
# A voluntary empty-tank tow is not a way out of a fight or an Atlas return.
func blocker(a) -> String:
	var f = a.f
	var h = f.get_parent()
	if not h or not _owns(a, h) or h.outside or a.airlock_busy or a.plant.deployed:
		return Log.t("Captain and craft aboard only")
	if a.hull <= 0.0 or requested >= 0 or a.fuel >= 1.0:
		return Log.t("Check the tank again")
	if f.mode == f.Mode.BERTH and a.Regions.services_hulls(a.Regions.BERTH_CONTACT[f.berth]):
		return Log.service(a)
	if f.expedition.away() or f.expedition.moving():
		return Log.t("Return via Atlas")
	if f.mode not in [f.Mode.FLYING, f.Mode.BERTH] or f.autopilot.active() or a.charge > 0.0 or a.transit > 0.0 \
			or absf(f.throttle) > 0.01 or f.velocity.length() > 0.5:
		return Log.t("Stop the ship first")
	if a.raid.pulling or a.raid.active(a) or a.incoming > 0.0 or a.retaliation > 0.0 or a.deployed \
			or a.missile_time > 0.0 or a.pulse_time > 0.0 or a.watch.focus != "":
		return Log.t("Clear combat and stow weapons")
	return ""


func request(a, port: int) -> String:
	var reason := blocker(a)
	if not reason.is_empty():
		return reason
	if port < 0 or port != destination(a):
		return Log.t("Berth changed · Check again")
	requested = port
	if not a.save_campaign.is_valid() or not a.save_campaign.call():
		requested = -1
		return Log.t("Save failed · Call again")
	resolve(a)
	return ""


func _secure(a, h) -> void:
	if h:
		if h.eva.active:
			h.eva.finish()
		# Recall the actual craft. Do not credit a successful sortie or let
		# a second save observe it between the carrier and the cradle.
		for craft in [h.fighter, h.crew.wing]:
			if craft.active:
				craft.finish(false)
	a.plant.deployed = false
	a.airlock_busy = false
	a.assisting = -1
	a.transfer_time = 0.0


func resolve(a) -> void:
	var f = a.f
	var h = f.get_parent()
	if (a.hull > 0.0 and requested < 0) or not _owns(a, h):
		return
	# Home awards landings on LANDING -> BERTH. Abort the approach for
	# one tick so a tow cannot file a delivery or complete a flying exam.
	if f.mode == f.Mode.LANDING:
		f.landing.reset()
		f.autopilot.forget(f)
		f.mode = f.Mode.FLYING
		f.velocity = Vector3.ZERO
		f.throttle = 0.0
		return
	var port := destination(a)
	if a.hull > 0.0 and port != requested:
		requested = -1
		a.say(Log.t("Berth changed · Check again"))
		return
	if port < 0:
		if a.reply != Log.t("Rescue standing by · Pad occupied"):
			a.say(Log.t("Rescue standing by · Pad occupied"))
		return
	var wreck: bool = a.hull <= 0.0
	var course: int = a.arrival_target if a.route >= 0 else a.target
	_secure(a, h)
	f.reset(a.CATALOG[port].site)
	if h:
		h.store.berth = f.berth
	if wreck:
		a.hull = PATCH
	requested = -1
	# Keep the pilot's chart selection without resuming autopilot, spending
	# fuel, or consuming a stop on the planned itinerary.
	if course >= 0 and course != port and course < a.CATALOG.size() and a.CATALOG[course].has("site"):
		if a.CATALOG[course].sector == a.sector:
			a.select(course)
		else:
			a.plot(course, true)
	receipt = Log.record(a, port, wreck)
	_radio = Log.lines(a, receipt)
	_heard = 0
	# No commercial service or settlement here. On failure the last
	# checkpoint can resume this return, with no receipt to redeem twice.
	_save_failed = a.save_campaign.is_valid() and not a.save_campaign.call()
	a.reply_time = 0.0
	announce(a)


# Resume unread facts in the current language after the normal voyage
# restore. Retire the prompt on departure or service, keeping the receipt.
func announce(a) -> void:
	if _heard < 0 or not a.f:
		return
	if a.f.mode != a.f.Mode.BERTH or a.Regions.BERTH_CONTACT[a.f.berth] != receipt.port:
		_heard = -1
		return
	var h = a.f.get_parent()
	if h and (h.computer.visible or h.dock.visible or h.paused):
		return
	var on_foot: bool = h != null and not h.walker.seated
	if (h.message_time if on_foot else a.reply_time) > 0.0:
		return
	if not Log.current(a, receipt):
		_heard = -1
		return
	if _radio.is_empty():
		_radio = Log.lines(a, receipt)
	if _heard >= _radio.size():
		_heard = -1
		return
	# A temporary warning is not a line of the saved receipt.
	var line := _radio[_heard]
	if _save_failed:
		line = Log.t("Tow complete · Save failed · Retry from Home")
		_save_failed = false
	else:
		_heard += 1
		if _heard == _radio.size():
			_heard = -1
	if on_foot:
		h.notify(line)
	else:
		a.say(line)
