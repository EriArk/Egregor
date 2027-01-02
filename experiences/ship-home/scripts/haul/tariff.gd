# SPDX-License-Identifier: GPL-3.0-or-later
extends RefCounted
## Local freight, revision 1. Only firm legs count. The buyer's goods and
## ordinary internal freight remain the FIFO cost. Council underwriting
## pays for the independent pilot and the ship, out of a separate reserve.
const R = preload("../egregore_regions.gd")
const Bill = preload("../ship_service/bill.gd")
const Fund = preload("transport_fund.gd")
const CruiseLaw = preload("cruise.gd")
const V := 1
const Outlets = preload("outlets.gd")
const YARD_HIRE := 2
const BERTH_SECONDS := 24
const Work = preload("work.gd")
const STANDARD_RATE := Work.SECOND
const MIN_LOCAL := 400
const MAX_METER := 9007199254740991

static func span(a: int, b: int) -> float:
	var delta: Vector3 = R.CONTACTS[a].p - R.CONTACTS[b].p
	return Vector2(delta.x, delta.z).length()

static func service_from(origin: int) -> int:
	if R.services_hulls(origin):
		return origin
	var best := -1
	var distance := INF
	for id: int in R.PORT_CONTACT:
		if not R.services_hulls(id) or R.CONTACTS[id].sector != R.CONTACTS[origin].sector:
			continue
		var metres := span(origin, id)
		if metres < distance:
			best = id
			distance = metres
	return best

# If booked at the buyer the first leg is the repositioning flight. If
# hired at pickup the same leg is a conservative empty return. Never both.
static func itinerary(source: int, dest: int, at: int) -> Dictionary:
	var origin := dest if at == dest else source
	var outward := [source, dest] if origin == dest else [dest]
	var empty := [] if origin == dest else [origin]
	var pump := origin if R.services_hulls(origin) else -1
	if pump < 0:
		var other := dest if origin == source else source
		if R.services_hulls(other):
			pump = other
		else:
			pump = service_from(origin)
			if pump >= 0:
				empty.append(pump)
	return {"origin": origin, "outward": outward, "empty": empty, "pump": pump}

static func handling(units: int) -> int:
	return 12 + 3 * units

static func danger(sector: int) -> int:
	# Baseline exposure on the established pirate lanes. Neither damage
	# taken nor waiting for an ambush can raise a signed agreement.
	if sector >= R.legacy_regions.size() or sector == 1:
		return 0
	return 80 if sector == 2 else (15 if sector == 0 else 35)

static func price(job: Dictionary, at: int) -> Dictionary:
	var trip := itinerary(job.source, job.dest, at)
	var seconds := 0.0
	var start: int = trip.origin
	var stops: Array = trip.outward + trip.empty
	for stop: int in stops:
		seconds += CruiseLaw.seconds(span(start, stop))
		start = stop
	var duration := ceili(seconds) + stops.size() * BERTH_SECONDS + handling(job.units)
	var cost := Bill.fuel_price(0.0, seconds * CruiseLaw.FULL)
	var equipment := 48 + 8 * int(job.units)
	var danger_pay := danger(R.CONTACTS[int(job.source)].sector)
	var ask := cost + Work.ordinary(duration) + equipment + danger_pay
	var fee := maxi(int(job.fee), maxi(MIN_LOCAL, ceili(ask / 5.0) * 5))
	return {"fee": fee, "support": fee - int(job.fee), "duration": duration, "costs": cost,
			"origin": trip.origin, "pump": trip.pump, "risk": danger_pay, "equipment": equipment}

static func offer(w, job: Dictionary, at: int) -> Dictionary:
	var row := price(job, at)
	var floor_cash: int = w.GALLEY_FEE + w.Exchange.WAGE
	var port_cash: int = w.available_credits(job.dest, true) - w.purchase_total(job)
	var extra := Outlets.contribution(w, job, at, row.support)
	if extra > 0:
		row.yard = int(job.fee) + extra
		row.support -= extra
		port_cash -= extra
	row.funded = job.phase == "open" and job.owner == -1 and not job.has("manifest") \
			and not job.has("lines") and row.pump >= 0 and port_cash >= floor_cash \
			and w.authority.covers(row.support)
	return row

static func lock(job: Dictionary, offer_row: Dictionary, now: int) -> Dictionary:
	return {"v": YARD_HIRE if offer_row.has("yard") else V, "owner": job.owner, "origin": offer_row.origin, "at": now,
			"fee": offer_row.fee, "support": offer_row.support, "base": offer_row.get("yard", job.fee),
			"goods": job.goods_value, "units": job.units, "unit": "crate", "currency": "cr",
			"meter": 0, "expected": offer_row.costs, "rate": Bill.FUEL_PRICE,
			"seconds": offer_row.duration, "forecast": {}, "via": 0}

static func fee(job: Dictionary) -> int:
	return int(job.get("hire", {}).get("fee", job.fee))

static func valid(job: Dictionary, now: int, captain: int) -> bool:
	if not job.has("hire"):
		return true # Pre-87: old terms are still payable.
	var hire: Variant = job.hire
	if job.owner != captain or job.phase not in ["claimed", "aboard"] or job.has("manifest") or job.has("lines") \
			or not hire is Dictionary or (hire.get("v") != V and hire.get("v") != YARD_HIRE) or hire.get("owner") != captain \
			or hire.get("unit") != "crate" or hire.get("currency") != "cr" \
			or hire.get("origin") not in [job.source, job.dest] or not Fund.whole(hire.get("at"), int(job.born), now) \
			or not Fund.whole(hire.get("base"), int(job.fee)) or hire.get("goods") != job.goods_value or hire.get("units") != job.units \
			or not Fund.whole(hire.get("fee"), int(job.fee)) or hire.base > hire.fee or hire.get("support") != hire.fee - hire.base \
			or not Fund.whole(hire.get("via")) or not Fund.whole(hire.get("meter"), 0, MAX_METER) \
			or not Fund.whole(hire.get("rate"), 1, 1000) or not Fund.whole(hire.get("expected")) \
			or not Fund.whole(hire.get("seconds"), 1) or not valid_forecast(hire.get("forecast")):
		return false
	if hire.v == V:
		return hire.base == job.fee
	# Split fixed at signing. Stock and till can legitimately change en route.
	return Outlets.route(job) and hire.origin == job.source and hire.base > job.fee \
			and hire.fee == price(job, int(hire.origin)).fee

static func valid_forecast(data: Variant) -> bool:
	if not data is Dictionary:
		return false
	if data.is_empty():
		return true
	if data.size() != 6:
		return false
	for field: String in ["out", "back", "upfront", "seconds", "reserve", "costs"]:
		if not Fund.whole(data.get(field), 0, MAX_METER):
			return false
	return true

static func normalize(data: Dictionary) -> Dictionary:
	for key: String in data:
		if data[key] is float:
			data[key] = int(data[key])
		elif data[key] is Dictionary:
			normalize(data[key])
	return data

static func receipt(hire: Dictionary, now: int, balance: int) -> Dictionary:
	var cost := ceili(int(hire.meter) / float(Bill.METER))
	return {"v": V, "cost": cost, "meter": hire.meter, "rate": hire.rate,
			"elapsed": now - int(hire.at), "quoted": hire.expected,
			"estimate": hire.forecast.duplicate(), "via": hire.via,
			"port": hire.base, "support": hire.support, "net": int(hire.fee) - cost,
			"balance": balance, "withheld": 0}

static func valid_receipt(row: Dictionary, supply: int) -> bool:
	if not row.has("statement"):
		return true
	var s: Variant = row.statement
	if not s is Dictionary or s.get("v") != V or not Fund.whole(row.get("paid"), 1, supply) \
			or not Fund.whole(s.get("meter"), 0, MAX_METER) or not Fund.whole(s.get("rate"), 1, 1000) \
			or not Fund.whole(s.get("port"), 1, int(row.paid)) or s.get("support") != row.paid - s.port \
			or not Fund.whole(s.get("elapsed"), 0, int(row.at)) or not Fund.whole(s.get("via")) \
			or not Fund.whole(s.get("balance"), 0, supply) or not Fund.whole(s.get("quoted")) \
			or not Fund.whole(s.get("withheld"), 0, int(row.paid)) or not valid_forecast(s.get("estimate")):
		return false
	return s.get("cost") == ceili(int(s.meter) / float(Bill.METER)) \
			and s.get("net") == row.paid - s.cost - s.withheld
