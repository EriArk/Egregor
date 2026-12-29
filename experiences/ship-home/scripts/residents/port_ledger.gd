# SPDX-License-Identifier: GPL-3.0-or-later
extends RefCounted
## Extra port and NPC books for an isolated, base-restored Director.
## No Director preload, production, service, payments or new accounts.
const Mill = preload("mill.gd")
const Store = preload("store_decode.gd")
const Food = Mill.Food
const Shop = Food.Shop
const PORT_FIELDS := ["mill", "food_crates", "bakery"]
const JOB_FIELDS := ["manifest", "lines", "facility"]


# Copy just our field trees. Keep the other owners' fields (including
# relay) intact and never normalise numbers in the original snapshot.
static func _stage(w, records: Dictionary, keys: Array, changed: Dictionary) -> bool:
	for key in records:
		var row: Variant = records[key]
		if not row is Dictionary:
			return false
		var entry := {}
		for field: String in keys:
			if not row.has(field):
				continue
			if entry.is_empty():
				if not key is String or not key.is_valid_int() or str(int(key)) != key or not w.PORTS.has(int(key)):
					return false
				entry = row.duplicate()
			var value: Variant = Store.copy(w, row[field])
			if field == "lines":
				if not value is Array or value.size() > w.LOT:
					return false
			elif field == "facility":
				if not Shop._id(value):
					return false
			elif not value is Dictionary:
				return false
			entry[field] = value
		if not entry.is_empty():
			changed[key] = entry
	return true


## Call only after normal base validation and restore, on the detached
## candidate for schema 10 or 11. -1 rejects it. Otherwise add this amount
## once to balances. With apply=false even success leaves every field alone.
static func restore(w, apply := true) -> int:
	var ports := {}
	var jobs := {}
	if not _stage(w, w.ports, PORT_FIELDS, ports) or not _stage(w, w.jobs, JOB_FIELDS, jobs):
		return -1
	if ports.is_empty() and jobs.is_empty():
		return 0
	# Food and Mill must see the same order objects as reserved_exports,
	# including the identity check that excludes a shipment's own hold.
	var original_ports: Dictionary = w.ports
	var original_jobs: Dictionary = w.jobs
	w.ports = original_ports.merged(ports, true)
	w.jobs = original_jobs.merged(jobs, true)
	var amount := _money(w, ports, jobs)
	if amount < 0 or not apply:
		w.ports = original_ports
		w.jobs = original_jobs
	return amount


static func _take(seen: Dictionary, id: String) -> bool:
	if seen.has(id):
		return false
	seen[id] = true
	return true


# Director also checks all owners, routes and queues, including ordinary
# freight. A manifest must still be executable at this precise leg.
static func _carrier(w, key: String, job: Dictionary) -> bool:
	var id: int = job.owner
	var s: Dictionary = w.ships[str(id)]
	var loaded: bool = job.phase == "aboard"
	if s.job != key or s.start < job.born or s.start > w.now or not Shop._count(s.fuel, w.HAULER_TANK) \
			or s.plan != w.Planner.itinerary(s.site, job.source, job.dest, loaded, w.distance_between) \
			or s.plan.is_empty() or (not loaded and s.fuel < w.leg_fuel(job.source, job.dest)):
		return false
	for other in w.jobs:
		if other != key and w.jobs[other].owner == id:
			return false
	for ship in w.ships:
		if ship != str(id) and w.ships[ship].job == key:
			return false
	var queued := 0
	for port: Dictionary in w.ports.values():
		queued += port.queue.count(id)
	var dock: int = job.dest if loaded else job.source
	if s.to != dock:
		return false
	if s.phase == "flight":
		return queued == 0 and s.plan[0][0] == "fly" and s.until > w.now
	if s.site != dock:
		return false
	if s.phase == "distress":
		return loaded and queued == 0
	var queue: Array = w.ports[str(dock)].queue
	return queued == 1 and id in queue and (s.phase == "queue" or
			(s.phase == "service" and queue.front() == id and s.until == s.start + w.SERVICE_TIME))


static func _shipment(w, key: String, job: Dictionary, crates: Dictionary, positions: Dictionary) -> bool:
	if not Food.valid_invoice(w, job) or key != str(job.dest) or not _carrier(w, key, job) \
			or job.get("surplus", false) != (w.PORTS[job.source][0] != Food.FOOD) \
			or w.supply.lots.has(job.manifest.id) or w.ports[key].credits < w.purchase_total(job) \
			or not Food._receiving(w, job).ok:
		return false
	if job.phase == "claimed" and not Food._collection(w, job).ok:
		return false
	if not job.has("lines"):
		var distance: float = w.distance_between(job.source, job.dest)
		var base: int = w.freight_quote(job.units, distance)
		return job.fee >= base and job.fee <= (w.freight_quote(w.LOT, distance) if job.has("waiting_since") else base)
	if job.has("waiting_since") or w.ports[key].bakery.revision == 0:
		return false
	for i in job.lines.size():
		var row: Dictionary = job.lines[i]
		if row.size() != 4 or not _take(positions, "%s/%d" % [job.manifest.id, i]):
			return false
		# Until loading, the label and the board row are the SAME pallet.
		# Once aboard no ready or received copy may exist anywhere.
		if job.phase == "aboard" and not _take(crates, row.batch_id):
			return false
	return true


static func _labels(w, site: int, port: Dictionary, crates: Dictionary) -> bool:
	var rows: Dictionary = port.food_crates
	if rows.is_empty():
		return true
	if not w.districts.has(site) or rows.size() > w.MAX_STOCK or not Food._inventory(w, site, {}).ok:
		return false
	if Food._dock_room(w, site) < 0:
		return false
	for id: String in rows:
		var row: Dictionary = rows[id]
		if not _take(crates, id) or not Shop._count(row.get("born", 0), w.now):
			return false
		# Mill checks its own crop labels at the garden. A forwarded
		# label has a different current supplier, verified by Food.
		if site == Mill.GARDEN and not port.has("mill") and (id.begins_with(Mill.PREFIX) or row.sku == "flour"):
			return false
	return true


static func _mill(w, site: int, port: Dictionary, busy: Dictionary) -> int:
	var view := Mill.read(w, site)
	if not view.ok or view.room < view.work.get("units", 0):
		return -1
	var duty: Dictionary = port.mill.shift
	var active: bool = not view.work.is_empty()
	if not Store.shift(duty, "miller", active) or not duty.state.get("grain_ripe") is bool \
			or duty.slot < view.receipt.get("born", 0) / w.Service.SHIFT:
		return -1
	if active and (not duty.state.grain_ripe or not _take(busy, Mill.WORKER) \
			or not w.ports[str(view.work.dest)].has("bakery")):
		return -1
	return view.money


# The board releases an order on delivery. A retained line still has its
# own original address, carrier, unloading time and one paid measure.
static func _lot(w, site: int, lot: Dictionary, book: Dictionary) -> bool:
	if lot.left == 0 or not _take(book.positions, lot.id):
		return false
	if not (lot.has("batch_id") or lot.has("source") or lot.has("dest") or lot.has("carrier")):
		# Shop also supports locally received, multi-measure invoices.
		return not w.supply.lots.has(lot.id) and not (lot.id.begins_with("lot-") and "/" in lot.id) \
				and Shop._count(lot.get("at", 0), w.now)
	if lot.units != 1 or lot.get("dest") != site or not Shop._id(lot.get("batch_id")) \
			or not _take(book.crates, lot.batch_id) or not Shop._count(lot.get("at"), w.now) \
			or not Shop._count(lot.get("source")) or not Shop._count(lot.get("carrier")) \
			or not Food._route(w, lot.source, site, lot.carrier) or w.districts[lot.source].need == Food.FOOD \
			or lot.goods_value == 0 or lot.fee == 0:
		return false
	var prefix: String = "lot-%d-%d-" % [lot.source, site]
	var parts: PackedStringArray = lot.id.trim_prefix(prefix).split("/")
	if parts.size() != 2 or not parts[0].is_valid_int() or not parts[1].is_valid_int():
		return false
	var born := int(parts[0])
	var i := int(parts[1])
	var id := Food.Board.freight_id({"source": lot.source, "dest": site, "born": born})
	if not Shop._count(born, lot.at) or not Shop._count(i, w.LOT - 1) or lot.id != "%s/%d" % [id, i] \
			or w.supply.lots.has(id) or (w.jobs.has(str(site)) and Food.Board.freight_id(w.jobs[str(site)]) == id):
		return false
	# The surviving subset must still be in unloading order. The first
	# measures carry any indivisible remainder, never the last ones.
	var arrival := Vector2i(lot.carrier, lot.at)
	if book.arrivals.get(arrival, id) != id:
		return false
	book.arrivals[arrival] = id
	var prior: Dictionary = book.trips.get(id, {})
	if not prior.is_empty() and (prior.arrival != arrival or i <= prior.index \
			or lot.fee > prior.fee or lot.fee < prior.first - 1):
		return false
	book.trips[id] = {"arrival": arrival, "index": i, "first": prior.get("first", lot.fee), "fee": lot.fee}
	# Receipts are a rolling window, not permanent proof of provenance.
	var units := i + 1
	var confirmed: bool = w.freight_receipts.size() == w.RECEIPT_LIMIT and lot.at <= w.freight_receipts.front().at
	for receipt: Dictionary in w.freight_receipts:
		if receipt.at == lot.at and receipt.dest == site and receipt.good == Food.FOOD:
			if receipt.source != lot.source or receipt.carrier != lot.carrier or i >= receipt.units:
				return false
			confirmed = true
			units = receipt.units
			break
	var rate: int = w.freight_quote(1, w.distance_between(lot.source, site))
	return confirmed and lot.fee >= rate and lot.fee <= (w.LOT * rate + units - 1 - i) / units


static func _bakery(w, site: int, port: Dictionary, book: Dictionary) -> int:
	if w.districts.get(site, {}).get("id") != "homes":
		return -1
	var p := Food.point(w, site)
	var hold: int = port.bakery.held.get(Shop.TILL, 0) if not p.is_empty() else 0
	var incoming: bool = w.jobs.get(str(site), {}).has("lines")
	if p.is_empty() or not _take(book.sites, p.site) or not Store.valid(p, hold, book.drawn) \
			or p.revision > Shop.MONEY - int(incoming) - int(not p.work.is_empty()):
		return -1
	if site == 14:
		var habitat := Mill.Biome.describe("glass-atoll", w.R.ISLANDS[site][2])
		if p.at > Mill.Trial.minutes({"habitat": habitat}, w.now):
			return -1
	if not p.work.is_empty() and not _take(book.busy, p.work.worker):
		return -1
	for lot: Dictionary in p.lots:
		if not _lot(w, site, lot, book):
			return -1
	var money := 0
	for account: String in p.cash:
		if account == Shop.TILL:
			continue
		if account != Shop.STORE and not _take(book.accounts, account):
			return -1
		if money > Shop.MONEY - p.cash[account]:
			return -1
		money += p.cash[account]
	return money


# A distinct member of a relief team is identified by their ticket and
# seat. A commuter also has a stable key while changing ferries.
static func _available(w, busy: Dictionary) -> bool:
	if busy.is_empty():
		return true
	for person: Dictionary in w.travellers():
		if busy.has(person.id):
			return false
	for row: Dictionary in w.transit.workers:
		var id: String = w.Exchange.person_id(row)
		if busy.has(id) or busy.has(id + "/0"):
			return false
	var teams: Array = w.duty.values()
	if not w.commuters.is_empty():
		teams.append(w.commuters)
	for team: Dictionary in teams:
		for seat in int(team.seats):
			if busy.has("line-%d-%d/%d" % [team.origin, team.slot, seat]):
				return false
	return true


static func _money(w, ports: Dictionary, jobs: Dictionary) -> int:
	var book := {"crates": {}, "positions": {}, "drawn": {}, "busy": {}, "sites": {},
			"accounts": {}, "arrivals": {}, "trips": {}}
	for key: String in jobs:
		if not _shipment(w, key, jobs[key], book.crates, book.positions):
			return -1
	var money := 0
	for key: String in ports:
		var port: Dictionary = ports[key]
		var site := int(key)
		if port.has("food_crates") and not _labels(w, site, port, book.crates):
			return -1
		if port.has("mill"):
			var mill := _mill(w, site, port, book.busy)
			if mill < 0 or not _take(book.accounts, Mill.WORKER) or money > Shop.MONEY - mill:
				return -1
			money += mill
		if port.has("bakery"):
			var bakery := _bakery(w, site, port, book)
			if bakery < 0 or money > Shop.MONEY - bakery:
				return -1
			money += bakery
	if not _available(w, book.busy):
		return -1
	for id in book.drawn:
		if book.positions.has(id):
			return -1
	return money
