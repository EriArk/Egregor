# SPDX-License-Identifier: GPL-3.0-or-later
extends RefCounted
## Captain charters only. The public timetable has its own per-seat fare.
## V1 is a station-to-station agreement. The receiver funds it in full.
const R = preload("../egregore_regions.gd")
const Cruise = preload("../haul/cruise.gd")
const Work = preload("../haul/work.gd")
const Bill = preload("../ship_service/bill.gd")
const Lang = preload("../game_language.gd")

# Versioned signature time (the clock starts at consent, never on view).
const SIGNED := "charter_v1"
const MIN_GROUP := 250
const BERTH := 24
const ENTRY := Vector3(0, 6, 700)
const JUMP := 22
const CROSSING := 7
const RATE := [100, 80, 70, 60]


static func t(source: String) -> String:
	return Lang.t(source, "passenger-income")


static func legacy(run: Dictionary) -> int:
	return int(run.seats) * (4 + ceili(float(run.duration) / 60.0))


static func leg(origin: int, dest: int) -> Dictionary:
	if origin == dest or not R.services_hulls(origin) or not R.services_hulls(dest):
		return {}
	var a: Dictionary = R.CONTACTS[origin]
	var b: Dictionary = R.CONTACTS[dest]
	if a.kind != "station" or b.kind != "station":
		return {}
	var jump: bool = a.sector != b.sector
	if jump and not R.linked(a.sector, b.sector):
		return {}
	var delta: Vector3 = b.p - (ENTRY if jump else a.p)
	var span := Vector2(delta.x, delta.z).length()
	var seconds := Cruise.seconds(span) if (delta + Vector3.UP * 70).length() >= 180.0 else 0.0
	var burn := seconds * Cruise.FULL + (JUMP if jump else 0)
	if burn + 1.0 > Bill.CAPACITY:
		return {}
	return {"fuel": burn, "cost": Bill.fuel_price(Bill.CAPACITY - burn, Bill.CAPACITY),
			"seconds": ceili(seconds) + BERTH + (CROSSING if jump else 0)}


# A standard hull returns empty. No return charter, shortcut, bonus or
# player time is assumed. Round each refill at its own actual service stop.
static func estimate(run: Dictionary) -> Dictionary:
	var outbound := leg(run.origin, run.dest)
	var empty := leg(run.dest, run.origin)
	if outbound.is_empty() or empty.is_empty():
		return {}
	var handling := 12 + 3 * int(run.seats)
	var target := int(outbound.seconds) + handling
	if target > run.duration:
		return {}
	var seconds := target + int(empty.seconds)
	var cost := int(outbound.cost) + int(empty.cost)
	# The lowest existing trust band must still cover the two refills.
	var floor_pay := ceili(float((cost + 1) * 100) / RATE.back())
	var work := Work.ordinary(seconds)
	var base := maxi(MIN_GROUP, maxi(cost + work, floor_pay))
	return {"base": 5 * ceili(base / 5.0), "fuel": outbound.fuel, "return_fuel": empty.fuel,
			"cost": cost, "seconds": seconds, "slack": int(run.duration) - target}


static func base(run: Dictionary) -> int:
	return int(estimate(run).get("base", 0))
