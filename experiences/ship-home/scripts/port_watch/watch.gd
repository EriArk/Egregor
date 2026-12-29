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


func clear() -> void:
	if job.is_empty():
		return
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
	return Orders.LINES[job]


func point() -> int:
	return order().path[leg]


func final_leg() -> bool:
	return leg == order().path.size() - 1


func book(h, key: String) -> bool:
	if job != "" or not Orders.LINES.has(key) or not Orders.available(h, key).is_empty():
		return false
	var f = h.flight
	var origin: int = Orders.LINES[key].path.front()
	if f.mode != f.Mode.BERTH or f.berth != h.store.berth or R.BERTH_CONTACT[f.berth] != origin \
			or f.avionics.sector != R.CONTACTS[origin].sector or f.avionics.world.record.marks.has(Orders.PREFIX + key):
		return false
	_stamp = Orders.Identity.local(h)
	_model = f.hull_type
	job = key
	leg = 1
	return true


func _retained(h) -> bool:
	var f = h.flight
	var w = f.avionics.world
	if Orders.Identity.local(h) != _stamp or f.hull_type != _model or not h.store.pilot.course.graduated \
			or order().seats > w.seat_limit or w.record.marks.has(Orders.PREFIX + job) \
			or f.expedition.away() or f.expedition.pending >= 0 or Orders.other_work(h):
		return false
	if not _started:
		return f.berth == h.store.berth and R.BERTH_CONTACT[f.berth] == order().path.front()
	return h.walker.seated and not h.walker.helm_transfer.active and not f.autopilot.active() \
		and not h.fighter.active and not h.eva.active and not f.avionics.plant.deployed


# Called by the host before flight, also when EVA/Kite would skip Flight.tick.
# Return true once to remove riders, including after an external Sortie.clear.
func check(f) -> bool:
	if job != "" and (not _retained(f.get_parent()) or (not _started and f.mode != f.Mode.BERTH)):
		clear()
	if _started and job == "crew_returned" and f.avionics.hull < _hull:
		_hull_lost = true
	# Jackal and a local raid share ID 24 in Cinder. The encounter
	# clock and recipient also restart on a sector/room change. A pair
	# of evasive actions must belong to the same pass.
	if job != "" and point() == R.JACKAL:
		var a = f.avionics
		if a.raid.active(a) or a.sector != R.CONTACTS[R.JACKAL].sector or a.hostile_id != R.JACKAL \
				or a.watch.turn < _last_turn or a.disabled_time > 0 or a.cruise or a.transit > 0 \
				or (engaged and a.incoming <= 0 and a.range_to(R.JACKAL) > 520.0):
			engaged = false
			defence = 0
			_last_turn = -1
			flown = 0.0
	var sync := _dirty
	_dirty = false
	return sync


static func group(w, key: String) -> Array:
	var seats := []
	var plan: Dictionary = Orders.LINES[key]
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
			or w.record.marks.has(Orders.PREFIX + job) or w.passengers() > 0 or order().seats > w.seat_limit:
		return []
	return group(h.flight.avionics.world, job)


func _aboard(h) -> bool:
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


func _next() -> void:
	leg += 1
	flown = 0.0
	cleared = false
	engaged = false


# Only the collision-checked manual displacement, before Flight commits it.
# A jump, a map pin or a moving target cannot supply the pilot's metres.
func fly(f, start: Vector3, finish: Vector3) -> void:
	if not _started or f.mode != f.Mode.FLYING or f.autopilot.active():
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
			flown += inward
			if flown >= 8.0 and distance < 400.0:
				engaged = true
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
func defend(f, evaded: bool) -> void:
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
	handover.clear()
	var problem := _verdict(h, contact)
	if problem != "":
		handover.text = Orders.title(job) + " · " + problem
		return
	var w = h.flight.avionics.world
	var key := Orders.PREFIX + job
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
	w.report(R.JACKAL if line.has("quiet") else contact.target, _bulletin(line, contact.target))
	handover.text = Orders.title(job) + " · " + Orders.outcome(job)
