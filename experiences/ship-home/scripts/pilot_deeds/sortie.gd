# SPDX-License-Identifier: GPL-3.0-or-later
extends RefCounted
## Transient evidence for ONE departure. No time-driven sampler, no reference
## back to the scene. Only a confirmed physical lock can close the flight.
const Identity = preload("identity.gd")
const Receipts = preload("receipts.gd")
var watch := preload("../port_watch/watch.gd").new()
var _stamp := []
var _origin := -1
var _sector := -1
var _hull := 0.0
var _panel := -1
var _contact := {}
var _docked := false
var _threat := ""
var _ambush := false
var _kite := false
var _recovered := false
var _relief := {}


func clear() -> void:
	watch.clear()
	_reset_evidence()


func _reset_evidence() -> void:
	_stamp = []
	_origin = -1
	_sector = -1
	_hull = 0.0
	_panel = -1
	_contact = {}
	_docked = false
	_threat = ""
	_ambush = false
	_kite = false
	_recovered = false
	_relief = {}


func depart(f) -> void:
	# A booking belongs to this departure only. Flight.reset still drops it.
	_reset_evidence()
	var h = f.get_parent()
	var stamp := Identity.local(h)
	if stamp.is_empty() or h.flight != f or not h.store.pilot.course.graduated \
			or f.mode != f.Mode.DEPARTING or not h.walker.seated or not h.store.recall.is_empty():
		watch.clear()
		return
	_stamp = stamp
	_origin = f.berth
	_sector = f.avionics.sector
	_hull = f.avionics.hull
	watch.launch(f)


func _same(f) -> bool:
	if _stamp.is_empty() or _docked or f.berth != _origin:
		return false
	var h = f.get_parent()
	if Identity.local(h) != _stamp or h.flight != f:
		clear()
		return false
	return true


# Called after an actual shield/hull transition, only on disabling the attacker.
# A remote wing uses the same Avionics entry point as the captain's Kite.
func intercept(f, local: bool, power: float, before: float) -> void:
	if not local or before <= 0 or power <= 0 or not _same(f) or f.mode != f.Mode.FLYING:
		return
	var a = f.avionics
	var h = f.get_parent()
	var wing: bool = power in [9.0, 14.0]
	if a.disabled_time <= 0 or a.npc_shield > 0 or a.hostile_id < 0 \
			or (a.hostile_id != a.Regions.JACKAL and (not a.raid.active(a) or a.raid.hull > 0)):
		return
	if wing:
		watch.wing_disabled(f)
		if not h.fighter.active or h.fighter.crew_remote or not a.plant.deployed:
			return
		_kite = true
	elif not h.walker.seated or f.autopilot.active():
		return
	if not wing:
		watch.disabled(f)
	_threat = "%d/%d" % [a.sector, a.hostile_id]
	_ambush = _ambush or a.raid.active(a)


func recover(wing) -> void:
	watch.recover(wing)
	if not _kite or wing.crew_remote or not wing.returning or not wing.active:
		return
	var f = wing.home.flight
	if _same(f) and wing == wing.home.fighter and f.avionics.plant.deployed \
			and wing.flight_sector == f.avionics.sector and f.avionics.plant.fighter > 0:
		_recovered = true
	_kite = false


# The captain's assistance path calls this immediately after a successful
# transfer, while the exact distress case is still the newest receipt.
func assisted(f, id: int, fuel_before: float, started: int) -> void:
	if not _same(f) or id < 0 or started < 0 or not f.get_parent().walker.seated:
		return
	var a = f.avionics
	var w = a.world
	if a.assisting != id or a.target != id or a.transfer_time < 5 or w.record.recent.is_empty() \
			or not is_equal_approx(a.fuel + 2, fuel_before) or w.phase_of(id) == "distress":
		return
	var row: Dictionary = w.record.recent.back()
	if row.track == "aid" and row.role == "engineer" and row.origin == id and row.actor == "owner" \
			and row.id == "aid/%d/%d" % [id, started] and row.at == w.now and row.units == 1:
		# Bounded by the region's ships. A later rescue of one ship replaces
		# its pending case until a port is reached.
		_relief[id] = row.id


func approach(f) -> void:
	_contact = {}
	_panel = -1
	if not _same(f) or f.landing.method != "manual":
		return
	var h = f.get_parent()
	if h.instruments.page == "Landing" and not f.guidance.simple and h.walker.seated:
		_panel = f.landing.site


func contact(f) -> void:
	_contact = {}
	if not _same(f):
		return
	var land = f.landing
	var a = f.avionics
	var h = f.get_parent()
	if land.stage != land.CAPTURE or f.mode != f.Mode.LANDING or land.site != f.destination \
			or land.site < 0 or land.site >= f.Regions.BERTH_CONTACT.size() or land.supports.size() != 4 \
			or not land._contact_error(f).is_empty() or a.hull <= 0 or not h.walker.seated \
			or h.walker.helm_transfer.active or f.autopilot.active():
		return
	var target: int = f.Regions.BERTH_CONTACT[land.site]
	var station: bool = a.CATALOG[target].kind == "station"
	if target != a.target or (station and a.permit != target):
		return
	var manual: bool = land.method == "manual" and not f.assisted_approach
	var precise: bool = land.offset.slide(Vector3.UP).length() <= 0.20 \
			and f.velocity.slide(Vector3.UP).length() <= 0.30 and absf(f.velocity.y) <= 0.85
	_contact = {"site": land.site, "target": target, "manual": manual, "station": station,
			"precise": precise, "hull": a.hull, "instruments": _panel == land.site and not f.guidance.simple
			and land.issued == land.site and _sector != a.sector}


# Called in Flight.reset BEFORE clearing Landing. Load, recall, teleport,
# interrupted clamping and network placement may also call Flight.reset.
func reset_at(f, site: int) -> void:
	var land = f.landing
	if not _same(f) or _contact.get("site", -1) != site or site < 0 or f.mode != f.Mode.LANDING \
			or land.site != site or land.stage != land.CAPTURE or land.lock_time < 0.26 \
			or land.offset.length() >= 0.012 or f.velocity.length() >= 0.10:
		clear()
		return
	_docked = true


func collect(h, out: Receipts) -> void:
	var f = h.flight
	if not _docked or _stamp.is_empty() or Identity.local(h) != _stamp or not h.store.recall.is_empty() \
			or f.mode != f.Mode.BERTH or f.berth != _contact.site or f.berth != h.store.berth \
			or f.Regions.BERTH_CONTACT[f.berth] != _contact.target or f.avionics.hull <= 0:
		return
	for id in _relief:
		out.earn("aid_delivered", _relief[id])
		out.earn("dock_drive", _relief[id])
	if f.berth != _origin:
		_crossing(f, out)
	# Keep the existing route identity when the same landing also closes a watch.
	watch.collect(h, _contact, out)


func _crossing(f, out: Receipts) -> void:
	var route := "leg/%d/%d" % [_origin, f.berth]
	# No credit for empty automated laps. Same skill on the same route
	# is not new. A paid transfer already has its own independent proof.
	if _contact.manual:
		if _contact.station and _contact.precise:
			out.earn("precision_dock", route)
		if not _contact.station or _contact.hull < 75.0:
			out.earn("hard_landing", route)
		if _contact.station and _contact.precise and _contact.instruments:
			out.earn("blind_approach", route)
		if _contact.hull < 75.0 and _contact.hull < _hull:
			out.earn("damaged_return", route)
	if _threat.is_empty():
		return
	var action := route + "/" + _threat
	out.earn("threat_intercepted", action)
	if _ambush or _sector != f.avionics.sector:
		out.earn("corridor_secured", action)
	if out.has_result("evacuation_finished") or out.has_result("passengers_arrived"):
		out.earn("crew_returned", action)
		out.earn("convoy_protected", action)
	if _recovered and _contact.station and not f.avionics.plant.deployed and f.avionics.plant.fighter > 0:
		out.earn("fleet_recovery", action)
