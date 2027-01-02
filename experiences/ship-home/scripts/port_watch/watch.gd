# SPDX-License-Identifier: GPL-3.0-or-later
extends RefCounted
## One optional rider group. The captain, flight and fare manifests never
## belong to this object. No active assignment is serialised.
const Orders = preload("orders.gd")
const Guide = preload("guide.gd")
const R = Orders.R
const INTERCEPT := 1
const EVADE := 2
const DISABLED := 4
const PREFIX := "watch-"
const RECOVERY := "fleet_recovery"
var job := ""
var handover := {}
var slowed := false
var leg := 0
var cleared := false
var defence := 0
var flown := 0.0
var engaged := false
var _stamp := []
var _model := ""
var _started := false
var _hull := 0.0
var _hull_lost := false
var _last_turn := -1
var _dirty := false
var _commission := Orders.Commission.new()
var _previous := -1
var _start := {}
var _roles := []
var _helpers := {}
var _wing_id := 0
var _wing_peer := ""
var _return_by := -1


func covers_jackal() -> bool:
	return _started and order().has("quiet")


func _wing(h):
	var f = h.flight
	if not covers_jackal() or not f.avionics.plant.deployed or f.avionics.plant.fighter <= 0:
		return null
	if h.fighter.active and not h.fighter.crew_remote and h.fighter.flight_sector == f.avionics.sector:
		return h.fighter
	var wing = h.crew.get("wing")
	if wing and wing.active and wing.crew_remote and wing.flight_sector == f.avionics.sector:
		return wing
	return null


# Station IDs are live visit IDs, never owners of personal wallets. Only
# count a contribution by the same station holder as at takeoff. The
# captain's single contract cannot mint copies on other clients.
func _station(h, slot: int, peer: String) -> bool:
	if _roles.is_empty() or peer == "" or peer != _roles[slot] or peer == _roles[0]:
		return false
	return h.crew.duties(h.crew.roles)[slot] == peer


func wing_disabled(f) -> void:
	if not _patrol(f) or f.avionics.disabled_time <= 0 or f.avionics.npc_shield > 0:
		return
	var h = f.get_parent()
	var wing = _wing(h)
	if not wing:
		return
	var peer: String = h.crew.roles[3] if wing.crew_remote else ""
	if wing.crew_remote and not _station(h, 3, peer):
		return
	_wing_id = wing.get_instance_id()
	_wing_peer = peer
	disabled(f)


func recover(wing) -> void:
	if _wing_id == 0 or wing.get_instance_id() != _wing_id or not wing.active or not wing.returning:
		return
	var h = wing.home
	if _wing(h) != wing or not _retained(h) or (wing.crew_remote and not _station(h, 3, _wing_peer)):
		return
	_helpers.kite = true
	_wing_id = 0
	_wing_peer = ""


func clear() -> void:
	if job.is_empty():
		return
	_commission.release()
	_previous = -1
	_start = {}
	_roles = []
	_helpers = {}
	_wing_id = 0
	_wing_peer = ""
	_return_by = -1
	_dirty = true
	job = ""
	handover = {}
	slowed = false
	leg = 0
	cleared = false
	defence = 0
	flown = 0.0
	engaged = false
	_stamp = []
	_model = ""
	_started = false
	_hull = 0.0
	_hull_lost = false
	_last_turn = -1


func order() -> Dictionary:
	return Orders.jobs[job]


func point() -> int:
	return order().path[leg]


func final_leg() -> bool:
	return leg == order().path.size() - 1


func book(h, key: String) -> bool:
	if job != "" or not Orders.jobs.has(key) or not Orders.available(h, key).is_empty():
		return false
	var f = h.flight
	var origin: int = Orders.jobs[key].path.front()
	if f.mode != f.Mode.BERTH or f.berth != h.store.berth or R.BERTH_CONTACT[f.berth] != origin \
			or f.avionics.sector != R.CONTACTS[origin].sector:
		return false
	var rate := Orders.Rates.quote(key)
	if not rate.is_empty() and not _commission.reserve(f.avionics.world, "combat/port/" + key, rate):
		return false
	_previous = f.avionics.world.record.marks.get(Orders.PREFIX + key, -1)
	_stamp = Orders.Identity.local(h)
	_model = f.hull_type
	job = key
	leg = 1
	return true


func _retained(h) -> bool:
	var f = h.flight
	var w = f.avionics.world
	if Orders.Identity.local(h) != _stamp or f.hull_type != _model or not h.store.pilot.course.graduated \
			or order().seats > w.seat_limit or w.record.marks.get(Orders.PREFIX + job, -1) != _previous \
			or f.expedition.away() or f.expedition.pending >= 0 or Orders.other_work(h, job):
		return false
	if job == Orders.Rates.RESCUE and (w.replays.has(w.Replay.LARK) or w.rescue_story == "declined"):
		return false
	if not _started:
		return f.berth == h.store.berth and R.BERTH_CONTACT[f.berth] == order().path.front()
	return h.walker.seated and not h.walker.helm_transfer.active and not f.autopilot.active() \
		and not h.eva.active and ((not h.fighter.active and not f.avionics.plant.deployed) or _wing(h) != null)


# Called by the host before flight, also when EVA/Kite would skip Flight.tick.
# Return true once to remove riders, including after an external Sortie.clear.
func check(f) -> bool:
	if job != "" and (not _retained(f.get_parent()) or (not _started and f.mode != f.Mode.BERTH)):
		clear()
	if _started and job == Orders.Rates.RESCUE and not final_leg() and f.avionics.world.rescue_story == "aboard":
		_next()
	if _started and f.avionics.hull < _hull:
		_hull_lost = true
	# Jackal and a local raid share ID 24 in Cinder. The encounter
	# clock and recipient also restart on a sector/room change. A pair
	# of evasive actions must belong to the same pass.
	if job != "" and point() == R.JACKAL:
		var a = f.avionics
		if a.raid.active(a) or a.sector != R.CONTACTS[R.JACKAL].sector or a.hostile_id != R.JACKAL \
				or a.watch.turn < _last_turn or a.disabled_time > 0 or a.cruise or a.transit > 0 \
				or (engaged and a.incoming <= 0 and a.range_to(R.JACKAL) > 520.0 \
				and (a.world.now > _return_by or a.range_to(R.JACKAL) > 720.0)):
			engaged = false
			defence = 0
			_last_turn = -1
			_return_by = -1
			flown = 0.0
	var sync := _dirty
	_dirty = false
	return sync


static func group(w, key: String) -> Array:
	if key == Orders.Rates.RESCUE:
		return []
	var seats := []
	var plan: Dictionary = Orders.jobs[key]
	var role := Orders.t("Lookout") if plan.has("quiet") else Orders.t("Navigator")
	for i in plan.seats:
		seats.append(w.Service.member(PREFIX + key, role if i == 0 else Orders.t("Flight technician"), i))
	return seats


func roster(h) -> Array:
	_dirty = false
	# store.saved can run inside the pilot's own write guard. A visual
	# refresh must not treat that guard as a transfer of the helm.
	var w = h.flight.avionics.world
	if job == "" or w.get_instance_id() != _stamp[3] or h.store.get_instance_id() != _stamp[4] \
			or not h.store.pilot or h.store.pilot.get_instance_id() != _stamp[2] \
			or w.record.marks.get(Orders.PREFIX + job, -1) != _previous or w.passengers() > 0 or order().seats > w.seat_limit:
		return []
	return group(h.flight.avionics.world, job)


func _aboard(h) -> bool:
	if job == Orders.Rates.RESCUE:
		return true # Only the story itself can embark and deliver these two people.
	for i in order().seats:
		var id := PREFIX + job + "/" + str(i)
		var rider: Variant = h.passengers.guests.get(id)
		if not rider is Dictionary or rider.get("id") != id:
			return false
	return true


func launch(f) -> void:
	if job == "":
		return
	var h = f.get_parent()
	if _started or not _retained(h) or not _aboard(h) or not Orders.allowed(h, job) \
			or f.autopilot.active() or h.walker.helm_transfer.active:
		clear()
		return
	_started = true
	_hull = f.avionics.hull
	if not _commission.rate.is_empty():
		_start = Orders.Rates.reading(f.avionics)
		if h.crew.get("roles"):
			_roles = h.crew.duties(h.crew.roles)


func _next() -> void:
	leg += 1
	flown = 0.0
	cleared = false
	engaged = false


# Only the collision-checked manual displacement, before Flight commits it.
# A jump, a map pin or a moving target cannot supply the pilot's metres.
func fly(f, start: Vector3, finish: Vector3) -> void:
	if not _started or job == Orders.Rates.RESCUE or f.mode != f.Mode.FLYING or f.autopilot.active():
		return
	var step := finish - start
	if start != f.location or step.length_squared() > 100.0 or step.dot(f.velocity) <= 0:
		return
	var id := point()
	if final_leg() and (job != "convoy_protected" or slowed):
		return
	var a = f.avionics
	if a.sector != R.CONTACTS[id].sector or a.target != id or a.transit > 0 or a.charge > 0 \
			or a.route >= 0 or f.autopilot.mark_sector >= 0 or a.cruise or a.raid.pulling:
		flown = 0.0
		return
	var centre: Vector3 = a.position_of(id)
	var distance := finish.distance_to(centre)
	var inward := start.distance_to(centre) - distance
	if id == 2 and not final_leg():
		if a.permit == id and f.landing.issued == R.BERTH_CONTACT.find(id) and distance <= 600.0:
			cleared = true
		if cleared and inward < 0.0 and distance > a.HAIL_RANGE + 25.0 and a.permit != id and f.landing.issued < 0:
			_next()
		return
	if id == R.JACKAL:
		if engaged or a.raid.active(a) or a.disabled_time > 0 or a.hostile_id != id or not a.enabled[2]:
			return
		if distance < 510.0 and inward > 0.0 and f.velocity.length() >= 1.0:
			# An escort may come under fire during the eight-metre approach.
			# Ignore missiles already inbound at the first measured step.
			# defend() still requires a successful response after engagement.
			var escort: bool = job in ["convoy_protected", "crew_returned", "corridor_secured"]
			if escort and flown == 0.0:
				_last_turn = a.watch.turn
			flown += inward
			if flown >= 8.0 and distance < 400.0:
				engaged = true
				if not escort or a.incoming <= 0.0:
					_last_turn = a.watch.turn
		return
	if id == 7 and not a.enabled[2]:
		return
	var outer := Guide.outer(id)
	if distance > outer or inward < -0.001:
		flown = 0.0
		return
	if inward <= 0.0 or distance < outer - 110.0 or f.velocity.length() > Guide.limit(id) \
			or (-f.attitude.z).dot(finish.direction_to(centre)) < 0.70:
		return
	flown += inward
	if flown >= Guide.TRAVEL:
		if final_leg():
			slowed = true
		else:
			_next()


func _patrol(f) -> bool:
	if not _started or not engaged or point() != R.JACKAL or f.mode != f.Mode.FLYING:
		return false
	var a = f.avionics
	var h = f.get_parent()
	return a.sector == R.CONTACTS[R.JACKAL].sector and a.hostile_id == R.JACKAL and not a.raid.active(a) \
		and a.watch.available(a) and _retained(h) and _aboard(h)


# Called exclusively inside the successful countermeasure / breakaway
# branches, before incoming is cleared. A shield hit is not a defence.
func defend(f, evaded: bool, operator := "") -> void:
	if not _patrol(f):
		return
	var a = f.avionics
	var me: String = a.sky.pilot() if a.sky else "solo"
	if a.disabled_time > 0 or a.watch.recipient != me or me == "" or a.watch.heard != a.watch.turn \
			or a.watch.turn <= _last_turn or not a.evade_point.is_finite() \
			or not a.incoming_from.is_equal_approx(R.ORIGINS[a.sector] + a.watch.bearing):
		return
	if evaded:
		if a.evade_point.distance_to(f.location) <= 84.0:
			return
	elif a.incoming <= 0.0 or a.blocker("defend") != "":
		return
	_last_turn = a.watch.turn
	# A real interception or breakaway earns a short return window.
	# Crossing the perimeter on its own never supplies a defence.
	_return_by = a.world.now + 8
	if not evaded and _station(f.get_parent(), 2, operator):
		_helpers.engineer = true
	if job == Orders.Rates.HUNT:
		return
	defence |= EVADE if evaded else INTERCEPT
	if job != "corridor_secured" or defence == (INTERCEPT | EVADE):
		_next()


# Sortie has already verified the local final blow and excluded remote wings.
func disabled(f) -> void:
	if _patrol(f) and f.avionics.disabled_time > 0 and f.avionics.npc_shield <= 0:
		defence |= DISABLED
		_next()


func guide(f) -> String:
	return Guide.line(self, f) if _started else Guide.approach(f)


func _verdict(h, contact: Dictionary) -> String:
	if not _started or not _retained(h) or not _aboard(h) or not Orders.allowed(h, job):
		return Orders.t("Watch cancelled")
	if _wing_id != 0 or h.flight.avionics.plant.deployed:
		return Orders.Rates.t("Kite did not return")
	if not final_leg() or point() != contact.target or (job == "convoy_protected" and not slowed):
		return Orders.t("Route incomplete")
	if order().has("quiet") and defence == 0:
		return Orders.t("Route incomplete")
	if job == "damaged_return" and contact.hull < _hull:
		return Orders.t("Hull damaged")
	if job == "crew_returned" and (_hull_lost or minf(contact.hull, h.flight.avionics.hull) < _hull):
		return Orders.t("Hull damaged")
	if Orders.track(job) == "pilot":
		if not contact.manual or (job != "damaged_return" and not contact.precise):
			return Orders.t("Approach outside limits")
		if job == "blind_approach" and not contact.instruments:
			return Orders.t("Instrument approach missing")
	return ""


# RegionDirector saves bulletins in the original language.
static func _bulletin(line: Dictionary, target: int) -> String:
	return "%s · %s → %s · %s" % [line.title, R.CONTACTS[line.path.front()].name,
			R.CONTACTS[target].name, "Freight watch · %d s" % line.quiet if line.has("quiet") else "Approach checked"]


# The caller has verified the physical lock and owns the entire world
# snapshot. Hold the result only for the receipt of this save attempt.
func collect(h, contact: Dictionary, out) -> void:
	if job == "":
		return
	var a = h.flight.avionics
	var w = a.world
	var key := Orders.PREFIX + job
	# Preserve the result on the same physical lock. A failed write
	# restores the previous mark and permits exactly that return to retry.
	if handover.has("result") and w.record.marks.get(key, -1) != _previous:
		return
	handover.clear()
	var problem := _verdict(h, contact)
	if problem != "":
		handover.text = Orders.title(job) + " · " + problem
		return
	if job == Orders.Rates.RESCUE and (w.rescue_story != "delivered" or not w.record.marks.has("lark") \
			or not out.has_result("evacuation_finished")):
		handover.text = Orders.t("Route incomplete")
		return
	var paid := 0
	if not _commission.rate.is_empty():
		var clean: bool = not _hull_lost and minf(contact.hull, a.hull) >= _hull and contact.precise and contact.manual
		paid = _commission.transfer(w, clean)
		if paid <= 0:
			handover.text = Orders.Rates.t("Council funds unavailable. Try again later.")
			return
		handover.result = Orders.Rates.result(_start, Orders.Rates.reading(a), paid)
		handover.result.helpers = _helpers.duplicate()
	w.record.marks[key] = w.now
	var line := order()
	if line.has("quiet"):
		w.pirate_quiet_until = maxi(w.pirate_quiet_until, w.now + line.quiet)
		out.earn("ship_screened", key)
		# The two riders reached their assigned port after the required defence.
		# A normal crossing may already have proved the same result in combat.
		if job in ["convoy_protected", "crew_returned", "corridor_secured"] and not out.has_result(job):
			out.earn(job, key)
		# The single-lookout patrol returns to its departure pad. Only Sortie's
		# confirmed local disable can earn an interception on that circuit.
		if job == "threat_intercepted" and (defence & DISABLED) != 0:
			out.earn("threat_intercepted", key)
	elif job == RECOVERY:
		# Same-port returns have no ordinary inter-port leg in Sortie.
		out.earn(RECOVERY, key)
	if job != Orders.Rates.RESCUE:
		w.report(R.JACKAL if line.has("quiet") else contact.target, _bulletin(line, contact.target))
	handover.text = Orders.title(job) + " · " + Orders.outcome(job)
	if paid > 0:
		handover.text += " · " + Orders.Rates.t("+%d cr") % paid
