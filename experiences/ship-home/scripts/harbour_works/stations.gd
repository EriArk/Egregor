# SPDX-License-Identifier: GPL-3.0-or-later
extends RefCounted
## The contacts are the exposed faces of the actual island equipment.
## The return trip uses Fixtures' walking radii, never reach through a floor.
const Works = preload("settings.gd")
const Bill = preload("../city_freight/waybill.gd")
const Lane = preload("../city_freight/lane.gd")
const Shed = preload("../city_works/works.gd")
const Park = preload("../city_power/park.gd")
const Bank = Park.Reserve
const Water = Park.Waterworks
const Outfit = preload("../school_suit/outfit.gd")
const Language = preload("../game_language.gd")
const SCANNER := "ship-field-scanner"
const ROUTES := {
	"ore_sorted": ["intake", "press"],
	"order_milled": ["middle", "press"],
	"shaft_secured": ["west", "east"],
	"plant_restarted": ["meter", "intake", "press"],
	"dock_drive": ["intake", "breaker"],
	"load_repair": ["meter", "breaker", "switch"],
	"plant_commissioned": ["valve", "meter"],
	"grid_restored": ["bank_a", "bank_b", "meter"]
}
const LABELS := {
	"intake": "Open terminal 04", "press": "Press display", "middle": "Centre pin",
	"west": "West end pin", "east": "East end pin", "meter": "Load meter",
	"breaker": "Copper breaker", "switch": "Teal breaker", "valve": "Red valve",
	"bank_a": "West battery", "bank_b": "East battery", "fastener": "Gallery joint"
}


static func t(source: String) -> String:
	return Language.t(source, "harbour-works")


static func label(id: String) -> String:
	return t(LABELS[id])


static func point(id: String) -> Vector3:
	match id:
		"intake": return Lane.panel(3) + Vector3.FORWARD * .18
		"press": return Shed.REPORT_FACE + Vector3(.405, .076, 0.)
		"fastener": return Shed.JOINT_FACE
		"middle", "west", "east":
			# Five pins at 405 mm spacing, from -2 to +2.
			var index := -2 if id == "west" else (2 if id == "east" else 0)
			return Shed.JOINT_FACE + Vector3(.405 * index, .175, .07)
		"meter": return Park.PANEL_FACE + Vector3.BACK * .245
		"bank_a", "bank_b": return Bank.BANKS[int(id == "bank_b")] + Bank.FASCIA
		# Reserve.mount, Kit.breaker_box and Waterworks._exchanger.
		"breaker", "switch":
			return Vector3(-98.296 if id == "breaker" else -82.47, 7.132, -20.628)
		"valve": return Water.STILL + Vector3(4.66, 1.112, .914)
	return Vector3.INF


static func finish(job: String) -> String:
	if job == "shaft_secured":
		return "fastener"
	return "press" if Works.track(job) == "industry" else "meter"


static func console(h) -> String:
	var isle = h.day.grounds()
	if not isle:
		return ""
	var feet: Vector3 = isle.origin.to_local(h.walker.global_position)
	for id: String in ["press", "fastener", "load_meter"]:
		if h.day.fixtures.reaches(id, feet):
			return "meter" if id == "load_meter" else id
	return ""


static func stamp(h) -> Array:
	var owner := Works.Identity.local(h)
	if owner.is_empty():
		return []
	var p = h.store.pilot
	if p != h.day.pilot or not p.course.graduated or not h.day.ashore() \
			or p.gear.in_range() or h.closing or h.transit_locked or h.suspended_for_focus \
			or h.walker.seated or h.riding or h.speech.visible or h.comms.visible \
			or Works.Duty.current(p.world) != p.career:
		return []
	var isle = h.day.grounds()
	if not isle or not p.world.get("harbour_works"):
		return []
	var works = p.world.harbour_works
	owner.append_array([isle.get_instance_id(), isle.origin.get_instance_id(),
			works.get_instance_id(), works.session])
	return owner


# No calls to the weather RNG, production, arrivals or autonomous carriers.
# Use the exact input frame from the last public meter update for both choices.
static func read(h) -> Dictionary:
	var p = h.store.pilot
	var w = p.world
	var grid = h.day.grounds().grid
	if grid.raw.is_empty() or grid._key != w.get_instance_id() or grid.raw.at > w.now \
			or w.now - grid.raw.at > 1:
		return {}
	var bill := Bill.new()
	bill.read(w, p.actor)
	if not bill.known:
		return {}
	var port: Dictionary = w.ports[str(Bill.HOME)]
	return {"raw": grid.raw.duplicate(), "docked": grid._dock, "arrivals": grid._flow.y,
		"stock": bill.available, "gap": bill.gap, "batches": bill.batches, "ready": bill.ready,
		"slots": bill.slots, "cast": Bill.Yard.cast_waiting(port), "due": port.batch_due,
		"now": w.now, "revision": w.harbour_works.revision}


static func bus(works: Works, frame: Dictionary) -> Dictionary:
	return works.feed(frame.raw, frame.docked, frame.arrivals)


static func line(frame: Dictionary) -> String:
	if frame.cast:
		return t("Plate mould waiting")
	if frame.slots == 0:
		return t("Output store full")
	if frame.ready:
		return t("Stock run ready")
	return t("Waiting for inputs")


static func observation(id: String, frame: Dictionary, live: Dictionary) -> String:
	match id:
		"intake": return t("Free · 01 × %d · 02 × %d") % [frame.stock.x, frame.stock.y]
		"press": return line(frame)
		"middle": return t("Centre · die datum")
		"west", "east": return t("Pin offset · %d mm") % roundi((point(id).x - point("middle").x) * 1000.)
		"meter": return t("Standby · %d kW") % roundi(live.reserve_kw)
		"breaker": return t("Yard · %d kW") % roundi(live.industry_kw)
		"switch": return t("Transit · %d kW") % roundi(live.mobility_kw)
		"valve": return t("Water · %d kW") % roundi(live.water_kw)
		_: return t("Bank · %d%%") % roundi(live.storage * 100.)
