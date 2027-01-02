# SPDX-License-Identifier: GPL-3.0-or-later
extends RefCounted
## A backed-up island can supply a stalled yard in the same sector.
## The normal freight board still selects the supplier and prices the goods.
const R = preload("../egregore_regions.gd")
const Yard = preload("../yard_production.gd")


static func route(job: Dictionary) -> bool:
	if not job.has("waiting_since") or job.has("surplus") or job.has("facility") \
			or job.has("lines") or job.has("manifest"):
		return false
	var source: Dictionary = R.CONTACTS[int(job.source)]
	var dest: Dictionary = R.CONTACTS[int(job.dest)]
	return source.kind == "island" and source.sector == dest.sector and dest.get("shipyard",false) \
			and Yard.INPUTS.has(int(job.good))


# Quote before posting or again while signing the actual public lot. Its
# own units are included in reserved_exports once it is on the board.
static func contribution(w, job: Dictionary, at: int, support: int) -> int:
	if at != job.source or job.phase != "open" or job.units != w.LOT or not route(job):
		return 0
	var source: int = job.source
	var dest: int = job.dest
	var good: int = job.good
	if not w.districts.has(source):
		return 0
	var district: Dictionary = w.districts[source]
	var yard: Dictionary = w.ports[str(dest)]
	var recipe: Dictionary = w.port_service(dest)
	if district.output != good or not w.is_yard(dest) or not recipe.inputs.has(good):
		return 0
	var ours := is_same(w.jobs.get(str(dest)), job)
	var free: int = w.ports[str(source)].stock[good] - w.reserved_exports(source, good)
	if ours:
		free += int(job.units)
	var unpromised: Array = w.ports[str(source)].stock.duplicate()
	unpromised[good] = free
	if not w.Life.awaiting_collection(district, unpromised, w.MAX_STOCK) or free - job.units < district.reserve:
		return 0
	# One missing ingredient. Neither this order nor a future export is
	# itself a free production slot. Do not bid against a cast in progress.
	if yard.batch_due > 0 or w.Yard.cast_waiting(yard) or w.Yard.output_slots(yard, w.MAX_STOCK, recipe) < 1:
		return 0
	var stock: Array = yard.stock.duplicate()
	for item: int in recipe.inputs:
		stock[item] -= w.reserved_exports(dest, item)
	if stock[good] >= recipe.inputs[good]:
		return 0
	stock[good] += int(job.units)
	if not w.Yard.ready(stock, recipe):
		return 0
	var room: int = w.new_work_budget(dest, ours) - w.STATION_FLOAT - w.purchase_total(job)
	return clampi(room, 0, support)


# An actual local arrival or completed unloading, never a menu read.
# Only replace a stalled request, never a published or claimed lot.
static func landed(pc, site: int) -> bool:
	if pc.freight_port() != site or pc.use_shared_freight() or pc.visiting():
		return false
	return post(pc.ship.flight.avionics.world, site, pc)


static func post(w, site: int, pc=null) -> bool:
	if not w.districts.has(site):
		return false
	var good: int = w.districts[site].output
	if not Yard.INPUTS.has(good):
		return false
	var candidates: Array[int] = []
	for dest: int in w.PORTS:
		if w.is_yard(dest) and R.CONTACTS[dest].sector == R.CONTACTS[site].sector:
			var waiting: Dictionary = w.ports[str(dest)].get("freight_wait", {})
			if waiting.get("reason") == "margin" and waiting.get("good") == good and w.now - waiting.since >= w.Service.SHIFT:
				candidates.append(dest)
	candidates.sort_custom(func(a: int,b: int):
		var left: int = w.ports[str(a)].freight_wait.since
		var right: int = w.ports[str(b)].freight_wait.since
		return left < right if left != right else a < b)
	for dest: int in candidates:
		if _bid(w, site, dest, good, pc):
			return true
	return false


static func _bid(w, site: int, dest: int, good: int, pc) -> bool:
	var key := str(dest)
	var port: Dictionary = w.ports[key]
	var wait: Dictionary = port.freight_wait
	if w.jobs.has(key) or w.supply_gap(dest, good) < w.LOT or w.stock_room(dest, good) < w.LOT:
		return false
	if dest != w.fuel_platform(dest) and w.supply_gap(dest, w.Board.FUEL) > 0:
		return false
	var order: Dictionary = w.freight_offer(dest, good, w.LOT)
	if order.get("source") != site:
		return false
	order.waiting_since = wait.since
	var quote: Dictionary = w.captain_quote(order, site)
	if not quote.funded or not quote.has("yard"):
		return false
	w.jobs[key] = order
	port.erase("freight_wait")
	if pc == null:
		return true
	# Check the actual pilot, drive, hold and fuel. An existing job can win.
	var state: Dictionary = pc.Quay._read(pc, site)
	if state.code == "ready" and state.lot.id == w.Board.freight_id(order):
		return true
	w.jobs.erase(key)
	port.freight_wait = wait
	return false
