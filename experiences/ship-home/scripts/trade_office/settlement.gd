# SPDX-License-Identifier: GPL-3.0-or-later
extends RefCounted
## All money changes in _deliver. Tick callbacks only move reserved stock
## and witness production / transport. One proof for the whole consignment.
const M = preload("market.gd")
const Records = preload("records.gd")
const Trade = preload("../keel_book/trade.gd")


static func _sign(office, w, live: Dictionary) -> void:
	office.owner = live.identity[0]
	office.serial += 1
	office.order = live.invoice.duplicate(true)
	var r: Dictionary = office.order
	r.merge({"at": w.now, "phase": "waiting" if r.line >= 0 else "reserved", "step": 0,
			"relief": false, "changed": false, "picked": -1, "repair": false, "batch": -1,
			"due": 0, "done": false, "hauler": -1, "quoted": r.line, "direct": false})


static func _watch(w, r: Dictionary, site: int, restart: bool) -> void:
	if r.mill != site or not M.running_next(w, site):
		return
	var port: Dictionary = w.ports[str(site)]
	r.repair = restart
	# An already-running shift owns its inputs. Wait for the following one.
	r.batch = int(port.batches) + int(port.batch_due > 0)


static func load_goods(office, w) -> void:
	var r: Dictionary = office.order
	var n: int = office.remaining()
	var repair: bool = r.mill == r.source and M.restart(w, r.source, r.good, n, true)
	w.Board.transfer(w.ports[str(r.source)], r.good, -n)
	w.supply.draw(r.source, r.good, n)
	r.phase = "aboard"
	_watch(w, r, r.source, repair)


static func _finish(office, w, site: int, result: String) -> void:
	var r: Dictionary = office.order
	var paid := 0
	for i in r.step:
		paid += int(r.stops[i].units) * int(r.stops[i].fee)
	office.last = [office.serial, w.now, site, paid, result]
	office.order = {}


static func _proof(office, facts, job: String, id := "") -> void:
	facts.earn(job, "office/" + (str(office.serial) if id.is_empty() else id))


static func _link(office, w, facts, stop: Dictionary) -> void:
	var r: Dictionary = office.order
	var key := M.key(r.source, stop.dest, r.good)
	var prior: Array = office.links.get(key, [0, 0, 0])
	var flags: int = prior[0]
	var threshold: int = prior[2]
	var event := "market_supply"
	if r.job == "outlet_opened":
		if (flags & M.OUTLET) == 0:
			event = "outlet_opened"
		flags |= M.OUTLET
	else:
		if (flags & M.TRIAL) != 0 and (flags & M.REGULAR) == 0 and stop.before < prior[1] and stop.before <= prior[2]:
			flags |= M.REGULAR
			event = "line_opened"
		flags |= M.TRIAL
		threshold = r.threshold
		if event == "market_supply" and r.good == M.FUEL:
			event = "special_cargo"
	# This is a bounded set of current contacts, not the proof of a first.
	# Even if a dormant contact rolls off, Career keeps the stable route key.
	office.links.erase(key)
	if office.links.size() >= Records.MAX_LINKS:
		# JSON may sort keys. Retire the oldest call, independent of save order.
		var oldest := ""
		for id: String in office.links:
			if oldest == "" or office.links[id][3] < office.links[oldest][3]:
				oldest = id
		office.links.erase(oldest)
	office.links[key] = [flags, M.pulse(w, stop.dest, r.good), threshold, office.serial]
	_proof(office, facts, event, key if event in ["line_opened", "outlet_opened"] else "")


# SupplyTrace owns local lots. The yard observes paid lab imports separately
# from Alder, after the common delivery receipt has been written.
static func _received(w, r: Dictionary, stop: Dictionary, hull: Variant) -> bool:
	if r.good == M.FUEL or Trade.R.HOME not in [r.source, stop.dest]:
		return true
	if w.R.CONTACTS[r.source].sector == w.R.CONTACTS[stop.dest].sector:
		if not hull is String or hull not in w.Fleet.MODELS:
			return false
		var lot := {"source": r.source, "dest": stop.dest, "good": r.good, "units": stop.units, "born": r.at}
		# A board order can have the very same route and signing tick.
		# In that case use the actual handover tick or leave both untouched.
		var pending: Dictionary = w.jobs.get(str(stop.dest), {})
		var reserved := M.Board.freight_id(pending) if not pending.is_empty() else ""
		var id := M.Board.freight_id(lot)
		if id == reserved or w.supply.lots.has(id):
			lot.born = w.now
			id = M.Board.freight_id(lot)
			if id == reserved or w.supply.lots.has(id):
				return false
		w.Connections.received(w, lot, w.CAPTAIN, hull)
		if not w.supply.lots.has(id):
			return false
	w.freight_receipts.append({"source": r.source, "dest": stop.dest, "good": r.good,
			"units": stop.units, "carrier": w.CAPTAIN, "at": w.now})
	if w.freight_receipts.size() > w.RECEIPT_LIMIT:
		w.freight_receipts.pop_front()
	if r.source == Trade.R.HOME or Trade.sample_import(r.source, stop.dest, r.good):
		return Trade.office(w, stop)
	return true


static func _deliver(office, w, facts, hull: Variant) -> bool:
	var r: Dictionary = office.order
	var stop: Dictionary = r.stops[r.step]
	var site: int = stop.dest
	var buyer: Dictionary = w.ports[str(site)]
	var old := M.pulse(w, site, r.good)
	var dry: bool = r.good == M.FUEL and buyer.fuel == 0
	var repair: bool = r.mill == site and M.restart(w, site, r.good, stop.units, false)
	var value: int = r.price * stop.units
	var fee: int = stop.fee * stop.units
	w.Board.transfer(buyer, r.good, stop.units)
	buyer.credits -= value + fee
	w.ports[str(r.source)].credits += value
	w.captain_credits += fee
	if r.good == M.FUEL:
		buyer.pump_price = ceili(float(value + fee) / (stop.units * M.Board.CANISTER))
	# Release only this invoice before measuring the gap. Our own incoming
	# count must never supply the missing units a second time.
	r.step += 1
	if not _received(w, r, stop, hull):
		return false
	if stop.before == 0 and old == 0 and stop.gap > 0 and stop.units >= stop.gap and w.supply_gap(site, r.good) == 0:
		r.relief = true
	_watch(w, r, site, repair)
	if r.step < r.stops.size():
		return true
	var outcome := "completed"
	match r.job:
		"transfer_kept":
			if not r.direct and r.picked > Records.voyage(r).arrive + M.WINDOW:
				outcome = "failed"
				_proof(office, facts, "market_supply")
			else:
				_proof(office, facts, "transfer_rerouted" if r.changed else "transfer_kept")
		"outlet_opened", "line_opened":
			_link(office, w, facts, stop)
		"exchange_restored":
			if r.batch >= 0:
				r.phase = "audit"
			else:
				_proof(office, facts, "market_supply")
		"line_restored":
			if dry and stop.before == 0:
				r.phase = "audit"
			else:
				_proof(office, facts, "special_cargo")
		"shortage_relieved":
			_proof(office, facts, r.job if r.relief else "market_supply")
		_:
			_proof(office, facts, r.job)
	facts.close(M.issuer(w, r.source), office.serial, outcome)
	if r.phase != "audit":
		_finish(office, w, site, "delivered")
	return true


static func apply(office, w, live: Dictionary, facts) -> bool:
	var r: Dictionary = office.order
	match live.op:
		"sign":
			_sign(office, w, live)
		"cancel":
			_finish(office, w, live.site, "cancelled")
		"return":
			w.Board.transfer(w.ports[str(r.source)], r.good, live.release)
			_finish(office, w, live.site, "returned")
		"load", "express":
			load_goods(office, w)
			r.picked = w.now
			r.changed = live.op == "express"
			r.direct = r.changed
		"pickup":
			r.phase = "aboard"
			r.picked = w.now
		"retry", "redirect":
			r.phase = "waiting"
			r.line = live.line
			r.leg = live.leg
			r.plan = live.plan
			r.changed = r.changed or live.op == "redirect"
		"deliver":
			return _deliver(office, w, facts, live.hull)
		"close", "waive":
			if live.op == "close":
				_proof(office, facts, r.job if r.repair or r.job == "line_restored" else "market_supply")
			_finish(office, w, live.site, "closed")
	return true
