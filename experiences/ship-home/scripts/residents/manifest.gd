# SPDX-License-Identifier: GPL-3.0-or-later
extends RefCounted
## Local NPC freight. The director owns the board, pump, itinerary, service
## clock, stock and all payments. This adapter owns no mutable state.
const Shop = preload("provisions.gd")
const Route = preload("relay_route.gd")
const Board = preload("../contract_board.gd")
const Review = preload("../freight_review.gd")
const FOOD := 0
const VERSION := 1


static func _no(reason: String) -> Dictionary:
	return {"ok": false, "reason": reason}


# A bakery stores household accounts, never a second copy of the port's
# money. Its own wage/storage holds are additional to the board's invoice.
static func point(w, dest: int, include_inbound := true) -> Dictionary:
	var port: Dictionary = w.ports.get(str(dest), {})
	if not port.get("bakery") is Dictionary:
		return {}
	var p: Dictionary = port.bakery.duplicate(true)
	if not p.get("cash") is Dictionary or not p.get("held") is Dictionary or p.cash.has(Shop.TILL) \
			or not Shop._count(p.held.get(Shop.TILL, 0), Shop.MONEY):
		return {}
	p.cash[Shop.TILL] = port.credits
	var order: Dictionary = w.jobs.get(str(dest), {})
	if not order.is_empty():
		p.held[Shop.TILL] = p.held.get(Shop.TILL, 0) + w.purchase_total(order)
		if include_inbound and order.has("lines"):
			if not valid_invoice(w, order) or order.facility != p.get("site") or not p.get("incoming", {}) is Dictionary:
				return {}
			p.incoming = p.get("incoming", {})
			for row: Dictionary in order.lines:
				if not Shop._count(p.incoming.get(row.sku, 0), Shop.LIMIT - 1):
					return {}
				p.incoming[row.sku] = p.incoming.get(row.sku, 0) + 1
	return p if Shop._base(p) else {}


# Market demand is in packs. Only complete oven loads that will fit can
# order ingredients. Started work has already drawn all of its inputs.
static func needs(p: Dictionary) -> Dictionary:
	var ctx := {}
	if not Shop._base(p) or not Shop._stock(p.lots, ctx) or not p.get("bins") is Dictionary \
			or not p.get("incoming", {}) is Dictionary:
		return _no("stock")
	if p.revision >= Shop.MONEY - int(not p.work.is_empty()):
		return _no("overflow")
	if not p.work.is_empty() and not Shop._valid_batch(p.work):
		return _no("work")
	var wanted := {}
	var rack_full := false
	for sku: String in Shop.MENU:
		var market := Shop._market(p, sku)
		if not market.ok:
			return market
		var size := Shop._yield_for(sku)
		var started: int = p.work.get("made", 0) if p.work.get("sku") == sku else 0
		if started > market.space:
			return _no("storage")
		var gap := maxi(0, market.gap - started)
		var batches := mini((gap + size - 1) / size, (market.space - started) / size)
		if gap > 0 and batches == 0:
			rack_full = true
		var recipe: Dictionary = Shop.Jobs.Roles.JOBS[Shop.MENU[sku].job]
		for item: String in recipe.inputs:
			wanted[item] = wanted.get(item, 0) + batches * recipe.inputs[item]
	var room := {}
	for item: String in wanted:
		var capacity: Variant = p.bins.get(item, 0)
		# Only addressed inbound measures count here. A class-0 ferry or
		# workshop pallet cannot establish that flour is on its way.
		var inbound: Variant = p.get("incoming", {}).get(item, 0)
		var stock: int = ctx.stock.get(item, 0)
		var free: int = stock - ctx.reserved.get(item, 0)
		if not Shop._count(capacity) or not Shop._count(inbound) or capacity < stock + inbound:
			return _no("storage")
		room[item] = capacity - stock - inbound
		wanted[item] = maxi(0, wanted[item] - free - inbound)
	return {"ok": true, "wanted": wanted, "room": room, "rack_full": rack_full}


# food_crates are labels on physical stock[FOOD], one sealed measure per
# pallet. Publication of a label belongs to actual production, never a quote.
# Exclude other board reservations and local holds even for an open order.
static func _inventory(w, source: int, own: Dictionary) -> Dictionary:
	var port: Dictionary = w.ports[str(source)]
	var crates: Variant = port.get("food_crates", {})
	if not crates is Dictionary or crates.size() > port.stock[FOOD]:
		return _no("stock")
	var taken := {}
	var anonymous := 0
	for other: Dictionary in w.jobs.values():
		if other.source != source or other.good != FOOD or other.phase == "aboard" or is_same(other, own):
			continue
		if not other.has("lines"):
			anonymous += other.units
			continue
		if not valid_invoice(w, other):
			return _no("invoice")
		for row in other.lines:
			if taken.has(row.batch_id) or not crates.has(row.batch_id):
				return _no("stock")
			taken[row.batch_id] = true
	if anonymous + crates.size() > port.stock[FOOD]:
		return _no("stock")
	var free := {}
	var local := 0
	for key in crates:
		var c: Variant = crates[key]
		if not Shop._id(key) or not c is Dictionary or c.get("phase") != "ready" \
				or not c.get("source") is int or c.source != source or c.get("units", 1) != 1 \
				or not Shop._id(c.get("sku")) or not Shop._count(c.get("goods_value")) or c.goods_value == 0 \
				or not c.get("reserved", false) is bool or (c.get("reserved", false) and taken.has(key)):
			return _no("stock")
		if c.get("reserved", false):
			local += 1
		elif not taken.has(key):
			free[key] = c
	if not Shop._count(own.get("units", 0), w.LOT):
		return _no("invoice")
	# The director excludes *all* sealed crates from ordinary exports.
	# Here we are selecting those very crates. Subtract each competing
	# claim once and leave the caller's own claim out of the projection.
	var buffer: int = w.districts[source].reserve
	var slots: int = port.stock[FOOD] - anonymous - taken.size() - local - buffer
	return {"ok": true, "free": free, "slots": slots, "loose": port.stock[FOOD] - anonymous - crates.size()}


# A local board line is the next custodian of an actual feeder position.
# Recheck on dispatch, at both berths and when restoring a live order.
static func _through(port: Dictionary, source: int, key: String, sku: String, value: int, born: int) -> bool:
	if not port.has("connections"):
		return true
	var state: Variant = port.connections
	if not state is Dictionary or not state.get("via") is Dictionary:
		return false
	var link: Variant = state.via.get(key)
	return source == Route.HUB and sku == "flour" and link is Dictionary and not link.has("position") \
			and link.get("value") == value and Shop._count(link.get("at"), born)


# One line per pallet. No compression ratio or inferred SKU for generic
# provisions. Divide an indivisible freight fee once in stable loading order.
static func _pack(w, source: int, dest: int, inventory: Dictionary, trip: Dictionary) -> Dictionary:
	var p := point(w, dest)
	var request := needs(p)
	if not request.ok:
		return request
	if p.revision >= Shop.MONEY - 1 - int(not p.work.is_empty()):
		return _no("overflow")
	var budget: int = p.cash[Shop.TILL] - p.held.get(Shop.TILL, 0) - w.GALLEY_FEE - w.Exchange.WAGE
	var rate: int = w.freight_quote(1, w.distance_between(source, dest))
	var ids: Array = inventory.free.keys()
	ids.sort()
	# Alternate inputs within a hold. A full load of flour alone can
	# leave a dry oven idle while sealed water waits at the same pier.
	var counts := {}
	var rounds := []
	for key: String in ids:
		var sku: String = inventory.free[key].sku
		var n: int = counts.get(sku, 0)
		if n == rounds.size():
			rounds.append([])
		rounds[n].append(key)
		counts[sku] = n + 1
	ids.clear()
	for group: Array in rounds:
		ids.append_array(group)
	var lines := []
	var value := 0
	var fee := 0
	var reason := "storage" if request.rack_full else "covered"
	for item: String in request.wanted:
		if request.wanted[item] > 0:
			reason = "supply" if request.room[item] > 0 else "storage"
			if reason == "supply":
				break
	var ordinary := 0
	for key: String in ids:
		if lines.size() >= w.LOT:
			break
		var c: Dictionary = inventory.free[key]
		# The archive's existing food buffer is not for sale. Only the
		# exact pallets brought in on the feeder may pass straight through.
		var onward := Route.onward(source, dest, c)
		if w.ports[str(dest)].has("connections") and (not onward \
				or not _through(w.ports[str(dest)], source, key, c.sku, c.goods_value, w.now)):
			continue
		if not onward and ordinary >= inventory.slots:
			continue
		if request.wanted.get(c.sku, 0) <= 0 or request.room[c.sku] <= 0:
			continue
		var cost := Review.minimum_fee(w, trip, dest, lines.size() + 1, rate)
		if cost > w.LOT * rate:
			reason = "margin"
			continue
		if value + c.goods_value + cost > budget or value + c.goods_value > Shop.LIMIT:
			reason = "budget"
			continue
		if not onward:
			ordinary += 1
		fee = cost
		value += c.goods_value
		lines.append({"batch_id": key, "sku": c.sku, "goods_value": c.goods_value})
		request.wanted[c.sku] -= 1
		request.room[c.sku] -= 1
	if lines.is_empty():
		return _no(reason)
	for i in lines.size():
		lines[i].fee = fee / lines.size() + int(i < fee % lines.size())
	return {"ok": true, "job": {"source": source, "dest": dest, "owner": -1, "phase": "open",
			"good": FOOD, "born": w.now, "units": lines.size(), "goods_value": value, "fee": fee,
			"surplus": w.PORTS[source][0] != FOOD, "facility": p.site, "lines": lines}}


# The ordinary order is already published. Do not recalculate its supplier
# premium or use the surplus price to buy a named, costed mill shipment.
static func _ordinary(w, job: Dictionary, inventory: Dictionary) -> Dictionary:
	if job.is_empty() or job.has("lines") or job.has("facility") or job.has("manifest") \
			or not Shop._count(job.get("born"), w.now) or w.districts[job.source].output != FOOD:
		return _no("supply")
	if not Shop._count(job.get("units"), w.LOT) or job.units == 0 or not Shop._count(job.get("goods_value")) \
			or job.goods_value == 0 or job.goods_value % job.units or not Shop._count(job.get("fee")) or job.fee == 0:
		return _no("invoice")
	var distance: float = w.distance_between(job.source, job.dest)
	var base_fee: int = w.freight_quote(job.units, distance)
	if job.fee < base_fee or job.fee > (w.freight_quote(w.LOT, distance) if job.has("waiting_since") else base_fee):
		return _no("invoice")
	if job.units > inventory.loose or job.units > inventory.slots:
		return _no("supply")
	if w.supply_gap(job.dest, FOOD, true) < job.units:
		return _no("covered")
	if w.Exchange.budget(w, job.dest) < w.GALLEY_FEE + w.Exchange.WAGE:
		return _no("budget")
	return {"ok": true, "job": job.duplicate(true)}


static func _dock_room(w, dest: int) -> int:
	var booked: int = w.company.incoming(dest, FOOD, w.PORTS) + w.transit.incoming(dest, FOOD)
	return w.MAX_STOCK - w.ports[str(dest)].stock[FOOD] - booked


static func _route(w, source: int, dest: int, carrier: int) -> bool:
	if source == dest or not w.districts.has(source) or not w.districts.has(dest) \
			or not w.FLEET.has(carrier) or not w.ships.has(str(carrier)):
		return false
	var sector: int = w.R.CONTACTS[carrier].sector
	for site: int in [source, dest, w.ships[str(carrier)].site]:
		if not w.PORTS.has(site) or not w.ports.has(str(site)) or w.R.CONTACTS[site].sector != sector:
			return false
	return true


## A free regional NPC has exactly one LOT hold. FLEET[id][1] is its
## speciality and FLEET[id][2] its speed. Neither is cargo capacity.
static func quote(w, source: int, dest: int, carrier: int, allow_wait := false) -> Dictionary:
	if not _route(w, source, dest, carrier):
		return _no("route")
	var s: Dictionary = w.ships[str(carrier)]
	if s.phase != "idle" or s.job != "" or not s.plan.is_empty() or s.until > w.now:
		return _no("busy")
	for other: Dictionary in w.jobs.values():
		if other.owner == carrier:
			return _no("busy")
	var port: Dictionary = w.ports[str(dest)]
	var current: Dictionary = w.jobs.get(str(dest), {})
	var bakery: bool = w.districts[dest].id == "homes"
	if not current.is_empty() and (bakery or current.get("source") != source or current.get("dest") != dest \
			or current.get("good") != FOOD or current.get("phase") != "open" or current.get("owner") != -1):
		return _no("reserved")
	if bakery:
		if w.districts[source].need == FOOD:
			return _no("supply")
		if not port.has("bakery"):
			return _no("facility")
		if (port.has("freight_wait") and not allow_wait) or w.supply_gap(dest, Board.FUEL) > 0:
			return _no("reserved")
	elif w.districts[dest].need != FOOD:
		return _no("demand")
	var inventory := _inventory(w, source, current)
	if not inventory.ok:
		return inventory
	var price: int = w.ports[str(s.site)].pump_price
	if price <= 0 or not Shop._count(s.fuel, w.HAULER_TANK) or not Shop._count(s.credits, Shop.MONEY):
		return _no("fuel")
	var trip := Review.flight(w, s, source, dest, w.pump_stock(s.site), price)
	if trip.is_empty():
		return _no("fuel")
	var offer := _pack(w, source, dest, inventory, trip) if bakery else _ordinary(w, current, inventory)
	if not offer.ok:
		return offer
	var job: Dictionary = offer.job
	if not bakery and _dock_room(w, dest) < job.units:
		return _no("storage")
	var handling: int = w.handling_due(trip.cash + job.fee, dest, job.units)
	var net: int = job.fee - trip.cost - handling
	if net <= 0:
		return _no("margin")
	var plan: Array = w.Planner.itinerary(s.site, source, dest, false, w.distance_between)
	if plan.is_empty():
		return _no("route")
	return {"ok": true, "version": VERSION, "carrier": carrier, "origin": s.site, "job": job,
			"id": Board.freight_id(job), "plan": plan, "total": w.purchase_total(job),
			"burn": w.leg_fuel(s.site, source) + w.leg_fuel(source, dest), "topup": trip.topup,
			"pump_price": price, "fuel_cost": trip.cost, "handling": handling, "net": net}


## Call on the simulation writer only. Never publish a separate open bakery
## order. Claim and start the existing itinerary in the same director turn.
static func dispatch(w, shown: Dictionary, allow_wait := false) -> Dictionary:
	if not shown.get("job") is Dictionary or not shown.get("carrier") is int \
			or not shown.job.get("source") is int or not shown.job.get("dest") is int:
		return _no("invalid")
	var current := quote(w, shown.job.source, shown.job.dest, shown.carrier, allow_wait)
	if not current.ok or shown != current:
		return _no("stale")
	var key := str(current.job.dest)
	var packed: bool = current.job.has("lines")
	if packed:
		w.jobs[key] = current.job.duplicate(true)
	var job: Dictionary = w.jobs[key]
	var s: Dictionary = w.ships[str(current.carrier)]
	w.assign_job(current.carrier, s, key)
	if job.owner != current.carrier:
		if packed:
			w.jobs.erase(key)
		return _no("busy")
	job.manifest = _terms(job)
	if packed:
		w.ports[key].erase("freight_wait")
		w.ports[key].bakery.revision += 1
	return current


# Keep the accepted terms through both legs. No repricing after a change
# in pump tariff, customer demand or the supplier's remaining stock.
static func _terms(job: Dictionary) -> Dictionary:
	var cargo := []
	for row: Dictionary in job.get("lines", []):
		cargo.append([row.batch_id, row.sku, row.goods_value, row.fee])
	return {"version": VERSION, "id": Board.freight_id(job), "carrier": job.owner,
			"units": job.units, "goods_value": job.goods_value, "fee": job.fee,
			"facility": job.get("facility", ""), "cargo": cargo}


# Validate before looking up or consuming any single crate. Job money is
# paid by settle_freight, so every delivered row must reconcile to it.
static func valid_invoice(w, job: Dictionary) -> bool:
	if job.get("phase") not in ["claimed", "aboard"] or job.get("good") != FOOD \
			or not Shop._count(job.get("units"), w.LOT) or job.units == 0 \
			or not Shop._count(job.get("fee")) or job.fee == 0 or not Shop._count(job.get("goods_value")) \
			or job.goods_value == 0 or not Shop._count(job.get("born"), w.now) \
			or not job.get("source") is int or not job.get("dest") is int or not job.get("owner") is int \
			or not _route(w, job.source, job.dest, job.owner):
		return false
	if not job.has("lines"):
		return w.districts[job.source].output == FOOD and w.districts[job.dest].need == FOOD \
				and job.goods_value % job.units == 0 and not job.has("facility") and job.get("manifest") == _terms(job)
	if not job.lines is Array or job.lines.size() != job.units or not Shop._id(job.get("facility")) \
			or w.districts[job.dest].id != "homes" or w.districts[job.source].need == FOOD:
		return false
	var distance: float = w.distance_between(job.source, job.dest)
	if job.fee < w.freight_quote(job.units, distance) or job.fee > w.freight_quote(w.LOT, distance):
		return false
	var seen := {}
	var value := 0
	for i in job.lines.size():
		var row: Variant = job.lines[i]
		if not row is Dictionary or not Shop._id(row.get("batch_id")) or seen.has(row.batch_id) \
				or not Shop._id(row.get("sku")) or not Shop._count(row.get("goods_value")) or row.goods_value == 0 \
				or not Shop._count(row.get("fee")) or row.fee != job.fee / job.units + int(i < job.fee % job.units):
			return false
		if row.size() != 4 or not _through(w.ports[str(job.dest)], job.source, row.batch_id, row.sku, row.goods_value, job.born):
			return false
		seen[row.batch_id] = true
		value += row.goods_value
	return value == job.goods_value and job.get("manifest") == _terms(job)


static func _receiving(w, job: Dictionary) -> Dictionary:
	if not job.has("lines"):
		return {"ok": true} if _dock_room(w, job.dest) >= job.units else _no("storage")
	var p := point(w, job.dest, false)
	if p.get("site") != job.facility:
		return _no("facility")
	var request := needs(p)
	if not request.ok:
		return request
	var lots := []
	for i in job.lines.size():
		var row: Dictionary = job.lines[i]
		if request.room.get(row.sku, 0) < 1:
			return _no("storage")
		request.room[row.sku] -= 1
		var key := "%s/%d" % [job.manifest.id, i]
		for lot: Dictionary in p.lots:
			if lot.id == key or lot.get("batch_id") == row.batch_id:
				return _no("duplicate")
		lots.append({"id": key, "sku": row.sku, "phase": "delivered", "units": 1, "left": 1,
				"goods_value": row.goods_value, "fee": row.fee, "batch_id": row.batch_id,
				"source": job.source, "dest": job.dest, "carrier": job.owner, "at": w.now})
	return {"ok": true, "lots": lots}


static func _collection(w, job: Dictionary) -> Dictionary:
	var inventory := _inventory(w, job.source, job)
	if not inventory.ok:
		return inventory
	if w.ports[str(job.source)].stock[FOOD] < w.reserved_exports(job.source, FOOD):
		return _no("supply")
	if not job.has("lines"):
		return {"ok": true} if inventory.loose >= job.units else _no("supply")
	for row: Dictionary in job.lines:
		var c: Dictionary = inventory.free.get(row.batch_id, {})
		if c.get("sku") != row.sku or c.goods_value != row.goods_value:
			return _no("supply")
		var buyer: Dictionary = w.ports[str(job.dest)]
		if buyer.has("connections"):
			var link: Dictionary = buyer.connections.via[row.batch_id]
			if not Route.onward(job.source, job.dest, c) or c.get("relay_id") != link.get("relay") or c.get("lot") != link.get("lot"):
				return _no("invoice")
	return {"ok": true}


## The director retains ownership of the queue until the whole invoice
## is executable. No client acknowledgement can advance a booked shipment.
static func service(w, carrier: int, finish: Callable = Callable()) -> Dictionary:
	var s: Dictionary = w.ships.get(str(carrier), {})
	if s.get("phase") != "service" or s.until > w.now or s.site != s.to:
		return _no("berth")
	var port: Dictionary = w.ports.get(str(s.site), {})
	if port.is_empty() or port.queue.is_empty() or port.queue.front() != carrier:
		return _no("queue")
	var job: Dictionary = w.jobs.get(s.job, {})
	if job.get("owner") != carrier or not valid_invoice(w, job) or s.job != str(job.dest):
		return _no("invoice")
	var pickup: bool = job.phase == "claimed"
	if s.site != (job.source if pickup else job.dest) \
			or s.plan != w.Planner.itinerary(s.site, job.source, job.dest, not pickup, w.distance_between):
		return _no("route")
	if not Shop._count(s.fuel, w.HAULER_TANK) or (pickup and s.fuel < w.leg_fuel(job.source, job.dest)):
		return _no("fuel")
	var buyer: Dictionary = w.ports[s.job]
	if not Shop._count(s.credits, Shop.MONEY - job.fee) or not Shop._count(buyer.credits, Shop.MONEY) \
			or not Shop._count(w.ports[str(job.source)].credits, Shop.MONEY - job.goods_value) \
			or w.available_credits(job.dest, true) < w.purchase_total(job):
		return _no("budget")
	var intake := _receiving(w, job)
	if not intake.ok:
		return intake
	if pickup:
		var supply := _collection(w, job)
		if not supply.ok:
			return supply
	var before: int = s.credits
	if finish.is_valid():
		finish.call(carrier, s)
	else:
		w._finish_service(carrier, s)
	if job.phase != ("aboard" if pickup else "delivered"):
		return _no("service")
	port.queue.pop_front()
	var receipt := {"ok": true, "id": job.manifest.id, "phase": job.phase, "at": w.now,
			"carrier": carrier, "source": job.source, "dest": job.dest, "units": job.units,
			"goods_value": job.goods_value, "fee": job.fee, "version": VERSION}
	if pickup:
		# collect_lot has already withdrawn the physical pallets.
		for row: Dictionary in job.get("lines", []):
			port.food_crates.erase(row.batch_id)
		return receipt
	receipt.handling = before + job.fee - s.credits
	if job.has("lines"):
		# Homes export class 0 and import class 2. The director does not
		# create a class-0 SupplyTrace here. Cross-dock the same pallets
		# directly to the reserved ingredient bins, once, on this tick.
		Board.transfer(buyer, FOOD, -job.units)
		buyer.bakery.lots.append_array(intake.lots)
		buyer.bakery.revision += 1
		receipt.lots = intake.lots.duplicate(true)
		if buyer.has("connections"):
			for lot: Dictionary in intake.lots:
				var link: Dictionary = buyer.connections.via[lot.batch_id]
				link.position = lot.id
				link.received = lot.at
				link.fee = lot.fee
				link.carrier = lot.carrier
				link.places = job.units
				link.bill = job.fee
			buyer.connections.freight_reason = ""
	return receipt
