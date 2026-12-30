# SPDX-License-Identifier: GPL-3.0-or-later
extends RefCounted
## Historical input slices outlive the rolling port register. While both
## exist they must agree down to the quantity consumed by that one shift.
const Ticket = preload("refit.gd")
const Yard = Ticket.Yard
const Board = Ticket.Board
const R = Ticket.R


static func integer(n: Variant, low: int, high: int) -> bool:
	return (n is int or n is float) and n >= low and n <= high and n == int(n)


static func port(v: Dictionary, id: Variant, yard: int) -> bool:
	return integer(id, 0, R.CONTACTS.size() - 1) and v.ports.has(str(int(id))) \
		and R.CONTACTS[int(id)].sector == R.CONTACTS[yard].sector


static func matches(v: Dictionary, yard: int, source: Dictionary, at: int) -> bool:
	for lot in v.get("supply_lots", []):
		if Board.freight_id(lot) != source.lot: continue
		if source.carrier != lot.carrier or source.good != lot.good or source.at != lot.at or yard != lot.dest: return false
		for run in lot.runs:
			if run.start == source.start and run.done == at and run.used == source.used and run.made == Yard.OUTPUT: return true
		return false
	return true


static func slices(v: Dictionary, b: Dictionary, yard: int, kit: Dictionary, market: Dictionary) -> bool:
	var indexed := {}
	var totals := {}
	var shift := -1
	for src in kit.inputs:
		if not src is Dictionary or src.size() != 8 or not port(v, src.get("source"), yard) or src.source == yard: return false
		if not integer(src.get("start"), 0, kit.at) or int(src.start) % 30: return false
		if shift >= 0 and shift != src.start: return false
		shift = int(src.start)
		if int(kit.at) - shift not in [Yard.CYCLE, maxi(Yard.CYCLE - 30, 30)]: return false
		if not integer(src.get("at"), 0, shift) or not integer(src.get("born"), 0, src.at): return false
		if not integer(src.get("good"), 0, Board.FUEL - 1) or not Yard.INPUTS.has(int(src.good)): return false
		var good := int(src.good)
		if not integer(src.get("used"), 1, Yard.INPUTS[good]): return false
		totals[good] = totals.get(good, 0) + int(src.used)
		if totals[good] > Yard.INPUTS[good]: return false
		if not integer(src.get("carrier"), market.captain, R.CONTACTS.size() - 1): return false
		if src.carrier != market.captain and (not v.ships.has(str(int(src.carrier))) or R.CONTACTS[int(src.carrier)].sector != R.CONTACTS[yard].sector): return false
		var id := "lot-%d-%d-%d" % [src.source, yard, src.born]
		if src.get("lot") != id or indexed.has(id) or not matches(v, yard, src, kit.at): return false
		if (src.carrier == R.SISKIN) != (id == b.lot): return false
		if id == b.lot and (src.at != b.get("received") or good != 0 or src.used > b.units): return false
		indexed[id] = true
	# A still-visible input cannot simply disappear from a batch receipt.
	for lot in v.get("supply_lots", []):
		if lot.dest != yard: continue
		for run in lot.runs:
			if run.done == kit.at and run.made == Yard.OUTPUT and not indexed.has(Board.freight_id(lot)): return false
	return true


static func kit_ok(v: Dictionary, b: Dictionary, yard: int, market: Dictionary) -> bool:
	var k: Variant = b.kit
	if not k is Dictionary or k.size() != 8 or k.get("origin") not in Ticket.MODELS: return false
	if not integer(k.get("at"), Ticket.since(b), v.now) or not integer(k.get("prior_runs"), int(b.units > 0), int(b.units > 0)): return false
	if not integer(k.get("on_hand"), 1, market.capacity + market.lot) or not integer(k.get("held"), 0, int(k.on_hand) - 1): return false
	if not integer(k.get("number"), 0, v.ports[str(yard)].batches) or not integer(k.get("cost"), 0, 2147483647): return false
	if not k.get("inputs") is Array or k.inputs.size() > Yard.OUTPUT: return false
	if k.origin != "batch" and not k.inputs.is_empty(): return false
	if k.origin == "purchase":
		return k.cost == market.price.call(Ticket.PART, int(k.on_hand - k.held))
	if k.cost != 0 or int(k.at) % 30 != 0: return false
	if k.origin == "stock":
		var shift: int = Ticket.Shift.SHIFT if k.on_hand + Yard.OUTPUT <= market.capacity else Yard.CYCLE
		return k.at - Ticket.since(b) >= shift
	if k.number < 1 or k.on_hand < Yard.OUTPUT: return false
	return slices(v, b, yard, k, market)


static func change_ok(v: Dictionary, b: Dictionary, yard: int) -> bool:
	var c: Variant = b.change
	if not c is Dictionary or c.size() != 6 or not integer(c.get("at"), Ticket.since(b), b.kit.at if b.has("kit") else v.now): return false
	if not port(v, c.get("source"), yard) or c.source == yard or not integer(c.get("born"), 0, c.at): return false
	if not integer(c.get("good"), 0, Board.FUEL - 1) or not Yard.INPUTS.has(int(c.good)): return false
	if c.get("reason") == "replace": return port(v, c.get("next"), yard) and c.next != yard and c.next != c.source
	return c.get("reason") in ["cancel", "waiting"] and c.get("next") == -1


static func next_run(v: Dictionary, b: Dictionary, s: Dictionary, yard: int, market: Dictionary) -> bool:
	if not b.has("voyage"):
		if s.runs != b.kit.prior_runs: return false
		return s.job == "" or v.jobs[s.job].phase != "aboard"
	var q: Variant = b.voyage
	if not q is Dictionary or q.size() != 6 + int(q.has("received")): return false
	if not port(v, q.get("source"), yard) or not port(v, q.get("dest"), yard) or q.dest == q.source: return false
	if not integer(q.get("depart"), b.returned, v.now) or not integer(q.get("born"), 0, q.depart): return false
	if not integer(q.get("units"), 1, market.lot) or not integer(q.get("good"), 0, Board.FUEL): return false
	if q.has("received"): return s.runs > b.kit.prior_runs and integer(q.received, q.depart + 1, v.now)
	var job: Dictionary = v.jobs.get(str(int(q.dest)), {})
	if s.runs != b.kit.prior_runs or job.get("owner") != R.SISKIN or job.phase != "aboard": return false
	return Board.freight_id(q) == Board.freight_id(job) and q.good == job.good and q.units == job.units


static func valid(v: Dictionary, b: Dictionary, s: Dictionary, yard: int, market: Dictionary) -> bool:
	if not (b.has("kit") or b.has("change") or b.has("voyage") or b.has("returned")): return true
	if market.is_empty() or not b.has("docked") or Ticket.since(b) < 0: return false
	if b.has("kit") and not kit_ok(v, b, yard, market): return false
	if b.has("change") and not change_ok(v, b, yard): return false
	if not b.has("returned"):
		return not b.has("voyage") and s.runs == int(b.units > 0) \
			and (not b.has("kit") or not b.has("landed") or b.kit.at + Ticket.FIT > v.now or b.landed == v.now)
	if not b.has("kit") or not b.has("landed") or not integer(b.returned, b.kit.at + Ticket.FIT, v.now): return false
	if b.returned < b.landed: return false
	return next_run(v, b, s, yard, market)
