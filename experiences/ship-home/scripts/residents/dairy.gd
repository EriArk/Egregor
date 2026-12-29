# SPDX-License-Identifier: GPL-3.0-or-later
extends RefCounted
## Observe ONE native range turn. Take the snapshot immediately before
## Life.shift, call start on the same writer immediately afterwards. No
## substitute inputs, worker state or quantity arguments on the write path.
const Pasture = preload("pasture.gd")
const Store = preload("store_decode.gd")
const Food = Pasture.Food
const Shop = Food.Shop
const Route = Pasture.Route
const SITE := Pasture.SITE
const WORKER := Pasture.WORKER
const PREFIX := Pasture.PREFIX
const SPEC: Dictionary = Pasture.SPEC

var _born := -1
var _port := {}
var _stock := []
var _samples := {}


static func _no(reason: String) -> Dictionary:
	return {"ok": false, "reason": reason}


# An explicit assignment, never inferred from a census forecast. Only a
# zero payee account can be opened here. Later shifts keep the same purse.
static func assign(w, site: int, worker: String, shift: Dictionary) -> bool:
	if not Pasture.farm(w, site) or worker != WORKER or not Pasture.duty(w, shift, w.now, false) \
			or shift.slot != w.now / w.Service.SHIFT or shift.until <= w.now:
		return false
	var port: Dictionary = w.ports[str(site)]
	if port.has("dairy"):
		if not valid(w, site) or port.dairy.has("work"):
			return false
	else:
		port.dairy = {"worker": worker, "cash": {worker: 0}, "prices": {}, "archive": {}}
	port.dairy.shift = shift.duplicate(true)
	return true


func _init(w) -> void:
	if not Pasture.farm(w, SITE) or w.now <= 0 or w.now % w.districts[SITE].period:
		return
	var port: Dictionary = w.ports[str(SITE)]
	if not port.has("dairy") or port.dairy.has("work"):
		return
	_born = w.now
	_port = port
	_stock = port.stock.duplicate()
	_samples = Pasture.samples(w, port.dairy.prices)


static func _label(b: Dictionary, i: int) -> Dictionary:
	return {"source": SITE, "phase": "ready", "sku": b.sku, "units": 1,
			"goods_value": b.goods_value / b.units + int(i < b.goods_value % b.units),
			"born": b.born, "lot": b.inputs.range.id, "worker": WORKER}


# A costed label must resolve to a paid shift, even after a second
# milking or after the short regional freight trace has rolled over.
static func origin(w, key: String, at: int) -> Dictionary:
	if not key.begins_with(PREFIX) or not Pasture.farm(w, SITE):
		return {}
	var book: Variant = w.ports[str(SITE)].get("dairy")
	if not book is Dictionary or not book.get("archive") is Dictionary or not book.get("prices") is Dictionary:
		return {}
	var id := key.get_base_dir()
	var b: Variant = book.get("receipt", {})
	if not b is Dictionary or b.get("id") != id:
		b = book.get("archive", {}).get(id)
	var suffix := key.get_file()
	if not Pasture.valid_batch(w, b, true) or b.id != id or b.paid_at > at or suffix.length() != 1 \
			or not suffix.is_valid_int() or not Shop._count(int(suffix), b.units - 1) or key != id + "/" + suffix:
		return {}
	return _label(b, int(suffix))


# Used at the farm and by Relay._invoice for both the active and last
# trip. A reservation is the only allowed difference from the paid label.
static func valid_label(w, key: String, c: Dictionary, at: int) -> bool:
	var expected := origin(w, key, at)
	if expected.is_empty() or not c.get("reserved", false) is bool:
		return false
	if c.has("reserved"):
		expected.reserved = c.reserved
	return c == expected


# Reconstruct one landed label from the retained Connections.via row.
# The common validator still checks trip membership, order and uniqueness.
static func landed(w, key: String, row: Dictionary) -> Dictionary:
	if not Shop._id(row.get("relay")) or not Shop._count(row.get("at"), w.now) \
			or not Shop._count(row.get("units"), 2) or not Shop._count(row.get("index"), row.units - 1) \
			or not Shop._count(row.get("fuel")):
		return {}
	var suffix: String = row.relay.get_file()
	if not suffix.is_valid_int() or suffix.length() > 10:
		return {}
	var at := int(suffix)
	if not Shop._count(at, w.now) or at == 0 or at % w.Relay.WINDOW \
			or row.relay != "%s/%d/%d" % [Route.CARRIER, SITE, at]:
		return {}
	var expected := origin(w, key, at)
	var path := Route.plan(w, SITE, false)
	if expected.is_empty() or row.get("lot") != expected.lot or path.is_empty() \
			or row.at < at + 2 * (path.seconds + w.SERVICE_TIME) or row.fuel < 2 * path.burn:
		return {}
	var receipt: Dictionary = w.ports[str(Route.HUB)].get("relay", {}).get("receipt", {})
	if receipt.is_empty() or row.at > receipt.paid_at:
		return {}
	if row.relay == receipt.id or row.at == receipt.paid_at:
		var ids: Array = receipt.crates.keys()
		ids.sort()
		if row.relay != receipt.id or row.at != receipt.paid_at or row.fuel != receipt.fuel_cost \
				or row.units != ids.size() or ids[row.index] != key \
				or not valid_label(w, key, receipt.crates[key], at):
			return {}
	elif row.at >= receipt.born:
		return {}
	var cost: int = w.freight_quote(row.units, 2.0 * path.metres) + row.fuel
	expected.source = Route.HUB
	expected.origin = SITE
	expected.relay_id = row.relay
	expected.relay_fee = cost / row.units + int(row.index < cost % row.units)
	expected.goods_value += expected.relay_fee
	return expected if row.get("value") == expected.goods_value else {}


# Keep older pay slips only while a physical place or a rolling relay
# invoice needs one. The last receipt always remains available for retry.
static func _history(w, book: Dictionary) -> Dictionary:
	var prior: Dictionary = book.archive.duplicate()
	if book.has("receipt"):
		prior[book.receipt.id] = book.receipt
	if prior.is_empty():
		return {}
	var keep := {}
	var hub: Dictionary = w.ports[str(Route.HUB)]
	var relay: Dictionary = hub.get("relay", {})
	for rows: Dictionary in [w.ports[str(SITE)].get("food_crates", {}), hub.get("food_crates", {}),
			relay.get("trip", {}).get("crates", {}), relay.get("receipt", {}).get("crates", {})]:
		for key: String in rows:
			var id := key.get_base_dir()
			if prior.has(id):
				keep[id] = prior[id]
	var town: Dictionary = w.ports[str(Route.TOWN)]
	for key: String in town.get("connections", {}).get("via", {}):
		var id := key.get_base_dir()
		if prior.has(id):
			keep[id] = prior[id]
	var bakery: Dictionary = town.get("bakery", {})
	var job: Dictionary = w.jobs.get(str(Route.TOWN), {})
	for row: Dictionary in bakery.get("lots", []) + job.get("lines", []):
		var key: String = row.get("batch_id", "")
		var id := key.get_base_dir()
		if prior.has(id):
			keep[id] = prior[id]
	return keep


static func _valid_book(w, book: Dictionary) -> bool:
	if book.get("worker") != WORKER or not book.get("cash") is Dictionary or book.cash.size() != 1 \
			or not Shop._count(book.cash.get(WORKER), Shop.MONEY) or not book.get("prices") is Dictionary \
			or book.prices.size() > w.MAX_STOCK or not book.get("archive") is Dictionary \
			or book.archive.size() > w.MAX_STOCK or book.size() != 5 + int(book.has("work")) + int(book.has("receipt")):
		return false
	for id: String in book.prices:
		if not Pasture.invoice(w, id, book.prices[id], w.supply.lots.get(id, {})):
			return false
	if book.has("receipt") and not Pasture.valid_batch(w, book.receipt, true):
		return false
	var last: Dictionary = book.get("receipt", {})
	var wages: int = book.cash[WORKER]
	var runs: int = wages / SPEC.pay
	# This account currently receives only milking wages. If family
	# purchases are connected, reconcile the paid receipts less spending.
	if wages % SPEC.pay or (runs == 0) != last.is_empty() or runs > int(last.get("born", 0)) / w.Service.SHIFT + 1 \
			or book.archive.size() + int(not last.is_empty()) > runs:
		return false
	if (runs > 0 or book.has("work")) and not w.life.towns.has(str(SITE)):
		return false
	var previous := -1
	var paid := 0
	var ids: Array = book.archive.keys()
	ids.sort()
	for id: String in ids:
		var old: Variant = book.archive[id]
		if not Pasture.valid_batch(w, old, true) or old.id != id or old.born / w.Service.SHIFT <= previous \
				or old.born < paid:
			return false
		previous = old.born / w.Service.SHIFT
		paid = old.paid_at
	if not ids.is_empty() and (last.is_empty() or last.born < paid or last.born / w.Service.SHIFT <= previous):
		return false
	if book.has("work") and (not Pasture.valid_batch(w, book.work, false) or book.work.shift != book.get("shift")):
		return false
	var at: int = book.work.born if book.has("work") else w.now
	if not Pasture.duty(w, book.get("shift"), at, book.has("work")):
		return false
	if not last.is_empty() and (book.shift.slot < last.born / w.Service.SHIFT \
			or (book.has("work") and (at < last.paid_at or at / w.Service.SHIFT == last.born / w.Service.SHIFT))):
		return false
	return true


# Includes the family and the wage removed from the till. Stock and
# pricing proofs are never counted as additional money.
static func read(w, site: int) -> Dictionary:
	if not Pasture.farm(w, site):
		return _no("facility")
	var port: Dictionary = w.ports[str(site)]
	if not port.get("dairy") is Dictionary:
		return _no("worker")
	var book: Dictionary = port.dairy
	if not _valid_book(w, book):
		return _no("book")
	var inv := Food._inventory(w, site, {})
	if not inv.ok:
		return inv
	var free := {}
	for key: String in port.get("food_crates", {}):
		var c: Dictionary = port.food_crates[key]
		if not valid_label(w, key, c, w.now):
			return _no("label")
		if inv.free.has(key):
			free[key] = c.duplicate()
	var work: Dictionary = book.get("work", {})
	var wage: int = work.get("wage", 0)
	var cash: int = w.available_credits(site)
	if cash < 0 or book.cash[WORKER] > Shop.MONEY - wage:
		return _no("budget")
	var runs: int = book.cash[WORKER] / SPEC.pay
	if port.get("food_crates", {}).size() > runs * SPEC.units:
		return _no("label")
	var order: Dictionary = w.jobs.get(str(site), {})
	var incoming: int = order.units if order.get("good") == Food.FOOD else 0
	var room := Food._dock_room(w, site) - incoming
	return {"ok": true, "source": site, "free": free, "loose": inv.loose - w.districts[site].reserve,
			"slots": maxi(0, inv.slots), "room": room, "budget": cash - w.GALLEY_FEE - w.Exchange.WAGE,
			"work": work.duplicate(true), "receipt": book.get("receipt", {}).duplicate(true),
			"runs": runs, "money": book.cash[WORKER] + wage}


static func valid(w, site: int) -> bool:
	var view := read(w, site)
	if not view.ok or (not view.work.is_empty() and not w.ports[str(Route.TOWN)].has("bakery")):
		return false
	return view.room >= view.work.get("units", 0) and (view.loose >= 0
			or (view.work.is_empty() and w.ports[str(site)].get("food_crates", {}).is_empty()))


static func decode(w, raw: Dictionary) -> Dictionary:
	var book: Variant = Store.copy(w, raw.get("dairy"))
	if not book is Dictionary:
		return {}
	var fields := {"dairy": book}
	if raw.has("food_crates"):
		var rows: Variant = Store.copy(w, raw.food_crates)
		if not rows is Dictionary:
			return {}
		fields.food_crates = rows
	return fields


static func _busy(w) -> bool:
	for traveller: Dictionary in w.travellers():
		if traveller.id == WORKER:
			return true
	for port: Dictionary in w.ports.values():
		for field in ["mill", "bakery"]:
			if port.get(field, {}).get("work", {}).get("worker") == WORKER:
				return true
	return false


# Must be queried on the same tick and the same live port. A full range
# shift consumes two samples and produces five mixed places. Only those
# five fresh places can go into the six-churn specialist operation.
func quote(w) -> Dictionary:
	if _born != w.now or not is_same(_port, w.ports.get(str(SITE))) or _samples.is_empty():
		return _no("shift")
	var d: Dictionary = w.districts[SITE]
	var stock: Array = _port.stock
	if _stock[d.need] - stock[d.need] != _samples.units or stock[d.need] < w.reserved_exports(SITE, d.need) \
			or stock[d.output] - _stock[d.output] != d.units or not Pasture.supplied(w, _born, _samples, true):
		return _no("shift")
	var view := read(w, SITE)
	if not view.ok:
		return view
	var book: Dictionary = _port.dairy
	var duty: Dictionary = book.shift
	if not view.work.is_empty() or view.receipt.get("born", -w.Service.SHIFT) / w.Service.SHIFT == w.now / w.Service.SHIFT \
			or _busy(w):
		return _no("busy")
	if w.now < duty.since or w.now >= duty.until:
		return _no("worker")
	if view.loose < d.units:
		return _no("reserve")
	if w.districts[Route.TOWN].id != "homes":
		return _no("demand")
	var request := Food.needs(Food.point(w, Route.TOWN))
	if not request.ok:
		return request
	var pending: int = w.Relay.pending(w, SPEC.output)
	if pending < 0:
		return _no("stock")
	var wanted: int = mini(request.wanted.milk, request.room.milk) - pending - view.free.size()
	if wanted <= 0:
		return _no("covered")
	var town: Dictionary = w.life.towns[str(SITE)]
	var b := Pasture.batch(w, _born, _samples, town, duty)
	var entry := Pasture.clock(w)
	var healthy: bool = town.herd >= Pasture.HERD and town.comfort >= 35 and town.habitat >= Pasture.GROUND
	var plan := Pasture.Jobs.forecast("herder", {"venue": duty.venue, "target": b.id,
			"day": b.start / Shop.Shift.DAY, "minute": b.start % Shop.Shift.DAY, "wanted": wanted,
			"available": Pasture.Trial.minutes(entry, duty.until) - b.start,
			"skills": duty.skills, "tools": duty.tools, "state": {SPEC.condition: healthy},
			"stock": {"feed": Pasture.cutting(town.habitat)}, "space": maxi(0, view.room + d.units),
			"budget": {SPEC.budget: maxi(0, view.budget)}})
	if not plan.ok:
		return plan
	if plan.stock_delta != {"feed": -b.inputs.feed.units, "milk": b.units} or plan.cost != b.wage \
			or plan.finish != b.finish or plan.start != b.start:
		return _no("recipe")
	if b.due > duty.until:
		return _no("time")
	if book.cash[WORKER] > Shop.MONEY - b.wage or _history(w, book).size() > w.MAX_STOCK:
		return _no("overflow")
	return {"ok": true, "batch": b.duplicate(true), "wanted": wanted}


# The sole writer supplies no crop quantity, price, "healthy" flag or
# suggested bill. Re-read every prerequisite immediately before the draw.
func start(w, shown: Dictionary = {}) -> Dictionary:
	var q := quote(w)
	if not shown.is_empty() and (not q.ok or q != shown):
		return _no("stale")
	if not q.ok:
		return q
	var b: Dictionary = q.batch
	w.life.harvest(SITE, false, b.inputs.feed.cut)
	Food.Board.transfer(_port, Food.FOOD, -b.inputs.range.units)
	_port.credits -= b.wage
	_port.dairy.work = b.duplicate(true)
	_born = -1
	return q


# Called at the recorded deadline, also on retry after a blocked unload.
# Never draw supplies, re-test demand or take money from the till here.
static func finish(w, site: int, id: String) -> Dictionary:
	var view := read(w, site)
	if not view.ok:
		return view
	if view.receipt.get("id") == id:
		return {"ok": true, "replayed": true, "receipt": view.receipt}
	var b: Dictionary = view.work
	if b.get("id") != id:
		return _no("batch")
	if w.now < b.due:
		return _no("early")
	if view.room < b.units:
		return _no("capacity")
	if view.loose < 0:
		return _no("reserve")
	if _busy(w):
		return _no("busy")
	var port: Dictionary = w.ports[str(site)]
	var book: Dictionary = port.dairy
	var labels := {}
	for i in b.units:
		var key := "%s/%d" % [id, i]
		if port.get("food_crates", {}).has(key):
			return _no("duplicate")
		labels[key] = _label(b, i)
	var history := _history(w, book)
	if history.size() > w.MAX_STOCK:
		return _no("overflow")
	b.paid_at = w.now
	Food.Board.transfer(port, Food.FOOD, b.units)
	if not port.has("food_crates"):
		port.food_crates = {}
	port.food_crates.merge(labels)
	book.cash[WORKER] += b.wage
	book.archive = history
	book.receipt = b.duplicate(true)
	book.erase("work")
	Pasture.retire(w)
	return {"ok": true, "replayed": false, "receipt": b, "crates": labels.duplicate(true)}
