# SPDX-License-Identifier: GPL-3.0-or-later
extends RefCounted
## One protected founding kit and one paid output. The first replenishment
## fixes which kit goes into each hull, even if both frames start that tick.
const R = preload("rules.gd")
const Lots = preload("lots.gd")
const SHIFT := 30
const CREW_COST: int = R.WAGES[0] + R.WAGES[1] + R.WAGES[2]

static func fresh() -> Dictionary:
	return {"batches": 0, "turn": 0, "run": {}, "latest": {}, "reserve": {}}

static func spent(y: Dictionary) -> int:
	return 0 if y.reserve.is_empty() else y.reserve.price + CREW_COST

# A single assignment references the existing reservation and shift receipts.
# Never infer it from their timestamps on load: framing may have happened first.
static func _allocation(pilot: Dictionary, act: Dictionary) -> Dictionary:
	return {"serial": R.serial(pilot.id), "booked": pilot.work[0].at,
		"start": act.batch.start, "tick": act.batch.due, "number": act.number}

static func _replenish(w, book: Dictionary, batch: Dictionary) -> void:
	var y: Dictionary = book.yard
	if not y.reserve.is_empty() or book.pilot.work.is_empty() or book.pilot.work[0].remote:
		return
	var stock: Array = w.ports[str(R.HOME)].stock
	var free: int = stock[R.COMPONENT] - w.reserved_exports(R.HOME, R.COMPONENT)
	if free < R.PIECES:
		return
	var price: int = w.goods_unit_price(R.COMPONENT, free) * R.PIECES
	if book.cash < price + CREW_COST:
		return
	# This is one of the new outputs, not a second draw of the inputs.
	stock[R.COMPONENT] -= R.PIECES
	R.spend(w, book, price + CREW_COST)
	var act := {"batch": batch.duplicate(true), "number": y.batches, "price": price}
	if book.pilot.work.size() == 1:
		act["allocation"] = _allocation(book.pilot, act)
	y["reserve"] = act

# Called after Yard.tick, SupplyTrace.finish and *all* SupplyTrace.draw calls.
# Finish the prior run before recording a same-tick restart. A parts mould
# consumed its provisions elsewhere and carries no claim on these samples.
static func production(w, book: Dictionary, old_count: int, old_due: int) -> bool:
	var y: Dictionary = book.yard
	var port: Dictionary = w.ports[str(R.HOME)]
	if w.now <= y.turn or w.now % SHIFT or old_count != y.batches or old_due != y.run.get("due", 0):
		return false
	var finished: bool = old_due > 0 and old_due == w.now
	var started: bool = port.batch_due > old_due
	if not (started or finished) or port.batches != old_count + int(finished):
		return false
	if (not finished and old_due != 0) or (finished and not started and port.batch_due != 0):
		return false
	if started and port.batch_due - w.now not in [SHIFT, R.Yard.CYCLE]:
		return false
	if finished:
		y["batches"] = port.batches
		if not y.run.inputs.is_empty():
			y["latest"] = y.run
			_replenish(w, book, y.run)
		y["run"] = {}
	if started:
		var casting: bool = port.get("melt", {}).get("kind") == "assembling"
		y["run"] = {"start": w.now, "due": port.batch_due, "cast": casting,
			"inputs": [] if casting else Lots.inputs(w, book.alder)}
	y["turn"] = w.now
	return true

static func _batch(b: Variant, now: int, pending: bool, alder: Dictionary) -> bool:
	if not R.exact(b, ["start", "due", "cast", "inputs"]) or not b.cast is bool:
		return false
	if not R.whole(b.start, SHIFT, now) or b.start % SHIFT or not R.whole(b.due, b.start + SHIFT, now + R.Yard.CYCLE):
		return false
	if (b.due > now) != pending or b.due - b.start not in [SHIFT, R.Yard.CYCLE]:
		return false
	if not Lots.valid_inputs(b.inputs, b.start, alder):
		return false
	if b.cast:
		return pending and b.inputs.is_empty()
	return pending or not b.inputs.is_empty()

static func valid(y: Variant, now: int, pilot: Dictionary, alder: Dictionary) -> bool:
	if not R.exact(y, ["batches", "turn", "run", "latest", "reserve"]) or not R.whole(y.turn, 0, now) or y.turn % SHIFT:
		return false
	if not R.whole(y.batches, 0, maxi(0, y.turn / SHIFT - 1)):
		return false
	if not y.run is Dictionary or not y.latest is Dictionary or not y.reserve is Dictionary:
		return false
	if not y.run.is_empty():
		if not _batch(y.run, now, true, alder) or y.run.start != y.turn:
			return false
	elif y.batches == 0 and y.turn != 0:
		return false
	if not y.latest.is_empty():
		if y.batches == 0 or not _batch(y.latest, now, false, alder) or y.latest.due > y.turn:
			return false
	if y.reserve.is_empty():
		return true
	var act: Dictionary = y.reserve
	if pilot.work.is_empty() or pilot.work[0].remote or y.latest.is_empty():
		return false
	var fields := ["batch", "number", "price"]
	if act.has("allocation"):
		fields.append("allocation")
	if not R.exact(act, fields) or not R.whole(act.number, 1, y.batches):
		return false
	if not R.whole(act.price, R.FOUNDING_PRICE, 2 * R.FOUNDING_PRICE) or not _batch(act.batch, now, false, alder):
		return false
	if act.batch.due < pilot.work[0].at or act.batch.due > y.latest.due or act.batch.inputs.is_empty():
		return false
	# Every completed batch occupies at least one shift, including untraced runs.
	if act.number > act.batch.start / SHIFT or y.batches - act.number > (y.turn - act.batch.due) / SHIFT:
		return false
	if act.has("allocation"):
		if not act.allocation is Dictionary or act.allocation != _allocation(pilot, act):
			return false
		if pilot.work.size() > 1 and pilot.work[1].at < act.batch.due:
			return false
	return act.batch == y.latest if act.batch.due == y.latest.due else act.batch.due <= y.latest.start and act.number < y.batches

static func _founding(booked: int) -> Dictionary:
	return {"kind": "founding", "source": R.HOME, "lot": "founding-%d" % R.HOME,
		"tick": booked, "good": R.COMPONENT, "units": R.PIECES, "cost": R.FOUNDING_PRICE}

static func _production(act: Dictionary) -> Dictionary:
	var batch := Lots.describe(act.batch)
	return {"kind": "production", "good": R.COMPONENT, "units": R.PIECES,
		"lot": batch.id, "source": R.HOME, "cost": act.price, "batch": batch}

static func material(pilot: Dictionary, y: Dictionary = {}) -> Dictionary:
	if pilot.work.is_empty():
		return {}
	var first: Dictionary = pilot.work.front()
	if first.remote:
		return {"kind": "server", "cost": 0, "tick": first.at}
	var act: Dictionary = y.get("reserve", {})
	if act.has("allocation"):
		var part := _production(act)
		part["tick"] = act.batch.due
		return part
	return _founding(first.at)

static func reserve(y: Dictionary) -> Dictionary:
	if y.reserve.is_empty():
		return {}
	var act: Dictionary = y.reserve
	var tick: int = act.batch.due
	var work := []
	for i: int in 3:
		work.append({"stage": R.STAGES[i + 1], "worker": R.WORKERS[i], "tick": tick, "wage": R.WAGES[i]})
	return {"kind": "replacement", "serial": "YARD-%d-%d" % [R.HOME, act.number], "owner": "yard",
		"origin": R.HOME, "tick": tick, "stage": "painted", "work": work, "credits": spent(y),
		"material": _founding(act.allocation.booked) if act.has("allocation") else _production(act)}
