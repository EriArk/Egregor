# SPDX-License-Identifier: GPL-3.0-or-later
extends RefCounted
## Rates in local credits per active second. The ordinary rate is the same
## standard hour as a local haul. Use planned work, not the player's clock.
## Urgent duty and time outside the hull are shared with the combat desk.
const ACTIVE_HOUR := 5400
const SECOND := ACTIVE_HOUR / 3600.0
const RESPONSE := 10
const HAZARD := 4
const SUIT := 2
const AIRLOCK_SECONDS := 40
const EVA_SPEED := 6.0


static func ordinary(seconds: int, qualifications := 0) -> int:
	return ceili(seconds * SECOND * (1 + qualifications))


static func urgent(seconds: int, hazards: int, outside: int) -> int:
	return seconds * (RESPONSE + HAZARD * hazards) + outside * SUIT


# Flight, service and on-site work occupy the same charter. Certification
# premiums cover the contracted work even when one pilot can do all of it.
# The emergency tariff already covers both hazards of a rescue flight
# (boarding a wreck and evacuating survivors).
static func commission(travel: int, berths: int, field: int, qualifications: int,
		outside: int, fuel: int, route_risk: int, rescue := false) -> Dictionary:
	var active := travel + berths + field
	var duty := urgent(active, 2, outside) if rescue else ordinary(active, qualifications) + outside * SUIT
	return {"fee": settle(duty + fuel + route_risk), "seconds":active,
			"flight":travel, "field":field, "fuel":fuel, "risk":route_risk, "work":duty}


static func settle(total: int) -> int:
	return ceili(total / 5.0) * 5
