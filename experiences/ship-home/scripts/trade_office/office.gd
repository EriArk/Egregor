# SPDX-License-Identifier: GPL-3.0-or-later
extends RefCounted
## Single local consignment. The Director owns cargo, its money remains in
## buyers' tills until delivery. No input, payment or registry writes on ticks.
const Offers = preload("offers.gd")
const Records = preload("records.gd")
const Settlement = preload("settlement.gd")
const Receipts = preload("../pilot_deeds/receipts.gd")
const M = Offers.M
const Line = M.Line

var owner := ""
var serial := 0
var order := {}
var links := {}
var last := []
var _writing := false


static func valid(v: Dictionary, ports: Dictionary) -> bool:
	return Records.valid(v, ports)


static func linked(v: Dictionary, actor: String) -> bool:
	if not v.has("trade_office"):
		return true
	return v.trade_office is Dictionary and not actor.is_empty() and v.trade_office.get("owner") == actor


func snapshot() -> Dictionary:
	if serial == 0:
		return {}
	return {"owner": owner, "serial": serial, "order": order, "links": links, "last": last}.duplicate(true)


# Director checks structure first, then calls fits on its staged world.
func restore(v: Dictionary) -> void:
	var data: Dictionary = Records.decode(v.get("trade_office", {}))
	owner = data.get("owner", "")
	serial = data.get("serial", 0)
	order = data.get("order", {})
	links = data.get("links", {})
	last = data.get("last", [])


func aboard() -> bool:
	return order.get("phase") == "aboard"


func hint() -> String:
	return M.t("Deliver the supply office’s cargo or take it back to the supplier first.")


func _stop(site: int) -> Dictionary:
	if not order.is_empty():
		for i in range(order.step, order.stops.size()):
			if order.stops[i].dest == site:
				return order.stops[i]
	return {}


func incoming(site: int, good: int) -> int:
	if order.get("good") != good:
		return 0
	return _stop(site).get("units", 0)


func held(site: int) -> int:
	if order.is_empty():
		return 0
	var stop := _stop(site)
	return 0 if stop.is_empty() else (order.price + stop.fee) * stop.units


func remaining() -> int:
	var units := 0
	if not order.is_empty():
		for i in range(order.step, order.stops.size()):
			units += int(order.stops[i].units)
	return units


func outgoing(site: int, good: int) -> int:
	if order.get("source") != site or order.good != good or order.phase not in Records.STORED:
		return 0
	return remaining()


func fits(w) -> bool:
	if order.is_empty():
		return true
	var r := order
	var base: int = w.GOODS_BASE_PRICE[r.good]
	if r.price < base or r.price > 2 * base or (aboard() and M.occupied(w)):
		return false
	if r.phase in Records.STORED and (w.Board.quantity(w.ports[str(r.source)], r.good) < w.reserved_exports(r.source, r.good)):
		return false
	if r.mill >= 0 and w.port_service(r.mill).is_empty():
		return false
	if r.hauler >= 0 and not w.carriers().has(r.hauler):
		return false
	var origin: int = Line.other(r.source, r.quoted) if r.quoted >= 0 else r.source
	if r.line >= 0:
		if origin == r.stops[0].dest or r.stops[0].units > w.Exchange.capacity(r.line, r.plan):
			return false
		if r.phase == "crossing":
			var run := Records.voyage(r)
			var loaded: int = r.stops[0].units
			for box: Dictionary in w.transit.loads:
				if w.Exchange.aboard(box, r.line, run, w.corridor):
					loaded += int(box.units)
			if loaded > w.Exchange.capacity(r.line, w.corridor):
				return false
	for i in r.stops.size():
		var stop: Dictionary = r.stops[i]
		if not M.accepts(w, r.source, stop.dest, r.good) or stop.fee != M.haul(w, r.source, stop.dest, origin):
			return false
		if r.job == "batch_verified" and w.R.CONTACTS[r.source].sector != w.R.CONTACTS[stop.dest].sector:
			return false
		if i >= r.step and (w.available_credits(stop.dest) < 0 or w.stock_room(stop.dest, r.good) < 0):
			return false
	return true


func compatible(plan: String) -> bool:
	return Records.compatible(order, plan)


func depart(w, line: int, run: Dictionary, space: int) -> void:
	if order.get("phase") != "waiting" or order.line != line or order.leg != run.number \
			or order.source != run.origin or run.leave != w.now or run != Line.service(w.now, line, order.plan):
		return
	if space < remaining():
		order.phase = "blocked"
		return
	Settlement.load_goods(self, w)
	order.phase = "crossing"


func arrive(w, line: int, run: Dictionary) -> void:
	if order.get("phase") != "crossing" or order.line != line or order.leg != run.number \
			or run.origin != order.source or run.arrive != w.now or run.dest != Line.other(order.source, line):
		return
	order.phase = "quay"


# Start and completion can happen in the same Director step. Only the first
# ordinary batch started with our released output slot / supplied input counts.
func production(w, site: int, old_count: int, old_due: int) -> void:
	if order.get("mill") != site or order.batch < 0 or order.done:
		return
	var port: Dictionary = w.ports[str(site)]
	if order.due > 0:
		if old_due == order.due and old_count == order.batch and port.batches == old_count + 1:
			order.done = true
	elif port.batch_due > old_due and port.batches == order.batch and port.get("melt", {}).get("kind") != "assembling":
		order.due = port.batch_due


func fueled(site: int, id: int) -> void:
	if order.get("phase") == "audit" and order.job == "line_restored" and order.stops[0].dest == site and not order.done:
		order.hauler = id


func flew(site: int, id: int) -> void:
	if id >= 0 and order.get("hauler") == id and order.phase == "audit" and order.stops[0].dest == site:
		order.done = true


func _action(w, site: int, op: String, req: Dictionary) -> Dictionary:
	if order.is_empty():
		if op != "sign" or serial == M.MAX:
			return {}
		var book = M.Duty.current(w)
		var client := M.issuer(w, site)
		var trust: int = book.trust(client)
		var bid := Offers.quote(w, links, site, req, trust)
		if bid.is_empty():
			return {}
		var clients: Dictionary = book.snapshot().clients
		if (not clients.has(client) and clients.size() >= Records.Check.MAX_CLIENTS) or int(clients.get(client, [0])[0]) > serial:
			return {"error": M.t("No space for a new client record.")}
		return {"invoice": bid, "trust": trust}
	if op == "cancel" and order.phase in Records.STORED:
		return {"release": remaining()}
	if op == "return" and aboard() and site == order.source:
		var room: int = w.stock_room(site, order.good)
		var port: Dictionary = w.ports[str(site)]
		var recipe: Dictionary = w.port_service(site)
		if recipe.get("good") == order.good:
			room -= (int(port.batch_due > 0) + int(w.Yard.cast_waiting(port))) * int(recipe["yield"])
		if room < remaining():
			return {"error": M.t("We’ve no room to take it back. Deliver to the buyer on the order.")}
		return {"release": remaining()}
	if op == "deliver" and aboard() and order.stops[order.step].dest == site:
		var standing: Dictionary = M.Duty.current(w).snapshot().clients
		var previous: Array = standing.get(M.issuer(w, order.source), [0])
		if previous[0] >= serial:
			return {"error": M.t("Terms changed. Review the route again.")}
		if w.devices.online() and fits(w):
			return {"stop": order.step, "before": M.pulse(w, site, order.good)}
	if order.phase == "audit" and ((op == "close" and order.done) or op == "waive"):
		var at: int = order.mill if order.mill >= 0 else order.stops[0].dest
		if op == "waive" or site == at:
			return {"done": order.done}
	var here: bool = site == order.source
	if order.phase == "blocked" and here and op in ["retry", "redirect"]:
		var branch: int = order.line
		if op == "redirect":
			if not req.get("line") is int or req.line == branch or M.authority(w, "transfer_rerouted") != "":
				return {}
			branch = req.line
		var run := M.sailing(w, site, branch)
		if run.is_empty() or run.dest == order.stops[0].dest or remaining() > w.Exchange.capacity(branch, w.corridor):
			return {}
		return {"line": branch, "leg": run.number, "plan": w.corridor}
	if op == "load" and order.phase == "reserved" and here:
		return {"take": remaining()}
	if op == "express" and order.phase == "blocked" and here and M.authority(w, "transfer_rerouted") == "":
		return {"take": remaining()}
	if op == "pickup" and order.phase == "quay" and site == Line.other(order.source, order.line):
		return {"take": remaining(), "late": w.now > Records.voyage(order).arrive + M.WINDOW}
	return {}


func quote(h, op: String, req: Dictionary = {}) -> Dictionary:
	var w = h.flight.avionics.world
	if _writing or w.get("trade_office") != self:
		return {}
	var site := M.berth(h, w)
	if site < 0 or (not owner.is_empty() and owner != h.store.pilot.actor):
		return {}
	if op in ["sign", "load", "express", "pickup", "retry", "redirect"]:
		var reason := M.hold(h, w)
		if reason.is_empty() and op != "sign" and not order.is_empty():
			reason = M.authority(w, order.job)
		if reason != "":
			return {"error": reason}
	var data := _action(w, site, op, req)
	if data.is_empty() or data.has("error"):
		return data
	data.merge({"site": site, "op": op, "request": req.duplicate(true), "serial": serial,
			"order": order.duplicate(true), "identity": M.Identity.local(h), "hull": h.store.get("model")})
	return data


func command(h, shown: Dictionary) -> String:
	var stale := M.t("Terms changed. Review the route again.")
	if not shown.get("op") is String or not shown.get("request") is Dictionary:
		return stale
	var live := quote(h, shown.op, shown.request)
	if live.has("error"):
		return live.error
	if live != shown or live.is_empty():
		return stale
	var store = h.store
	var pilot = store.pilot
	var w = pilot.world
	var prior := snapshot()
	var cache := [store.region_state, store.systems, store.suit, store.meadows, store.territories]
	var touched := {}
	for site in [live.site, order.get("source", live.site)]:
		var port: Dictionary = w.ports[str(site)]
		touched[str(site)] = [port.stock.duplicate(), port.fuel, port.pump_price, port.credits]
	var credits: int = w.captain_credits
	var lots: Dictionary = w.supply.lots.duplicate(true)
	var bank = w.keel
	var receipts: Array = w.freight_receipts.duplicate()
	var facts := Receipts.new()
	_writing = true
	var applied := Settlement.apply(self, w, live, facts)
	var envelope := {"now": w.now, "corridor": w.corridor, "trade_office": snapshot()}
	if applied and valid(envelope, w.PORTS) and fits(w) and facts.publish(pilot, pilot.course, pilot.career, pilot.gear, pilot.anchor, {}):
		_writing = false
		return ""
	for key in touched:
		var p: Dictionary = w.ports[key]
		var saved: Array = touched[key]
		p.stock.assign(saved[0])
		p.fuel = saved[1]
		p.pump_price = saved[2]
		p.credits = saved[3]
	w.captain_credits = credits
	w.supply.lots = lots
	w.keel = bank
	w.freight_receipts.assign(receipts)
	restore({"trade_office": prior})
	store.region_state = cache[0]
	store.systems = cache[1]
	store.suit = cache[2]
	store.meadows = cache[3]
	store.territories = cache[4]
	_writing = false
	return M.t("Could not save. The shipment is unchanged.") if applied else stale
