# SPDX-License-Identifier: GPL-3.0-or-later
extends RefCounted
## A job on the campaign yard's books. The guarantee uses the next physical
## output. The owner can instead buy a free kit. Either way this consumes one
## component, never a claim on a future or shared warehouse.
const Yard = preload("../yard_production.gd")
const Board = preload("../contract_board.gd")
const Shift = preload("../passenger_service.gd")
const R = preload("../egregore_regions.gd")
const PART := Yard.COMPONENTS
const FIT := 30
const KEY := "return-flight/refit"
const MODELS := ["purchase", "stock", "batch", "casting"]


static func since(book: Dictionary) -> int:
	return int(book.get("received", -1) if book.get("units", 0) else book.get("docked", -1))


static func waiting(book: Dictionary) -> bool:
	return not book.has("kit") and since(book) >= 0


static func spare(w, site: int) -> int:
	return int(w.ports[str(site)].stock[PART]) - w.reserved_exports(site, PART)


# The amount on the ticket and the bound warehouse quantities are checked
# again at the counter. Payroll and account balances are separate ledgers.
static func quote(w, site: int) -> Dictionary:
	var c = w.siskin
	if site != c.YARD or not waiting(c.book): return {}
	var held: int = w.reserved_exports(site, PART)
	var stock: int = w.ports[str(site)].stock[PART]
	if stock <= held: return {}
	return {"site": site, "vessel": R.SISKIN, "lot": c.book.lot, "opened": since(c.book),
		"stock": stock, "held": held, "amount": w.goods_unit_price(PART, stock - held)}


static func _fit(w, site: int, source: String, price: int, inputs: Array) -> void:
	var port: Dictionary = w.ports[str(site)]
	var s: Dictionary = w.ships[str(R.SISKIN)]
	var before: int = port.stock[PART]
	var held: int = w.reserved_exports(site, PART)
	w.siskin.book.kit = {"at": w.now, "origin": source, "cost": price,
		"on_hand": before, "held": held, "number": port.batches, "inputs": inputs,
		"prior_runs": s.runs}
	port.stock[PART] -= 1
	# Component is this yard's output, not one of its traced input queues.
	if source != "purchase": w.siskin.dirty = true


static func buy(w, site: int, offer: Dictionary, save: Callable) -> String:
	if offer.is_empty() or quote(w, site) != offer: return "changed"
	var price: int = offer.amount
	if not w.pending_debit.is_empty() or w.captain_credits < price: return "balance"
	var port: Dictionary = w.ports[str(site)]
	_fit(w, site, "purchase", price, [])
	w.captain_credits -= price
	port.credits += price
	if save.call(): return "paid"
	w.siskin.book.erase("kit")
	port.stock[PART] += 1
	w.captain_credits += price
	port.credits -= price
	return "save"


# Immediately after all prior claims on this output have been honoured.
# Capture the consumed slices before the bounded lot register rolls over.
static func finished(w, site: int, before: int, cast: bool) -> void:
	if not waiting(w.siskin.book) or spare(w, site) <= maxi(0, before): return
	var inputs: Array = []
	if not cast:
		for key in w.supply.lots:
			var lot: Dictionary = w.supply.lots[key]
			if lot.dest != site or lot.runs.is_empty(): continue
			# The next shift may already be using the rest of this same lot.
			for run: Dictionary in lot.runs:
				if run.done != w.now or run.made != Yard.OUTPUT: continue
				inputs.append({"lot": key, "source": lot.source, "born": lot.born, "good": lot.good,
					"carrier": lot.carrier, "at": lot.at, "used": run.used, "start": run.start})
	_fit(w, site, "casting" if cast else "batch", 0, inputs)


# A blocked line can still release an existing spare after the normal
# purchasing shift. A full warehouse needs space before it can run at all.
static func tick(w, site: int) -> void:
	var c = w.siskin
	var b: Dictionary = c.book
	if not b.has("kit"):
		if w.now % 30 != 0 or not waiting(b) or spare(w, site) <= 0: return
		var port: Dictionary = w.ports[str(site)]
		var limit: int = Shift.SHIFT if Yard.has_space(port.stock, w.MAX_STOCK) else Yard.CYCLE
		if w.now - since(b) < limit: return
		_fit(w, site, "stock", 0, [])
	if w.now < b.kit.at + FIT or not b.has("landed") or b.has("returned"): return
	b.returned = w.now
	c.dirty = true


# Only observe the specific procurement affected by a cancellation or a
# repricing. An unrelated full hold, another port or another product is silent.
static func changed(w, old: Dictionary, next: Dictionary, cancelled := false) -> void:
	var c = w.siskin
	if not waiting(c.book) or old.get("dest") != c.YARD or old.get("good") not in Yard.INPUTS: return
	if old.has("manifest") or old.has("lines") or old.has("facility"): return
	if next.is_empty() and not cancelled: return
	var source: int = next.get("source", -1)
	if source == old.source and not cancelled: return
	var kind: int = old.good
	var port: Dictionary = w.ports[str(c.YARD)]
	if port.stock[kind] - w.reserved_exports(c.YARD, kind) >= Yard.INPUTS[kind]: return
	c.book.change = {"at": w.now, "source": old.source, "good": kind, "born": old.born,
		"next": source, "reason": "cancel" if cancelled else "replace" if source >= 0 else "waiting"}
	if not cancelled: c.dirty = true


# From this point onward the dispatcher owns the ship like any other. The
# campaign remembers only the first *loaded* departure, not an empty leg.
static func departure(w, b: Dictionary, s: Dictionary) -> void:
	if b.has("voyage") or s.job.is_empty(): return
	var j: Dictionary = w.jobs[s.job]
	if j.phase != "aboard" or j.owner != R.SISKIN or s.site != j.source or s.to != j.dest: return
	b.voyage = {"depart": w.now, "source": j.source, "dest": j.dest, "good": j.good,
		"units": j.units, "born": j.born}
	w.siskin.dirty = true


static func delivery(w, b: Dictionary, job: Dictionary) -> void:
	if not b.has("voyage") or b.voyage.has("received"): return
	if Board.freight_id(job) != Board.freight_id(b.voyage): return
	b.voyage.received = w.now
	w.siskin.dirty = true


static func normalize(b: Dictionary) -> void:
	for key in ["kit", "change", "voyage"]:
		if not b.has(key): continue
		var receipt: Dictionary = b[key]
		for item in [receipt] + receipt.get("inputs", []):
			for k in item:
				if item[k] is float: item[k] = int(item[k])
