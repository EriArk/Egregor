# SPDX-License-Identifier: GPL-3.0-or-later
extends RefCounted
## One writer, the local director. The feeder and the regional board are
## successive custodians of the same crop. No scene or visit owns a tick.
const Ledger = preload("port_ledger.gd")
const Relay = preload("relay.gd")
const Mill = Ledger.Mill
const Food = Mill.Food
const Shop = Food.Shop
const Trial = Mill.Trial
const GARDEN := Mill.GARDEN
const HUB := Relay.HUB
const TOWN := Relay.TOWN
const BAKER := "glass/baker"
const CAFE := Shop.GLASS_CAFE
const SITE := Shop.GLASS_BAKERY
const WATER := "glass-atoll/filter/"
const TERRACES := ["cinder/stand/lower", "cinder/stand/middle", Mill.WORKER, "cinder/stand/spring"]
const FORECAST_VERSION := 2
const VERSION := 3
const PORT_FIELDS := ["connections", "mill", "food_crates", "bakery", "relay"]


static func _entry(w) -> Dictionary:
	return {"habitat": Mill.Biome.describe("glass-atoll", w.R.ISLANDS[TOWN][2])}


static func _duty(role: String, slot: int) -> Dictionary:
	var job: Dictionary = Shop.Jobs.Roles.JOBS[role]
	return {"slot": slot, "venue": job.workplace, "available": job.minutes,
			"skills": {job.skill: job.level}, "tools": {job.tool: true}, "state": {job.condition: true}}


# The two existing posts are cinder_garden.build_market's upper terrace
# and glass_atoll's oven. Starting an account neither pays nor stocks it.
# One local day's counter demand, two servings per loaf as in firstshift.
# The baker's household is part of that population, not a second census.
static func open(w) -> void:
	var farm: Dictionary = w.ports[str(GARDEN)]
	var town: Dictionary = w.ports[str(TOWN)]
	if town.has("connections") or town.has("bakery") or farm.has("mill"):
		return
	if not Mill.grower(w, GARDEN) or w.districts[TOWN].id != "homes":
		return
	var slot: int = w.now / w.Service.SHIFT
	var shift := _duty("miller", slot)
	shift.state.grain_ripe = false
	farm.mill = {"worker": Mill.WORKER, "cash": {Mill.WORKER: 0}, "shift": shift}
	var loaves: int = (w.districts[TOWN].people + 1) / 2
	var size := Shop._yield_for("bread")
	var batches := (loaves + size - 1) / size
	var room: int = mini(batches, w.LOT)
	town.bakery = {"site": SITE, "revision": 0, "at": 0, "work": {}, "shelf": [], "lots": [],
			"cash": {BAKER: 0, CAFE: 0, Shop.STORE: 0}, "held": {}, "cover": {},
			"orders": {CAFE: {"bread": loaves - 1}, BAKER: {"bread": 1}},
			"capacity": {"bread": batches * size, "buns": 0, "cake": 0},
			"bins": {"flour": room, "water": room}, "incoming": {}}
	town.connections = {"version": VERSION, "worker": BAKER, "shift": _duty("baker", slot),
			"started": 0, "due": 0, "paid": 0, "baked": 0, "filtered": 0,
			"meal": 0, "eaten": 0, "spent": 0, "via": {}, "flour_since": w.now,
			"sale": 0, "sold": 0, "revenue": 0, "prices": {BAKER: {}, Shop.CAPTAIN: {}},
			"invoices": 0, "samples_since": 0, "served": 0, "rations": 0,
			"mill_reason": "", "oven_reason": "", "freight_reason": ""}


# SupplyTrace keeps a short report. An unfinished mill shift also owns a
# reference to its input. Preserve FIFO order even on a burst of arrivals.
static func received(w, job: Dictionary, carrier: int, hull: String) -> void:
	if job.dest == TOWN and job.has("lines") and w.ports[str(TOWN)].has("connections"):
		w.ports[str(TOWN)].connections.invoices += 1
	var work: Dictionary = w.ports[str(GARDEN)].get("mill", {}).get("work", {})
	if work.is_empty():
		w.supply.received(w, job, carrier, hull)
		return
	var lot: String = work.inputs.grain.lot
	var prior: Dictionary = w.supply.lots.duplicate()
	w.supply.received(w, job, carrier, hull)
	if prior.has(lot) and not w.supply.lots.has(lot):
		var ordered := {}
		for id: String in prior:
			if id == lot or w.supply.lots.has(id):
				ordered[id] = prior[id]
		w.supply.lots = ordered.merged(w.supply.lots)


# Once per supplied field shift the market crews eat from their own
# uncommitted produce. Never eat an export, a sealed sack or the reserve
# for the district. Wait for the real consignment to reach the FIFO head.
# The four posts are the ones in cinder_garden.build_market, not visitors.
static func _provision(w) -> void:
	var state: Dictionary = w.ports[str(TOWN)].get("connections", {})
	var port: Dictionary = w.ports[str(GARDEN)]
	var d: Dictionary = w.districts[GARDEN]
	if state.is_empty() or w.now % d.period or port.mill.has("work") or state.flour_since == 0:
		return
	if state.served and state.served / w.Service.SHIFT == w.now / w.Service.SHIFT:
		return
	if not port.get("food_crates", {}).is_empty() or Relay.inbound(w) or not w.ports[str(HUB)].get("food_crates", {}).is_empty():
		return
	if port.stock[d.need] - w.reserved_exports(GARDEN, d.need) < w.League.shift_cost(d) \
			or port.stock[d.output] - w.reserved_exports(GARDEN, d.output) < d.reserve + TERRACES.size():
		return
	for lot: Dictionary in w.supply.lots.values():
		if lot.dest != GARDEN or lot.good != d.need or lot.left <= 0 or lot.ahead > 0:
			continue
		var posts := {}
		for worker: String in TERRACES:
			posts[worker] = true
		if not Ledger._available(w, posts):
			return
		Food.Board.transfer(port, d.output, -posts.size())
		state.served = w.now
		state.rations += posts.size()
		return


static func _mill_blocked(w) -> bool:
	var work: Dictionary = w.ports[str(GARDEN)].get("mill", {}).get("work", {})
	return not work.is_empty() and w.stock_room(GARDEN, Food.FOOD) < w.districts[GARDEN].units


static func _available(w, worker: String) -> bool:
	return Ledger._available(w, {worker: true})


static func _mill(w, state: Dictionary, full: bool) -> void:
	var m: Dictionary = w.ports[str(GARDEN)].mill
	if m.has("work"):
		return
	m.shift.slot = w.now / w.Service.SHIFT
	m.shift.state.grain_ripe = full and not w.supply.batch(GARDEN, w.now).is_empty()
	if not state.flour_since:
		state.mill_reason = "covered"
		return
	if not m.shift.state.grain_ripe:
		state.mill_reason = "grain"
		return
	if not _available(w, Mill.WORKER):
		state.mill_reason = "worker"
		return
	var q := Mill.quote(w, GARDEN, TOWN)
	if not q.ok:
		state.mill_reason = q.reason
		return
	# Quote already subtracts loose sacks at the producer and committed
	# local lines at the buyer. Count the middle leg exactly once as well.
	var pending := Relay.pending(w, "flour")
	if pending < 0 or q.wanted <= pending:
		state.mill_reason = "stock" if pending < 0 else "covered"
		return
	var result := Mill.start(w, q)
	state.mill_reason = result.get("reason", "")


# The canal district's existing laboratory inputs support the filtration
# run. Allocate ONE place of a full, supplied shift at production time.
# No bottled water from opening stores, an anonymous import or subsistence.
# Internal cost is the share of the samples already consumed by Life.shift.
static func _filter(w, state: Dictionary, made: int, used: int) -> void:
	var town: Dictionary = w.ports[str(TOWN)]
	var bakery: Dictionary = town.bakery
	var need := Food.needs(Food.point(w, TOWN))
	if not need.ok or mini(need.wanted.water, need.room.water) <= 0:
		return
	if town.stock[Food.FOOD] <= w.reserved_exports(TOWN, Food.FOOD):
		return
	var value: int = (used * w.GOODS_BASE_PRICE[w.districts[TOWN].need] + made - 1) / made
	Food.Board.transfer(town, Food.FOOD, -1)
	bakery.lots.append({"id": WATER + str(w.now), "sku": "water", "phase": "delivered",
			"units": 1, "left": 1, "goods_value": value, "fee": 0, "at": w.now})
	state.filtered += 1
	bakery.revision += 1


# Observe the native turn in place. No caller supplies an assumed yield,
# a simulated crew or a separate claim of materials consumed.
static func shift(w, site: int) -> void:
	if site not in [GARDEN, TOWN]:
		return
	var d: Dictionary = w.districts[site]
	if w.now % d.period:
		return
	var state: Dictionary = w.ports[str(TOWN)].get("connections", {})
	if site == GARDEN and not state.is_empty():
		if _mill_blocked(w):
			return
		_provision(w)
	var stock: Array = w.ports[str(site)].stock
	var before: int = stock[d.output]
	var inputs: int = stock[d.need]
	w.life.shift(w, site, d, stock, w.reserved_exports(site, d.need))
	if state.is_empty():
		return
	var made: int = stock[d.output] - before
	var used: int = inputs - stock[d.need]
	var full: bool = made >= d.units and used == w.League.shift_cost(d)
	if site == GARDEN:
		_mill(w, state, full)
	elif full:
		_filter(w, state, made, used)


# Only the household order has priority. Also guard the interval
# before the next plan. The cafe forecast reserves no bread.
static func _offer(w, p: Dictionary) -> Dictionary:
	var state: Dictionary = w.ports[str(TOWN)].get("connections", {})
	if state.is_empty() or p.get("site") != SITE or p.cash.has(Shop.CAPTAIN):
		return Shop._no("stock")
	var q := Shop.quote(p, "bread")
	if not q.ok:
		return q
	var entry := _entry(w)
	if not state.meal or p.orders[BAKER].bread or Trial.minutes(entry, state.meal) / Shop.Shift.DAY \
			!= Trial.minutes(entry, w.now) / Shop.Shift.DAY:
		return Shop._no("household")
	return q


## Read-only, also for a visitor with no money. Keep the entire offer.
static func loaf_quote(w) -> Dictionary:
	return _offer(w, Food.point(w, TOWN))


## One paid takeaway. The caller owns the item and the enclosing save.
## A stale acknowledgement must never be interpreted as a second item.
static func buy_loaf(w, offer: Dictionary, room: int) -> Dictionary:
	var p := Food.point(w, TOWN)
	if not Shop._count(offer.get("revision"), Shop.MONEY) or offer.revision != p.get("revision"):
		return Shop._no("stale")
	var q := _offer(w, p)
	if not q.ok:
		return q
	if not Shop._count(offer.get("units"), 1) or not Shop._count(offer.get("total"), Shop.MONEY) or q != offer:
		return Shop._no("quote")
	if not w.pending_debit.is_empty():
		return Shop._no("pending")
	if p.revision >= Shop.MONEY - int(w.jobs.get(str(TOWN), {}).has("lines")) - int(not p.work.is_empty()):
		return Shop._no("overflow")
	return _sell(w, p, {"kind": "buy", "buyer": Shop.CAPTAIN, "room": room, "offer": q})


# Keep just the last exhausted batch's invoice with its command. It has
# no remaining quantity and the consumed label leaves via immediately.
static func _sell(w, p: Dictionary, op: Dictionary) -> Dictionary:
	var port: Dictionary = w.ports[str(TOWN)]
	var state: Dictionary = port.connections
	var batch: Dictionary = p.shelf.front()
	var origin := {}
	for id: String in state.via:
		var row: Dictionary = state.via[id]
		if row.get("position") == batch.inputs.flour:
			origin = {"crate": id, "route": row.duplicate(true)}
			break
	if origin.is_empty() or batch.id != op.offer.lines.front().batch:
		return Shop._no("stock")
	if batch.left == 1:
		op.closed = origin.duplicate(true)
		op.closed.batch = batch.duplicate(true)
		op.closed.batch.erase("left")
	var receipt := _project(w, op, p)
	if not receipt.ok:
		return receipt
	# Advance the book with its new receipt, never on read or refusal.
	state.version = VERSION
	var prices: Dictionary = state.prices[op.buyer]
	var key := str(receipt.total)
	prices[key] = prices.get(key, 0) + 1
	if op.buyer == BAKER:
		state.meal = w.now
		state.spent += receipt.total
		state.eaten += receipt.units
	else:
		state.sale = w.now
		state.revenue += receipt.total
		state.sold += receipt.units
		origin.inputs = batch.inputs.duplicate()
		origin.worker = batch.worker
		origin.start = batch.start
		origin.finish = batch.finish
		receipt.origin = origin
	_prune(state, port.bakery)
	return receipt


# Commit only the stored slice. Food.point adds the real port till, the
# current board hold and the incoming lines; none is a second account.
static func _project(w, op: Dictionary, point: Dictionary = {}) -> Dictionary:
	var port: Dictionary = w.ports[str(TOWN)]
	var p := Food.point(w, TOWN) if point.is_empty() else point
	if p.is_empty():
		return {"ok": false, "reason": "budget"}
	var takeaway: bool = op.get("buyer") == Shop.CAPTAIN
	if takeaway:
		p.cash[Shop.CAPTAIN] = w.captain_credits
	op.site = p.site
	op.revision = op.offer.revision if op.kind == "buy" else p.revision
	op.at = Trial.minutes(_entry(w), w.now)
	var result := Shop.project(p, op)
	if not result.ok:
		return result
	if result.replayed:
		return Shop._no("stale")
	var next: Dictionary = result.point
	var order: Dictionary = w.jobs.get(str(TOWN), {})
	if not order.is_empty():
		next.held[Shop.TILL] -= w.purchase_total(order)
	next.incoming = port.bakery.incoming
	if takeaway:
		w.captain_credits = next.cash[Shop.CAPTAIN]
		next.cash.erase(Shop.CAPTAIN)
	port.credits = next.cash[Shop.TILL]
	next.cash.erase(Shop.TILL)
	port.bakery = next
	return result.receipt


static func _start(w, state: Dictionary) -> void:
	var port: Dictionary = w.ports[str(TOWN)]
	var bakery: Dictionary = port.bakery
	var slot: int = w.now / w.Service.SHIFT
	if not bakery.work.is_empty() or (state.started and state.shift.slot == slot):
		return
	# Keep the cafe forecast for bulk deliveries.
	# An unpaid forecast cannot trigger another firing until orders and
	# one visitor's bag use up the free shelf. Sales already reduce it.
	if bakery.cash[CAFE] == 0 and not bakery.shelf.is_empty():
		var market := Shop._market(bakery, "bread")
		if not market.ok:
			state.oven_reason = market.reason
			return
		var ordered := maxi(0, market.need - bakery.orders[CAFE].bread)
		if market.free > ordered + w.life.CAP:
			state.oven_reason = "covered"
			return
	var inputs := {}
	for lot: Dictionary in bakery.lots:
		inputs[lot.sku] = true
	if not inputs.has_all(["flour", "water"]):
		state.oven_reason = "water" if inputs.has("flour") else "flour"
		return
	if state.worker != BAKER or not _available(w, BAKER):
		state.oven_reason = "worker"
		return
	var job: Dictionary = Shop.Jobs.Roles.JOBS.baker
	var due: int = w.now + Trial.seconds(_entry(w), job.minutes)
	if due > (slot + 1) * w.Service.SHIFT or due > Trial.FOREVER:
		state.oven_reason = "time"
		return
	if w.available_credits(TOWN) < job.pay + Shop.STORAGE.baker + w.GALLEY_FEE + w.Exchange.WAGE:
		state.oven_reason = "budget"
		return
	var duty: Dictionary = state.shift.duplicate(true)
	duty.slot = slot
	duty.target = SITE + "/" + job.target
	var result := _project(w, {"kind": "start", "sku": "bread", "worker": BAKER, "payee": BAKER,
			"storage": Shop.STORAGE.baker, "shift": duty})
	state.oven_reason = result.get("reason", "")
	if result.ok:
		state.started = w.now
		state.shift.slot = slot
		state.due = due


# One paid household meal per local day at most. The cafe's collective
# demand is not cash, and viewing the bakery is never a purchase.
static func _meal(w, state: Dictionary) -> void:
	var port: Dictionary = w.ports[str(TOWN)]
	var p: Dictionary = port.bakery
	if p.cash[BAKER] <= 0:
		return
	if state.meal > 0:
		var entry := _entry(w)
		if Trial.minutes(entry, state.meal) / Shop.Shift.DAY == Trial.minutes(entry, w.now) / Shop.Shift.DAY:
			return
	if p.orders[BAKER].bread == 0:
		p.orders[BAKER].bread = 1
		p.revision += 1
	var point := Food.point(w, TOWN)
	var offer := Shop.quote(point, "bread")
	if not offer.ok:
		return
	_sell(w, point, {"kind": "buy", "buyer": BAKER, "offer": offer})


static func finish_due(w) -> void:
	var port: Dictionary = w.ports[str(TOWN)]
	if not port.has("connections"):
		return
	var state: Dictionary = port.connections
	var mill: Dictionary = w.ports[str(GARDEN)].mill
	if mill.has("work") and w.now >= mill.work.due:
		if not _available(w, Mill.WORKER):
			state.mill_reason = "worker"
		elif not Ledger.Store.shift(mill.shift, "miller", true):
			state.mill_reason = "condition"
		else:
			var paid := Mill.finish(w, GARDEN, mill.work.id)
			state.mill_reason = paid.get("reason", "")
	if not state.due or w.now < state.due:
		return
	if not _available(w, BAKER):
		state.oven_reason = "worker"
		return
	if not Ledger.Store.shift(state.shift, "baker", true):
		state.oven_reason = "condition"
		return
	var result := _project(w, {"kind": "finish", "batch": port.bakery.work.id, "lost": 0})
	state.oven_reason = result.get("reason", "")
	if result.ok:
		state.due = 0
		state.paid = w.now
		state.baked += 1


static func plan(w) -> void:
	var port: Dictionary = w.ports[str(TOWN)]
	if not port.has("connections"):
		return
	var state: Dictionary = port.connections
	_meal(w, state)
	_start(w, state)
	var need := Food.needs(Food.point(w, TOWN))
	if need.ok:
		if mini(need.wanted.flour, need.room.flour) == 0:
			state.flour_since = 0
		elif state.flour_since == 0:
			state.flour_since = w.now
	var sample: int = w.districts[TOWN].need
	var job: Dictionary = w.jobs.get(str(TOWN), {})
	if w.supply_gap(TOWN, sample, true) <= 0 or (job.get("good") == sample and job.phase != "open"):
		state.samples_since = 0
	elif state.samples_since == 0:
		state.samples_since = job.get("waiting_since", job.get("born", w.now))


# Fuel and every accepted agreement keep their slot. Reconsider only
# a free slot. An earlier sample request gets the first ordinary bid;
# a blocked bid must not hold up a viable through shipment indefinitely.
static func dispatch(w, posting := false) -> bool:
	var port: Dictionary = w.ports[str(TOWN)]
	if not port.has("connections") or w.jobs.has(str(TOWN)) or w.ports[str(HUB)].get("food_crates", {}).is_empty():
		return false
	var state: Dictionary = port.connections
	if state.flour_since == 0 or w.supply_gap(TOWN, Food.Board.FUEL) > 0:
		return false
	if posting and not port.has("freight_wait") and state.samples_since > 0 and state.samples_since < state.flour_since:
		return false
	var best := {}
	var ready_soon := false
	var reason := "busy"
	for id: int in w.FLEET:
		if w.R.CONTACTS[id].sector != w.R.CONTACTS[TOWN].sector:
			continue
		var ship: Dictionary = w.ships[str(id)]
		if ship.phase != "idle":
			continue
		if ship.until > w.now:
			ready_soon = ready_soon or ship.until <= w.now + 6
			continue
		var q := Food.quote(w, HUB, TOWN, id, true)
		if not q.ok:
			reason = q.reason
			continue
		if best.is_empty() or q.job.units > best.job.units or (q.job.units == best.job.units and q.total < best.total):
			best = q
	if best.is_empty():
		state.freight_reason = reason
		return posting and ready_soon
	var result := Food.dispatch(w, best, true)
	state.freight_reason = result.get("reason", "")
	return result.ok


# Keep shipment evidence, not another copy of the stock. The feeder
# rolls its last receipt and the oven consumes whole FIFO input rows.
# Retain the link across those two boundaries while any product remains.
static func _prune(state: Dictionary, p: Dictionary) -> void:
	var live := {}
	for lot: Dictionary in p.lots:
		live[lot.id] = true
	for b: Dictionary in p.shelf:
		live[b.inputs.flour] = true
	if not p.work.is_empty():
		live[p.work.inputs.flour] = true
	for key: String in state.via.keys():
		var row: Dictionary = state.via[key]
		if row.has("position") and not live.has(row.position):
			state.via.erase(key)


static func crossing(w) -> void:
	var town: Dictionary = w.ports[str(TOWN)]
	if not town.has("connections"):
		return
	var state: Dictionary = town.connections
	var hub: Dictionary = w.ports[str(HUB)]
	var trip: Dictionary = hub.get("relay", {}).get("trip", {})
	if trip.is_empty():
		if w.now % Relay.WINDOW or w.ports[str(GARDEN)].get("food_crates", {}).is_empty():
			return
		# No pasture contract until its own producer and ledger are wired.
		var held: int = w.workshop_held(HUB)
		var quote := Relay.quote(w, GARDEN, held)
		if quote.ok:
			quote = Relay.dispatch(w, quote, held)
		state.freight_reason = quote.get("reason", "")
		return
	var event := Relay.tick(w)
	if event.is_empty():
		return
	if not event.ok:
		state.freight_reason = event.reason
		# A failed transfer relinquishes the physical berth. Require a
		# fresh free service interval before another attempt at this leg.
		if trip.dock and w.now >= trip.dock + w.SERVICE_TIME:
			trip.dock = 0
		return
	state.freight_reason = ""
	if not event.has("receipt") or event.get("replayed", false):
		return
	var ids: Array = event.receipt.crates.keys()
	ids.sort()
	for i in ids.size():
		var id: String = ids[i]
		var label: Dictionary = hub.food_crates[id]
		state.via[id] = {"relay": label.relay_id, "at": w.now, "value": label.goods_value,
				"index": i, "units": ids.size(), "fuel": event.receipt.fuel_cost, "lot": label.lot}


# All functions below operate only on an isolated, base-restored Director.
# Reject an unowned book even if its money happens to balance elsewhere.
static func restore(w) -> int:
	var town: Dictionary = w.ports[str(TOWN)]
	var farm: Dictionary = w.ports[str(GARDEN)]
	var hub: Dictionary = w.ports[str(HUB)]
	var active: bool = town.has("connections")
	for key: String in w.ports:
		var p: Dictionary = w.ports[key]
		var site := int(key)
		if (p.has("connections") or p.has("bakery")) and site != TOWN:
			return -1
		if (p.has("mill") and site != GARDEN) or (p.has("relay") and site != HUB):
			return -1
		if p.has("food_crates") and (not active or site not in [GARDEN, HUB]):
			return -1
	if active != farm.has("mill") or active != town.has("bakery") or (not active and hub.has("relay")):
		return -1
	if active:
		var copy: Variant = Ledger.Store.copy(w, town.connections)
		if not copy is Dictionary or not copy.get("via") is Dictionary:
			return -1
		town.connections = copy
	var cash := Ledger.restore(w)
	if cash < 0:
		return -1
	# Ledger replaces the staged rows. Re-acquire them before decoding
	# anything else, including when there is just an ordinary manifest.
	town = w.ports[str(TOWN)]
	hub = w.ports[str(HUB)]
	if hub.has("relay"):
		var fields := Relay.decode(w, hub)
		if fields.is_empty():
			return -1
		hub.merge(fields, true)
	if not Relay.validate(w):
		return -1
	if not active:
		return cash
	if not _schedule(w, town.connections) or not _reconcile(w, town.connections):
		return -1
	return cash + Relay.money(w)


# A bounded breakdown by unit price, independent of the rolling last
# receipt. Never count turnover as money in circulation a second time.
static func _sales(prices: Variant, units: int, total: int, ceiling: int) -> bool:
	if not prices is Dictionary or prices.size() > ceiling:
		return false
	for key: String in prices:
		if key.length() > str(ceiling).length() or not key.is_valid_int():
			return false
		var price := int(key)
		if price < 1 or price > ceiling or str(price) != key or not Shop._count(prices[key], units) or not prices[key]:
			return false
		units -= prices[key]
		total -= prices[key] * price
	return units == 0 and total == 0


static func _schedule(w, state: Dictionary) -> bool:
	if w.now < 30 or state.get("version") not in [FORECAST_VERSION, VERSION] \
			or state.get("worker") != BAKER or not state.get("shift") is Dictionary \
			or not state.get("via") is Dictionary or state.via.size() > w.MAX_STOCK:
		return false
	for field in ["mill_reason", "freight_reason", "oven_reason"]:
		if not state.get(field) is String or state[field].length() > 32:
			return false
	for field in ["started", "paid", "meal", "sale", "invoices", "flour_since", "samples_since",
			"eaten", "baked", "filtered", "served", "rations"]:
		if not Shop._count(state.get(field), w.now):
			return false
	var p: Dictionary = w.ports[str(TOWN)].bakery
	var shift: Dictionary = state.shift
	var slot: int = w.now / w.Service.SHIFT
	var working: bool = not p.work.is_empty()
	if state.served % w.districts[GARDEN].period or (state.rations == 0) != (state.served == 0) \
			or state.rations % TERRACES.size() or state.rations / TERRACES.size() > state.served / w.Service.SHIFT + 1:
		return false
	if not Shop._count(state.get("spent"), Shop.MONEY) or not Shop._count(state.get("due")) \
			or not Ledger.Store.shift(shift, "baker", false) or not Shop._count(shift.get("slot"), slot) \
			or not shift.state.get("oven_ready") is bool or working != (state.due != 0):
		return false
	if (state.started == 0) != (state.baked == 0 and not working) or (state.paid == 0) != (state.baked == 0) \
			or state.baked + int(working) > slot + 1 or state.started % 30:
		return false
	var entry := _entry(w)
	var job: Dictionary = Shop.Jobs.Roles.JOBS.baker
	var due: int = state.started + Trial.seconds(entry, job.minutes)
	if state.started > 0 and (shift.slot != state.started / w.Service.SHIFT or due > (shift.slot + 1) * w.Service.SHIFT):
		return false
	if working:
		if state.paid > state.started or state.due != due or p.work.start != Trial.minutes(entry, state.started):
			return false
	elif state.started > 0 and state.paid < due:
		return false
	if (state.meal == 0) != (state.eaten == 0) or state.meal % 30 or state.filtered > w.now / w.districts[TOWN].period \
			or state.eaten > Trial.minutes(entry, state.meal) / Shop.Shift.DAY + 1:
		return false
	var size := Shop._yield_for("bread")
	var benchmark: int = job.pay + Shop.STORAGE.baker + Shop.LANDED.water + Shop.LANDED.flour
	var ceiling: int = (benchmark * (100 + Shop.MARKUP) * 3 + size * 100) / (size * 200)
	if not Shop._count(state.get("sold"), state.baked * size - state.eaten) or not Shop._count(state.get("revenue"), Shop.MONEY) \
			or (state.sale == 0) != (state.sold == 0) or not state.get("prices") is Dictionary or state.prices.size() != 2 \
			or not _sales(state.prices.get(BAKER), state.eaten, state.spent, ceiling) \
			or not _sales(state.prices.get(Shop.CAPTAIN), state.sold, state.revenue, ceiling):
		return false
	if state.sale:
		var same_day: bool = Trial.minutes(entry, state.sale) / Shop.Shift.DAY == Trial.minutes(entry, state.meal) / Shop.Shift.DAY
		if not state.meal or same_day != (state.sale >= state.meal):
			return false
	var loaves: int = (w.districts[TOWN].people + 1) / 2
	var batches := (loaves + size - 1) / size
	var room: int = mini(batches, w.LOT)
	if p.site != SITE or p.capacity != {"bread": batches * size, "buns": 0, "cake": 0} \
			or p.bins != {"flour": room, "water": room} or p.get("incoming") != {} or not p.cover.is_empty() \
			or p.orders.size() != 2 or p.orders.get(CAFE) != {"bread": loaves - 1} \
			or p.orders.get(BAKER) not in [{"bread": 0}, {"bread": 1}]:
		return false
	if state.meal and p.orders[BAKER].bread and Trial.minutes(entry, state.meal) / Shop.Shift.DAY \
			== Trial.minutes(entry, w.now) / Shop.Shift.DAY:
		return false
	# The oven wage is inside the till until completion. The household
	# pays once from earned wages. No captain balance or duplicate till.
	if p.cash.size() != 3 or p.cash.get(CAFE) != 0 or p.cash.get(Shop.STORE) != state.baked * Shop.STORAGE.baker \
			or p.cash.get(BAKER) != state.baked * job.pay - state.spent or state.spent < state.eaten \
			or state.spent > state.eaten * ceiling or p.held.size() != int(p.held.has(Shop.TILL)) \
			or p.held.get(Shop.TILL, 0) != (job.pay + Shop.STORAGE.baker if working else 0):
		return false
	# One revision each for dispatch, arrival, water, start, finish and
	# sale. The initial household order exists before the first revision.
	var renewals: int = state.eaten + p.orders[BAKER].bread - 1
	var incoming: bool = w.jobs.get(str(TOWN), {}).has("lines")
	var revision: int = 2 * (state.baked + state.invoices) + int(working) + int(incoming) + state.filtered
	if renewals < 0 or p.revision != revision + state.eaten + state.sold + renewals:
		return false
	var remaining := 0
	for b: Dictionary in p.shelf:
		if b.sku != "bread" or b.lost or b.get("reserved", 0) or (remaining > 0 and b.left != size):
			return false
		remaining += b.left
	return remaining + state.eaten + state.sold == state.baked * size and _operation(w, p, state, entry)


# Store validates the command and receipt together. Bind them to the
# director's actual shift, delivery clock and buyer as well.
static func _operation(w, p: Dictionary, state: Dictionary, entry: Dictionary) -> bool:
	var op: Dictionary = p.get("last", {})
	if op.is_empty():
		return state.started == 0 and p.at == 0
	var latest := maxi(maxi(state.started, state.paid), maxi(state.sale, state.meal))
	if op.at != p.at or not state.started or op.at != Trial.minutes(entry, latest) \
			or (op.kind != "buy" and (op.has("closed") or latest == state.sale)):
		return false
	match op.kind:
		"start":
			return op.shift.get("slot") == state.shift.slot and latest == state.started
		"finish":
			return latest == state.paid and op.lost == 0 and state.paid > 0
		"buy":
			var captain: bool = op.buyer == Shop.CAPTAIN
			if op.buyer not in [BAKER, Shop.CAPTAIN] or captain != op.has("room") \
					or latest != (state.sale if captain else state.meal) or captain != (latest == state.sale) \
					or not state.prices[op.buyer].has(str(op.offer.total)):
				return false
			var exhausted: bool = (state.eaten + state.sold) % Shop._yield_for("bread") == 0
			return _sale_valid(w, op, exhausted, state.version == VERSION)
	return false


# Reprice the exact pre-sale FIFO head, even after a non-sale revision
# (new water, dispatch, unloading or a renewed household order). Rebuild
# only the detached quote input, never a live item or a previous balance.
static func _sale_valid(w, op: Dictionary, exhausted: bool, retail: bool) -> bool:
	var p := Food.point(w, TOWN)
	if p.is_empty() or op.has("closed") != exhausted or op.size() != 6 + int(exhausted) + int(op.buyer == Shop.CAPTAIN):
		return false
	if exhausted:
		var end: Variant = op.closed
		if not end is Dictionary or end.size() != 3 or not Shop._id(end.get("crate")) or not end.get("route") is Dictionary \
				or not end.get("batch") is Dictionary or not Shop._valid_batch(end.batch):
			return false
		var b: Dictionary = end.batch.duplicate(true)
		if b.size() != 15 or b.has("left") or b.has("reserved") or b.get("lost") != 0 or b.sku != "bread" \
				or end.route.get("position") != b.inputs.get("flour") or not Shop._id(b.inputs.get("flour")):
			return false
		var rev := Ledger.Store._revision(SITE, b.id, op.revision - 1)
		var next: Dictionary = p.work if p.shelf.is_empty() else p.shelf.front()
		if rev < 0 or (not next.is_empty() and (next.start < b.finish or Ledger.Store._revision(SITE, next.id, p.revision) < rev + 2)):
			return false
		b.left = 1
		p.shelf.push_front(b)
	elif not p.shelf.is_empty():
		p.shelf.front().left += 1
	else:
		return false
	p.revision = op.revision
	p.orders[BAKER].bread = int(op.buyer == BAKER)
	return Shop._quote(p, "bread", 1, retail) == op.offer


# A paid mill receipt can outlive SupplyTrace. Its source and clock
# still have to be possible, and a retained input must match exactly.
static func _crop(w, id: String, harvest: int) -> bool:
	var parts := id.split("-")
	if parts.size() != 4 or not parts[1].is_valid_int() or not parts[3].is_valid_int():
		return false
	var source := int(parts[1])
	var born := int(parts[3])
	if not w.PORTS.has(source) or source == GARDEN or w.R.CONTACTS[source].sector != w.R.CONTACTS[GARDEN].sector \
			or not Shop._count(born, harvest - 1) or id != Food.Board.freight_id({"source": source, "dest": GARDEN, "born": born}):
		return false
	if not w.supply.lots.has(id):
		return true
	var crop := Mill._harvest(w, GARDEN, harvest)
	return not crop.is_empty() and crop.inputs.front().lot == id


static func _route_valid(w, key: String, row: Dictionary, path: Dictionary, last: Dictionary) -> bool:
	if not Shop._count(row.get("at"), w.now) or not Shop._count(row.get("units"), w.LOT) \
			or not Shop._count(row.get("index"), row.units - 1) or not Shop._count(row.get("fuel")) \
			or not Shop._count(row.get("value")) or not Shop._id(row.get("lot")) or not Shop._id(row.get("relay")):
		return false
	var born := int(row.relay.get_file())
	var harvest := int(key.get_base_dir().get_file())
	var index := int(key.get_file())
	var job: Dictionary = Shop.Jobs.Roles.JOBS.miller
	if last.is_empty() or not Shop._count(harvest, last.born) or not harvest or harvest % w.districts[GARDEN].period \
			or not Shop._count(index, job.units - 1) or key != Mill._name(harvest) + "/" + str(index) \
			or not _crop(w, row.lot, harvest):
		return false
	if row.relay != "%s/%d/%d" % [Relay.Route.CARRIER, GARDEN, born] or born % Relay.WINDOW \
			or born < harvest + Trial.seconds(Mill._entry(w, GARDEN), job.minutes) \
			or row.at < born + 2 * (path.seconds + w.SERVICE_TIME) or row.fuel < 2 * path.burn:
		return false
	if harvest / w.Service.SHIFT == last.born / w.Service.SHIFT \
			and (harvest != last.born or row.lot != last.inputs.grain.lot or born < last.paid_at):
		return false
	var cost: int = w.freight_quote(row.units, 2.0 * path.metres) + row.fuel
	var goods: int = (job.pay + Mill.GRAIN_VALUE * job.inputs.grain) / job.units
	if row.value != goods + cost / row.units + int(row.index < cost % row.units):
		return false
	var receipt: Dictionary = w.ports[str(HUB)].get("relay", {}).get("receipt", {})
	if receipt.is_empty() or row.at > receipt.paid_at:
		return false
	if row.at == receipt.paid_at or row.relay == receipt.id:
		var ids: Array = receipt.crates.keys()
		ids.sort()
		if row.at != receipt.paid_at or row.relay != receipt.id or row.fuel != receipt.fuel_cost \
				or row.units != receipt.units or ids[row.index] != key or row.lot != receipt.crates[key].lot:
			return false
	elif row.at >= receipt.born:
		return false
	if not row.has("position"):
		return row.size() == 7
	if row.size() != 13 or not Shop._id(row.position) or not Shop._count(row.get("received"), w.now) \
			or not Shop._count(row.get("carrier")) or not Food._route(w, HUB, TOWN, row.carrier) \
			or not Shop._count(row.get("fee")) or not Shop._count(row.get("bill")) \
			or not Shop._count(row.get("places"), w.LOT) or row.places == 0:
		return false
	var stamp := int(row.position.get_base_dir().get_slice("-", 3))
	var place := int(row.position.get_file())
	var id := Food.Board.freight_id({"source": HUB, "dest": TOWN, "born": stamp})
	var distance: float = w.distance_between(HUB, TOWN)
	var rate: int = w.freight_quote(1, distance)
	var flight := maxi(12, ceili(distance / float(w.FLEET[row.carrier][2])))
	if stamp < row.at or row.received < stamp + flight + 2 * w.SERVICE_TIME or not Shop._count(place, row.places - 1) \
			or row.position != "%s/%d" % [id, place] or row.bill < rate * row.places or row.bill > rate * w.LOT \
			or row.fee != row.bill / row.places + int(place < row.bill % row.places):
		return false
	for r: Dictionary in w.freight_receipts:
		if r.dest == TOWN and r.at == row.received and r.good == Food.FOOD:
			return r.source == HUB and row.carrier == r.carrier and row.places == r.units
	return w.freight_receipts.size() == w.RECEIPT_LIMIT and row.received <= w.freight_receipts.front().at


static func _water(w, id: String, value: int, at: int) -> bool:
	var stamp := int(id.get_file())
	var d: Dictionary = w.districts[TOWN]
	if id != WATER + str(stamp) or stamp <= 0 or stamp > at or stamp % d.period:
		return false
	var inputs: int = w.League.shift_cost(d) * w.GOODS_BASE_PRICE[d.need]
	# One extra place is possible only with a real paid transit shift.
	var regular: int = (inputs + d.units - 1) / d.units
	var relief: int = (inputs + d.units) / (d.units + 1)
	return value == regular or (value == relief and w.transit.totals.get(str(TOWN), {}).get("extra", 0) > 0)


# Each link refers to one surviving label, an on-board position, a
# delivered measure or a single oven batch, never two of these at once.
static func _reconcile(w, state: Dictionary) -> bool:
	var farm: Dictionary = w.ports[str(GARDEN)]
	var hub: Dictionary = w.ports[str(HUB)]
	var p: Dictionary = w.ports[str(TOWN)].bakery
	var m: Dictionary = farm.mill
	var job: Dictionary = Shop.Jobs.Roles.JOBS.miller
	var last: Dictionary = m.get("receipt", {})
	var wages: int = m.cash[Mill.WORKER]
	var runs: int = wages / job.pay
	if wages % job.pay or (runs == 0) != last.is_empty() or runs > int(last.get("born", 0)) / w.Service.SHIFT + 1:
		return false
	if (not last.is_empty() and (last.dest != TOWN or not _crop(w, last.inputs.grain.lot, last.born))) \
			or m.get("work", {}).get("dest", TOWN) != TOWN:
		return false
	var relay: Dictionary = hub.get("relay", {})
	var trip: Dictionary = relay.get("trip", {})
	if trip.get("source", GARDEN) != GARDEN or relay.get("receipt", {}).get("source", GARDEN) != GARDEN:
		return false
	for site: int in [GARDEN, HUB]:
		if w.stock_room(site, Food.FOOD) < 0 or w.available_credits(site) < 0:
			return false
		if Relay.serving(w, site):
			var queue: Array = w.ports[str(site)].queue
			if not queue.is_empty() and w.ships[str(queue.front())].phase == "service":
				return false
	var raised: Dictionary = farm.get("food_crates", {})
	for id: String in raised:
		var c: Dictionary = raised[id]
		var held: bool = not trip.is_empty() and not trip.loaded and trip.crates.has(id)
		if c.sku != "flour" or c.get("reserved", false) != held or state.via.has(id) or not _crop(w, c.lot, c.born):
			return false
	var path := Relay.Route.plan(w, GARDEN)
	var landed: int = runs * job.units - raised.size() - Relay.cargo(w)
	if landed < 0 or (landed > 0 and path.is_empty()):
		return false
	if relay.get("credits", 0) != (w.freight_quote(landed, 2.0 * path.metres) if landed else 0):
		return false
	var pending := {}
	var delivered := {}
	var slots := {}
	var bills := {}
	var links: Dictionary = state.via
	var closed: Dictionary = p.get("last", {}).get("closed", {})
	if not closed.is_empty():
		if links.has(closed.crate):
			return false
		links = links.merged({closed.crate: closed.route})
	for key: String in links:
		var row: Variant = links[key]
		if not row is Dictionary or path.is_empty() or not _route_valid(w, key, row, path, last):
			return false
		if not Ledger._take(slots, "%s/%d" % [row.relay, row.index]) or trip.get("crates", {}).has(key):
			return false
		if row.has("position"):
			if delivered.has(row.position):
				return false
			var invoice: String = row.position.get_base_dir()
			var terms := [row.received, row.carrier, row.places, row.bill]
			if bills.get(invoice, terms) != terms:
				return false
			bills[invoice] = terms
			delivered[row.position] = key
		else:
			pending[key] = row
	var ready: Dictionary = hub.get("food_crates", {})
	for key: String in ready:
		var c: Dictionary = ready[key]
		var row: Dictionary = pending.get(key, {})
		if row.is_empty() or not Relay.Route.onward(HUB, TOWN, c) or c.origin != GARDEN \
				or c.relay_id != row.relay or c.goods_value != row.value or c.get("lot") != row.lot \
				or c.get("born") != int(key.get_base_dir().get_file()) or c.get("worker") != Mill.WORKER \
				or c.get("relay_fee") != row.value - last.goods_value / last.units:
			return false
		pending.erase(key)
	var order: Dictionary = w.jobs.get(str(TOWN), {})
	var aboard := 0
	for line: Dictionary in order.get("lines", []):
		var row: Dictionary = state.via.get(line.batch_id, {})
		if row.is_empty() or row.has("position") or line.sku != "flour" or line.goods_value != row.value or order.born < row.at:
			return false
		if order.phase == "aboard":
			if not pending.erase(line.batch_id):
				return false
			aboard += 1
	if not pending.is_empty():
		return false
	var flour := 0
	var water := 0
	var wet := {}
	for lot: Dictionary in p.lots:
		if lot.sku == "water":
			if not Shop._count(lot.get("at"), w.now) or lot.id != WATER + str(lot.at) \
					or not _water(w, lot.id, lot.goods_value, w.now) \
					or lot.units != 1 or lot.left != 1 or lot.fee or lot.get("reserved", 0) or not Ledger._take(wet, lot.id):
				return false
			water += 1
		elif lot.sku == "flour" and delivered.get(lot.id, "") == lot.get("batch_id") and not lot.get("reserved", 0):
			var row: Dictionary = state.via[lot.batch_id]
			if lot.source != HUB or row.received != lot.at or row.carrier != lot.carrier or row.value != lot.goods_value or row.fee != lot.fee:
				return false
			delivered.erase(lot.id)
			flour += 1
		else:
			return false
	var used: int = state.baked + int(not p.work.is_empty())
	if landed != ready.size() + aboard + flour + used or state.filtered != water + used:
		return false
	# A single retained position still proves the size of its complete
	# invoice. Older fully consumed invoices carried one to LOT measures.
	var past: int = state.invoices - bills.size()
	var measures := used + flour
	for terms: Array in bills.values():
		measures -= terms[2]
	if past < 0 or measures < past or measures > past * w.LOT:
		return false
	var batches: Array = p.shelf.duplicate()
	if not closed.is_empty():
		batches.push_front(closed.batch)
	if not p.work.is_empty():
		batches.append(p.work)
	for batch: Dictionary in batches:
		if batch.sku != "bread" or batch.method != "standard" or batch.worker != BAKER or batch.payee != BAKER \
				or batch.wage != Shop.Jobs.Roles.JOBS.baker.pay or batch.storage != Shop.STORAGE.baker \
				or batch.get("target") != SITE + "/" + Shop.Jobs.Roles.JOBS.baker.target \
				or not delivered.has(batch.inputs.flour) or not Ledger._take(wet, batch.inputs.water):
			return false
		var row: Dictionary = links[delivered[batch.inputs.flour]]
		var stamp := int(batch.inputs.water.get_file())
		if row.fee != batch.fee or not _water(w, batch.inputs.water, batch.goods_value - row.value, w.now) \
				or batch.start < Trial.minutes(_entry(w), maxi(row.received, stamp)):
			return false
		delivered.erase(batch.inputs.flour)
	return delivered.is_empty() and w.available_credits(TOWN) >= 0
