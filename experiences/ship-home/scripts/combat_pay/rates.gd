# SPDX-License-Identifier: GPL-3.0-or-later
extends RefCounted
## Fixed jobs. Only the standard loadout and route set the offer. Actual
## wear, loot, time spent waiting and self-inflicted damage never raise it.
const Work = preload("../haul/work.gd")
const Bill = preload("../ship_service/bill.gd")
const L = preload("../game_language.gd")
const HUNT := "jackal_hunt"
const RESCUE := "lark_pickup"
const HELP := "assist"
const PAIRS := ["party_guarded", "expedition_protected", "hazard_dispersed", "flow_balanced"]
const SPECIALISTS := ["air_defence", "retreat_covered", "spell_combined", "ward_held"]


static func t(source: String) -> String:
	return L.t(source, "combat-pay")


# Seconds include the run home or onward to service. Interception costs
# six seconds of emitter cooldown, never a round from the missile rack.
# Suit work is timed only where the team actually goes outside.
static func _rate(outbound: int, home: int, risk: int, fuel: int, missiles: int,
		intercepts: int, hull: int, kite: int, suit: int = 0) -> Dictionary:
	var seconds := outbound + home + 6 * intercepts
	var service := Bill.repair_price([(100 - hull) * Bill.PART, (100 - kite) * Bill.PART])
	var supplies := Bill.fuel_price(0., fuel) + missiles * Bill.MISSILE_PRICE + service
	var wage := Work.urgent(seconds, risk, suit)
	var base := ceili((wage + supplies) / 50.) * 50
	return {"base": base, "max": base + ceili(base / 1000.) * 50,
			"seconds": seconds, "risk": risk, "missiles": missiles, "supplies": supplies}


static func quote(job: String) -> Dictionary:
	match job:
		HUNT:
			return _rate(160, 90, 3, 16, 2, 2, 14, 8)
		"threat_intercepted":
			return _rate(135, 80, 2, 14, 1, 1, 8, 4)
		"convoy_protected":
			return _rate(275, 140, 3, 32, 2, 1, 14, 6)
		"crew_returned":
			return _rate(390, 120, 4, 48, 2, 2, 0, 10)
		"corridor_secured":
			return _rate(505, 145, 4, 68, 2, 3, 18, 12)
		RESCUE:
			return _rate(230, 105, 2, 30, 0, 0, 4, 0)
		HELP:
			return _rate(32, 28, 1, 0, 0, 0, 0, 0, 60)
	if job in PAIRS:
		return _rate(50, 45, 3, 0, 0, 0, 0, 0, 95)
	if job in SPECIALISTS:
		return _rate(40, 35, 2, 0, 0, 0, 0, 0, 75)
	return {}


static func offer(rate: Dictionary) -> String:
	return t("Council · %d–%d cr") % [rate.base, rate.max]


# Internal comparison only. A mission that starts with damage pays for
# neither a full tank nor old wear. No service, loot or stipend is issued.
static func reading(a) -> Dictionary:
	if a.get("fuel") == null or a.get("missiles") == null or not a.plant.get("health"):
		return {}
	return {"fuel": a.fuel, "missiles": a.missiles, "parts": Bill.condition(a)}


static func result(before: Dictionary, after: Dictionary, paid: int) -> Dictionary:
	if before.is_empty() or after.is_empty():
		return {"paid": paid}
	var fuel := Bill.fuel_price(after.fuel, before.fuel)
	var rack := maxi(0, int(before.missiles) - int(after.missiles)) * Bill.MISSILE_PRICE
	var wear := maxi(0, Bill.repair_price(after.parts) - Bill.repair_price(before.parts))
	return {"paid": paid, "fuel": fuel, "rearm": rack, "repair": wear, "net": paid - fuel - rack - wear}
