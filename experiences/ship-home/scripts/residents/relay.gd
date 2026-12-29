# SPDX-License-Identifier: GPL-3.0-or-later
extends RefCounted
## A single cross-sector feeder owned by the local director. Never takes a
## board ship or job. Meridian buys sealed stock for the ordinary last mile.
const Route = preload("relay_route.gd")
const Mill = preload("mill.gd")
const Food = Mill.Food
const Shop = Food.Shop
const HUB := Route.HUB
const TOWN := Route.TOWN
const VERSION := 1
const WINDOW := 300
const PRODUCTS := {Route.GARDEN: "flour", Route.PASTURE: "milk"}


static func _no(reason: String) -> Dictionary:
	return {"ok": false, "reason": reason}


static func _book(w) -> Dictionary:
	return w.ports[str(HUB)].get("relay", {})


# The reserved crates are still in the grower's stock until loading.
# The fuel invoices have already been paid directly to the pumps.
static func cargo(w) -> int:
	var trip: Dictionary = _book(w).get("trip", {})
	return trip.get("units", 0) if trip.get("loaded", 0) > 0 else 0


static func inbound(w) -> int:
	return _book(w).get("trip", {}).get("units", 0)


static func money(w) -> int:
	var book := _book(w)
	return book.get("credits", 0) + book.get("trip", {}).get("held", 0)


static func sample(w, offset := 0.0) -> Dictionary:
	return Route.sample(w, _book(w).get("trip", {}), offset)


static func serving(w, site: int) -> bool:
	var t: Dictionary = _book(w).get("trip", {})
	return t.get("dock", 0) > 0 and site == (HUB if t.loaded else t.source) and w.now < t.dock + w.SERVICE_TIME


static func _room(w) -> int:
	var job: Dictionary = w.jobs.get(str(HUB), {})
	var booked: int = job.units if job.get("good") == Food.FOOD else 0
	return Food._dock_room(w, HUB) - booked


# Food.point already includes a claimed or loaded local manifest. Its
# reserved labels are absent from inventory.free. Count only the remainder.
static func pending(w, sku: String) -> int:
	var inv := Food._inventory(w, HUB, {})
	if not inv.ok:
		return -1
	var n := 0
	for c: Dictionary in inv.free.values():
		if c.sku == sku:
			n += 1
	var trip: Dictionary = _book(w).get("trip", {})
	if PRODUCTS.get(trip.get("source")) == sku:
		n += trip.units
	return n


static func _elsewhere(w, source: int, key: String) -> bool:
	for address: String in w.ports:
		var port: Dictionary = w.ports[address]
		if address != str(source) and port.has("food_crates") and port.food_crates.has(key):
			return true
		if port.has("bakery"):
			for lot: Dictionary in port.bakery.lots:
				if lot.get("batch_id") == key:
					return true
	for job: Dictionary in w.jobs.values():
		for row: Dictionary in job.get("lines", []):
			if row.batch_id == key:
				return true
	return false


# Each frozen row is the original label, with the local hold set. Only the
# producer can create it. In particular there is no fallback to anonymous food.
static func _invoice(w, source: int, born: int, crates: Dictionary, pumps: Dictionary, path: Dictionary) -> Dictionary:
	var units := crates.size()
	if units < 1 or units > (2 if source == Route.PASTURE else w.LOT) or pumps.size() != 4:
		return {}
	var fuel_cost := 0
	for port: int in [HUB, source]:
		var gate: int = path.a if port == HUB else path.b
		var burn := 0
		for site: int in [port, gate]:
			var row: Variant = pumps.get(str(site))
			if not row is Dictionary or row.size() != 2 or not Shop._count(row.get("units"), w.DEPOT_CAPACITY) \
					or not Shop._count(row.get("price")) or row.price == 0:
				return {}
			if (site == port and row.units < w.leg_fuel(port, gate)) \
					or (site == gate and row.units > w.DEPOT_CAPACITY - w.PLATFORM_FLIGHT_RESERVE):
				return {}
			fuel_cost += row.units * row.price
			burn += row.units
		if burn != path.burn:
			return {}
	var value := 0
	for key in crates:
		var c: Variant = crates[key]
		if not Shop._id(key) or not c is Dictionary or c.get("source") != source or c.get("phase") != "ready" \
				or c.get("sku") != PRODUCTS[source] or c.get("units", 1) != 1 or c.get("reserved") != true \
				or not Shop._count(c.get("goods_value")) or c.goods_value == 0 or c.has("relay_id") \
				or not Shop._count(c.get("born", 0), born):
			return {}
		value += c.goods_value
	if source == Route.GARDEN:
		var last: Dictionary = w.ports[str(source)].get("mill", {}).get("receipt", {})
		if not Mill._valid_batch(w, source, last, true) or not Mill._valid_labels(w, source, crates, last):
			return {}
		for c: Dictionary in crates.values():
			if c.born == last.born and last.paid_at > born:
				return {}
	# The hub commissions its own return service. Pay the pumps once,
	# then the driver for both local approaches. No charge for waiting.
	var fee: int = w.freight_quote(units, 2.0 * path.metres)
	var total := value + fee + fuel_cost
	if total > Shop.LIMIT or born + 2 * (path.seconds + w.SERVICE_TIME) > Shop.LIMIT:
		return {}
	return {"id": "%s/%d/%d" % [Route.CARRIER, source, born], "source": source, "born": born,
			"units": units, "crates": crates, "pumps": pumps, "fuel_cost": fuel_cost,
			"goods_value": value, "fee": fee, "held": value + fee, "total": total,
			"loaded": 0, "dock": 0, "eta": born + path.seconds}


static func quote(w, source: int, other_held := 0) -> Dictionary:
	if not PRODUCTS.has(source) or w.districts[TOWN].id != "homes" \
			or (source == Route.PASTURE and w.districts[source].id != "range"):
		return _no("route")
	var book := _book(w)
	if book.has("trip"):
		return _no("busy")
	if w.now <= book.get("receipt", {}).get("paid_at", 0) or w.now % WINDOW:
		return _no("window")
	var port: Dictionary = w.ports[str(source)]
	if not port.get("food_crates", {}) is Dictionary:
		return _no("stock")
	if port.get("food_crates", {}).is_empty():
		return _no("supply")
	var inv := Mill.read(w, source) if source == Route.GARDEN else Food._inventory(w, source, {})
	if not inv.ok:
		return inv
	var demand := Food.needs(Food.point(w, TOWN))
	if not demand.ok:
		return demand
	var sku: String = PRODUCTS[source]
	var prior := pending(w, sku)
	if prior < 0:
		return _no("stock")
	var wanted := mini(demand.wanted[sku], demand.room[sku]) - prior
	if wanted <= 0:
		return _no("covered")
	var room := _room(w)
	if room <= 0:
		return _no("storage")
	var limit := mini(mini(room, wanted), mini(inv.slots, 2 if source == Route.PASTURE else w.LOT))
	if limit <= 0:
		return _no("supply")
	var path := Route.plan(w, source)
	if path.is_empty():
		return _no("route")
	var pumps := Route.pumps(w, source, path)
	if pumps.is_empty():
		return _no("fuel")
	if not Shop._count(other_held, Shop.MONEY):
		return _no("budget")
	var budget: int = w.Exchange.budget(w, HUB) - w.GALLEY_FEE - w.Exchange.WAGE - other_held
	var crates := {}
	var ids: Array = inv.free.keys()
	ids.sort()
	for key: String in ids:
		var c: Dictionary = inv.free[key]
		if c.sku != sku:
			continue
		if _elsewhere(w, source, key) or book.get("receipt", {}).get("crates", {}).has(key):
			return _no("duplicate")
		crates[key] = c.duplicate(true)
		crates[key].reserved = true
		if crates.size() == limit:
			break
	if crates.is_empty():
		return _no("supply")
	while not crates.is_empty():
		var t := _invoice(w, source, w.now, crates, pumps, path)
		if t.is_empty():
			return _no("invoice")
		if t.total <= budget and book.get("credits", 0) <= Shop.MONEY - t.fee:
			return {"ok": true, "version": VERSION, "carrier": Route.CARRIER, "trip": t}
		crates.erase(crates.keys().back())
	return _no("budget")


# Sealed fuel remains at the pump where purchased until the ship reaches
# it. Removing it from the sellable tank protects board and player sales.
static func dispatch(w, shown: Dictionary, other_held := 0) -> Dictionary:
	if not shown.get("trip") is Dictionary or not shown.trip.get("source") is int:
		return _no("invalid")
	var offer := quote(w, shown.trip.source, other_held)
	if not offer.ok or offer != shown:
		return _no("stale")
	var t: Dictionary = offer.trip
	var hub: Dictionary = w.ports[str(HUB)]
	var farm: Dictionary = w.ports[str(t.source)]
	for key: String in t.pumps:
		var row: Dictionary = t.pumps[key]
		if not Shop._count(w.ports[key].credits, Shop.MONEY - row.units * row.price):
			return _no("overflow")
	hub.credits -= t.total
	for key: String in t.pumps:
		var row: Dictionary = t.pumps[key]
		w.ports[key].fuel -= row.units
		w.ports[key].credits += row.units * row.price
	for key: String in t.crates:
		farm.food_crates[key].reserved = true
	if not hub.has("relay"):
		hub.relay = {"version": VERSION, "carrier": Route.CARRIER, "credits": 0}
	hub.relay.trip = t.duplicate(true)
	return offer


# Rebuild the contract from frozen pump rates and original labels. A new
# order, harvest, tariff or change in demand cannot reprice an accepted run.
static func _valid_trip(w, t: Variant, paid: bool) -> bool:
	if not t is Dictionary or not t.get("source") is int or not PRODUCTS.has(t.source) \
			or not Shop._count(t.get("born"), w.now) or t.born <= 0 or t.born % WINDOW \
			or not Shop._count(t.get("loaded"), w.now) or not Shop._count(t.get("dock"), w.now) \
			or not t.get("crates") is Dictionary or not t.get("pumps") is Dictionary:
		return false
	var path := Route.plan(w, t.source)
	if path.is_empty():
		return false
	var expected := _invoice(w, t.source, t.born, t.crates, t.pumps, path)
	if expected.is_empty():
		return false
	if t.loaded > 0:
		if t.loaded < expected.eta + w.SERVICE_TIME:
			return false
		expected.loaded = t.loaded
		expected.eta = t.loaded + path.seconds
	if t.dock > 0 and t.dock < expected.eta:
		return false
	expected.dock = t.dock
	if paid:
		if t.loaded == 0 or t.dock == 0 or not Shop._count(t.get("paid_at"), w.now) \
				or t.paid_at < t.dock + w.SERVICE_TIME:
			return false
		expected.paid_at = t.paid_at
	return t == expected


static func _backed(w, t: Dictionary) -> bool:
	var p: Dictionary = w.ports[str(t.source)]
	var labels: Dictionary = p.get("food_crates", {})
	for key: String in t.crates:
		if _elsewhere(w, t.source, key):
			return false
		if t.loaded > 0:
			if labels.has(key):
				return false
		elif labels.get(key) != t.crates[key]:
			return false
	if t.loaded > 0:
		return true
	var inv := Food._inventory(w, t.source, {})
	return inv.ok and inv.slots >= 0


# Keep just one completed run as a receipt. Older retries cannot address a
# newer run: departure windows are monotone and the ID includes the source.
static func validate(w) -> bool:
	var hub: Dictionary = w.ports[str(HUB)]
	var ready: Dictionary = hub.get("food_crates", {})
	if not ready.is_empty() and not Food._inventory(w, HUB, {}).ok:
		return false
	if not hub.has("relay"):
		for c: Dictionary in ready.values():
			if c.has("relay_id"):
				return false
		return true
	var b: Variant = hub.relay
	if not b is Dictionary or b.get("version") != VERSION or b.get("carrier") != Route.CARRIER \
			or not Shop._count(b.get("credits"), Shop.MONEY) or b.size() != 3 + int(b.has("trip")) + int(b.has("receipt")):
		return false
	if b.has("receipt"):
		if not _valid_trip(w, b.receipt, true) or b.credits < b.receipt.fee:
			return false
		var landed := _landed(b.receipt)
		for key: String in landed:
			if not ready.has(key):
				continue
			var label: Dictionary = ready[key].duplicate()
			label.erase("reserved")
			if label != landed[key]:
				return false
	elif b.credits != 0:
		return false
	if not b.has("trip"):
		return b.has("receipt")
	if not _valid_trip(w, b.trip, false) or b.trip.born <= b.get("receipt", {}).get("paid_at", 0) \
			or b.credits > Shop.MONEY - b.trip.fee or _room(w) < b.trip.units:
		return false
	for key: String in b.trip.crates:
		if b.get("receipt", {}).get("crates", {}).has(key):
			return false
	return _backed(w, b.trip)


# Decode only ports["19"].relay. All neighbouring books (including the
# physical food_crates at 19) must be decoded before validate(candidate).
static func _numbers(w, row: Dictionary, depth: int) -> bool:
	if depth < 0 or row.size() > 24:
		return false
	for key in row:
		if not Shop._field(key):
			return false
		var value: Variant = row[key]
		if value is Dictionary:
			if not _numbers(w, value, depth - 1):
				return false
		elif value is int or value is float:
			if not w.whole(value, 0, Shop.MONEY):
				return false
			row[key] = int(value)
		elif not (value is String or value is bool):
			return false
	return true


static func decode(w, raw_port: Dictionary) -> Dictionary:
	if not raw_port.get("relay") is Dictionary:
		return {}
	var b: Dictionary = raw_port.relay.duplicate(true)
	return {"relay": b} if _numbers(w, b, 3) else {}


static func _pickup(w, t: Dictionary) -> Dictionary:
	var p: Dictionary = w.ports[str(t.source)]
	var path := Route.plan(w, t.source)
	if w.now + path.seconds + w.SERVICE_TIME > Shop.LIMIT:
		return _no("clock")
	Food.Board.transfer(p, Food.FOOD, -t.units)
	for key: String in t.crates:
		p.food_crates.erase(key)
	t.loaded = w.now
	t.eta = w.now + path.seconds
	t.dock = 0
	return {"ok": true, "id": t.id, "phase": "aboard", "units": t.units}


# Preserve the producer's batch ID and provenance. source denotes the next
# seller for Food.quote. Divide the combined cost once in stable ID order.
static func _landed(t: Dictionary) -> Dictionary:
	var result := {}
	var ids: Array = t.crates.keys()
	ids.sort()
	var cost: int = t.fee + t.fuel_cost
	for i in ids.size():
		var key: String = ids[i]
		var c: Dictionary = t.crates[key].duplicate(true)
		c.erase("reserved")
		c.origin = t.source
		c.source = HUB
		c.relay_id = t.id
		c.relay_fee = cost / ids.size() + int(i < cost % ids.size())
		c.goods_value += c.relay_fee
		result[key] = c
	return result


static func finish(w, id: String) -> Dictionary:
	var book := _book(w)
	if book.get("receipt", {}).get("id") == id:
		return {"ok": true, "replayed": true, "receipt": book.receipt.duplicate(true)}
	var t: Dictionary = book.get("trip", {})
	if t.get("id") != id or t.loaded == 0:
		return _no("trip")
	if t.dock == 0 or w.now < t.dock + w.SERVICE_TIME:
		return _no("early")
	if _room(w) < t.units:
		return _no("storage")
	if not validate(w):
		return _no("invoice")
	var farm: Dictionary = w.ports[str(t.source)]
	if not Shop._count(farm.credits, Shop.MONEY - t.goods_value):
		return _no("overflow")
	var labels := _landed(t)
	var hub: Dictionary = w.ports[str(HUB)]
	Food.Board.transfer(hub, Food.FOOD, t.units)
	if not hub.has("food_crates"):
		hub.food_crates = {}
	hub.food_crates.merge(labels)
	farm.credits += t.goods_value
	book.credits += t.fee
	t.paid_at = w.now
	book.receipt = t
	book.erase("trip")
	return {"ok": true, "replayed": false, "receipt": t.duplicate(true)}


# Call once per director second before its commercial queue loop. Existing
# traffic goes first. A blocked transfer keeps its cargo, not the berth.
static func tick(w, other_held := 0) -> Dictionary:
	var b := _book(w)
	if not b.has("trip"):
		if w.now == 0 or w.now % WINDOW or b.get("receipt", {}).get("paid_at") == w.now:
			return {}
		var first: int = Route.PASTURE if b.get("receipt", {}).get("source") == Route.GARDEN else Route.GARDEN
		var offer := quote(w, first, other_held)
		if offer.ok:
			return dispatch(w, offer, other_held)
		var second := quote(w, Route.GARDEN if first == Route.PASTURE else Route.PASTURE, other_held)
		if second.ok:
			return dispatch(w, second, other_held)
		return offer if offer.reason != "supply" else second
	var t: Dictionary = b.trip
	if w.now < t.eta:
		return {}
	if t.dock == 0:
		var site: int = HUB if t.loaded else t.source
		if not w.ports[str(site)].queue.is_empty():
			return _no("queue")
		t.dock = w.now
		return {"ok": true, "id": t.id, "phase": "unloading" if t.loaded else "loading"}
	if w.now < t.dock + w.SERVICE_TIME:
		return {}
	if t.loaded > 0:
		return finish(w, t.id)
	if not validate(w):
		return _no("invoice")
	return _pickup(w, t)
