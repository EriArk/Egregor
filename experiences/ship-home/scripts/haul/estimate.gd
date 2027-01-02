# SPDX-License-Identifier: GPL-3.0-or-later
extends RefCounted
## The agreed fee comes from dispatch. Consumption, admission and the cost
## of restoring stock are computed on the actual fitted ship, leg by leg.
const T = preload("tariff.gd")
const Bill = T.Bill
const R = T.R

static func quote(f, lot: Dictionary, at: int) -> Dictionary:
	if not lot.has_all(["source", "dest", "units", "fee"]) or lot.source == lot.dest \
			or lot.source not in R.BERTH_CONTACT or lot.dest not in R.BERTH_CONTACT:
		return {}
	var a = f.avionics
	var w = a.world
	var shared: bool = lot.get("shared", false)
	var funded: bool = lot.fee > 0
	var job: Dictionary = {} if shared else w.jobs.get(str(lot.dest), {})
	var hire: Dictionary = job.get("hire", {})
	if not shared and lot.get("stage", 0) == 0:
		funded = not job.is_empty() and lot.get("id") == w.Board.freight_id(job) \
				and job.source == lot.source and job.units == lot.units
		if funded:
			var offer: Dictionary = w.captain_quote(job, at)
			funded = offer.funded and offer.fee == lot.fee
	var trip := T.itinerary(lot.source, lot.dest, hire.get("origin", at))
	var start: int = trip.origin
	var steps := []
	var out := 0.0
	var back := 0.0
	var approach := 0.0
	var seconds := 0.0
	var pickup: bool = start == lot.dest
	var next_pump := -1
	var exit_fuel := 0.0
	for stop: int in trip.outward + trip.empty:
		var part: Dictionary = a.itinerary.leg(f, start, stop)
		if part.is_empty():
			return {}
		if steps.size() < trip.outward.size():
			out += part.burn
			if stop == lot.source:
				approach += part.burn
		else:
			back += part.burn
			if stop != trip.origin:
				exit_fuel = part.burn
		if next_pump == -1 and R.services_hulls(stop) and w.devices.online("fuel-loop"):
			next_pump = stop
		seconds += part.seconds + part.jumps * (a.SHIFT_TIME + 3.0)
		part.station = R.services_hulls(start) and w.devices.online("fuel-loop")
		steps.append(part)
		start = stop
	# Plan cruise rather than a slow emergency coast. Reserve remains
	# in the tank, including across dry stops; it isn't an expense.
	T.CruiseLaw.plan_departures(steps)
	var beyond := false
	var tank: float = a.fuel
	var upfront := 0
	var bought := 0
	var dry := false
	for i in steps.size():
		var part: Dictionary = steps[i]
		if part.minimum > a.TANK:
			beyond = true
		var missing := Bill.fuel_price(tank, part.minimum)
		if missing > 0:
			if not part.station or part.minimum > a.TANK:
				dry = true
				tank = float(part.minimum)
			else:
				bought += missing
				if i < trip.outward.size():
					upfront += missing
				tank = Bill.tank_after(tank, missing)
		tank = maxf(0.0, tank - part.burn)
	# A refill can buy more than this flight uses (the reserve or a
	# fractional unit). Price consumption once, never add the pump twice.
	var cost := Bill.fuel_price(0, out + back)
	var before := Bill.fuel_price(0, out)
	var need := ceili(out + f.autopilot.RESERVE)
	var duration: int = ceili(seconds) + steps.size() * T.BERTH_SECONDS + T.handling(lot.units)
	# The shared berth can clear later than the ship reaches the gate.
	# Keep the longer schedule without charging for idle cruise fuel.
	var terms: Dictionary = lot.get("gate", lot.get("collection", {}))
	if shared and terms.get("origin", -1) == at and terms.has("duration"):
		duration = maxi(duration, terms.duration)
	return {"fee": int(lot.fee), "funded": funded, "net": int(lot.fee) - cost, "costs": cost,
			"out": out, "back": back, "pickup": pickup, "approach": approach, "delivery": before,
			"duration": duration, "fuel": need, "return_fuel": ceili(out + back + f.autopilot.RESERVE) - need,
			"upfront": upfront, "need": steps[0].minimum, "pump": next_pump, "exit_fuel": exit_fuel, "bought": bought,
			"dry": dry, "beyond": beyond, "origin": trip.origin, "service": R.services_hulls(lot.dest)}

static func bind(hire: Dictionary, q: Dictionary) -> void:
	if hire.is_empty() or q.is_empty() or not hire.forecast.is_empty():
		return
	hire.forecast = {"out": Bill.reading(q.out), "back": Bill.reading(q.back), "seconds": q.duration,
			"upfront": q.upfront, "reserve": q.need, "costs": q.costs}
