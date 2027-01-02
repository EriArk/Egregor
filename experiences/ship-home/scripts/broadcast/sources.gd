# SPDX-License-Identifier: GPL-3.0-or-later
extends RefCounted
## Read only the pilot's local Director. The free text bulletin, network
## manifests, personal radio, coordinates, passenger and player names stay out.
const Director = preload("../region_director.gd")
const Clips = preload("clipping.gd")
const R = Director.R
const Line = Director.Line
const Board = Director.Board
const Yard = Director.Yard
const Service = Director.Service
const MONEY := 2_147_483_647

var w: Director
var issue: Clips
var ports := {}
var held := {}
var mine := false


func read(world: Director, out: Clips, access: Dictionary) -> void:
	w = world
	issue = out
	var contacts: Variant = access.get("contacts")
	if not (contacts is Array or contacts is PackedInt32Array) or contacts.size() > R.CONTACTS.size():
		return
	for id in contacts:
		if not Director.valid_site(id) or R.CONTACTS[int(id)].sector != issue.sector:
			continue
		var port: Variant = w.ports.get(str(int(id)))
		if port is Dictionary and _warehouse(port):
			ports[int(id)] = port
	if ports.is_empty():
		return
	_receipts()
	_batches()
	_history()
	_transport()
	if not _reservations():
		return
	var local := is_same(access.get("local_freight"), true)
	var desk: Variant = access.get("desk")
	for site: int in ports:
		var port: Dictionary = ports[site]
		_production(site, port)
		var job: Variant = w.jobs.get(str(site))
		if local and job is Dictionary and ports.has(job.source):
			_contract(site, job, desk)
		elif job == null and port.has("freight_wait"):
			_wait(site, port.freight_wait)


static func _warehouse(port: Dictionary) -> bool:
	var stock: Variant = port.get("stock")
	if not stock is Array or stock.size() != Board.FUEL:
		return false
	for units in stock:
		if not Director.whole(units, 0, Director.MAX_STOCK + Director.LOT):
			return false
	return Director.whole(port.get("fuel"), 0, Director.DEPOT_CAPACITY) \
			and Director.whole(port.get("pump_price"), 1, MONEY) \
			and Director.whole(port.get("credits"), 0, MONEY)


# Bound the pass by the number of import slots, not by a save's keys.
# A malformed reservation makes free stock and open offers unverifiable.
func _reservations() -> bool:
	if w.jobs.size() > Director.PORTS.size():
		return false
	for key in w.jobs:
		var j: Variant = w.jobs[key]
		if not j is Dictionary or not Director.valid_site(j.get("source")) or not Director.valid_site(j.get("dest")):
			return false
		if not key is String or key != str(int(j.dest)) or j.source == j.dest:
			return false
		if R.CONTACTS[int(j.source)].sector != R.CONTACTS[int(j.dest)].sector:
			return false
		if not Director.whole(j.get("good"), 0, Board.FUEL) or not Director.whole(j.get("units"), 1, Director.LOT):
			return false
		if not Director.whole(j.get("born"), 0, w.now) or not Director.whole(j.get("owner"), Director.CAPTAIN, R.CONTACTS.size() - 1):
			return false
		if j.get("phase") not in ["open", "claimed", "aboard"] or (j.phase == "open") != (j.owner == -1):
			return false
		if j.owner == Director.CAPTAIN:
			if mine:
				return false
			mine = true
		if j.phase != "aboard" and ports.has(j.source):
			var slot := Vector2i(int(j.source), int(j.good))
			held[slot] = held.get(slot, 0) + int(j.units)
			if held[slot] > Board.quantity(ports[j.source], int(j.good)):
				return false
	return true


func _contract(site: int, j: Dictionary, desk: Variant) -> void:
	var own: bool = j.owner == Director.CAPTAIN
	if not own and (j.phase != "open" or mine):
		return
	var budget: int = ports[site].credits
	if not Director.whole(j.get("fee"), 1, budget) or not Director.whole(j.get("goods_value"), 0, budget - int(j.fee)):
		return
	if int(j.goods_value) % int(j.units) != 0:
		return
	if j.has("waiting_since") and (j.good == Board.FUEL or not Director.whole(j.waiting_since, 0, int(j.born) - Service.SHIFT)):
		return
	if j.good == Board.FUEL:
		if j.source != Director.fuel_platform(site) or ports[site].fuel + j.units * Board.CANISTER > Director.DEPOT_CAPACITY:
			return
	elif not Director.port_service(site).get("inputs", {Director.PORTS[site][1]: 1}).has(j.good):
		return
	var lot := Board.freight_id(j)
	var facts := {"origin": int(j.source), "good": int(j.good), "units": int(j.units),
			"fee": int(j.fee), "goods_value": int(j.goods_value), "currency": "cr", "born": int(j.born)}
	var link := {}
	if own:
		link = {"key": "cargo/" + lot, "history": false}
	elif Director.valid_site(desk) and desk in [site, j.source] and w.devices.online() and w.devices.online("computer"):
		link = {"id": "freight-" + str(site), "lot": lot}
	issue.add("trade", "freight", site, "jobs", j.phase, facts, 95 if not link.is_empty() else 62, lot, -1, link)


func _wait(site: int, wait: Variant) -> void:
	if not wait is Dictionary or not Director.whole(wait.get("since"), 0, w.now - Service.SHIFT):
		return
	if not Director.whole(wait.get("good"), 0, Board.FUEL - 1) or wait.get("reason") not in Director.FreightReview.REASONS:
		return
	if not Director.port_service(site).get("inputs", {Director.PORTS[site][1]: 1}).has(wait.good):
		return
	issue.add("trade", "unfilled", site, "ports.freight_wait", wait.reason,
			{"good": int(wait.good), "since": int(wait.since)}, 75, str(int(wait.since)))


func _production(site: int, port: Dictionary) -> void:
	# pump_stock already deducts both desks' uncollected canisters.
	var fuel := w.pump_stock(site)
	if fuel >= 0 and (fuel <= Director.REORDER_FUEL or port.pump_price != Director.PUMP_PRICE):
		issue.add("trade", "pump", site, "ports", "stock",
				{"units": fuel, "unit_price": int(port.pump_price), "currency": "cr"}, 60)
	var recipe := Director.port_service(site)
	if recipe.is_empty():
		var town: Dictionary = Director.districts.get(site, {})
		if town.is_empty() or Director.Life.awaiting_collection(town, port.stock, Director.MAX_STOCK):
			return
		_shortage(site, port, town.need, Director.League.shift_cost(town))
		return
	if not Director.whole(port.get("batch_due"), 0, w.now + int(recipe.cycle)) or not Director.whole(port.get("batches"), 0, w.now):
		return
	var kind := "shipyard" if Director.is_yard(site) else "workshop"
	var data := {"good": int(recipe.good), "stock": int(port.stock[recipe.good]), "batches": int(port.batches)}
	if port.batch_due > 0:
		if port.batch_due > w.now and int(port.batch_due) % 30 == 0 and Yard.has_space(port.stock, Director.MAX_STOCK, recipe):
			data.due = int(port.batch_due)
			issue.add("trade", kind, site, "ports", "working", data, 70, str(data.due))
	elif not Yard.has_space(port.stock, Director.MAX_STOCK, recipe):
		issue.add("trade", kind, site, "ports", "storage", data, 68)
	elif not port.has("melt"):
		for good: int in recipe.inputs:
			_shortage(site, port, good, recipe.inputs[good])


func _shortage(site: int, port: Dictionary, good: int, required: int) -> void:
	var free := int(port.stock[good]) - int(held.get(Vector2i(site, good), 0))
	if free < required:
		issue.add("trade", "shortage", site, "ports", "next_batch",
				{"good": good, "available": free, "required": required}, 80, str(good))


# One commercial import slot per destination. Group the surviving receipts,
# not messages about them from the captain's log, provenance or news feed.
func _receipts() -> void:
	if w.freight_receipts.size() > Director.RECEIPT_LIMIT:
		return
	var groups := {}
	var seen := {}
	for r in w.freight_receipts:
		if not r is Dictionary or not issue.recent(r.get("at")) or not _route(r.get("source"), r.get("dest")):
			continue
		if not Director.whole(r.get("good"), 0, Board.FUEL) or not Director.whole(r.get("units"), 1, Director.LOT):
			continue
		if not Director.whole(r.get("carrier"), Director.CAPTAIN, R.CONTACTS.size() - 1):
			continue
		var carrier := int(r.carrier)
		if carrier != Director.CAPTAIN and not Director.HAULERS.has(carrier) and carrier not in Director.RESPONDERS:
			continue
		if carrier != Director.CAPTAIN and R.CONTACTS[carrier].sector != issue.sector:
			continue
		if carrier in Director.RESPONDERS and r.good != Board.FUEL:
			continue
		if r.good == Board.FUEL and r.source != Director.fuel_platform(r.dest):
			continue
		var stamp := Vector2i(int(r.dest), int(r.at))
		if seen.has(stamp):
			continue
		seen[stamp] = true
		var key := Vector3i(int(r.source), int(r.dest), int(r.good))
		if not groups.has(key):
			groups[key] = {"origin": key.x, "good": key.z, "units": 0, "trips": 0, "first": int(r.at), "last": int(r.at)}
		var group: Dictionary = groups[key]
		group.units += int(r.units)
		group.trips += 1
		group.first = mini(group.first, r.at)
		group.last = maxi(group.last, r.at)
	for key: Vector3i in groups:
		var group: Dictionary = groups[key]
		issue.add("news", "delivery", key.y, "freight_receipts", "received", group, 85,
				"%d/%d/%d" % [key.x, key.z, group.last], group.last)


func _route(a: Variant, b: Variant) -> bool:
	return Director.valid_site(a) and Director.valid_site(b) and a != b and ports.has(int(a)) and ports.has(int(b))

# Only look up lots by completed local receipts. Two supplies used in
# one shift describe the same output. Never sum the yield per ingredient.
func _batches() -> void:
	if w.deliveries.size() > Director.LOG_SIZE:
		return
	for r in w.deliveries:
		if not r is Dictionary or not is_same(r.get("family"), "freight") or not is_same(r.get("outcome"), "Delivered"):
			continue
		if not _route(r.get("source"), r.get("dest")) or not issue.recent(r.get("at")):
			continue
		if not r.get("id") is String or r.id.length() > 64 or not Director.whole(r.get("units"), 1, Director.LOT):
			continue
		var lot: Variant = w.supply.lots.get(r.id)
		if not lot is Dictionary or not Director.whole(lot.get("born"), 0, r.at) or lot.get("carrier") != Director.CAPTAIN:
			continue
		if lot.get("source") != r.source or lot.get("dest") != r.dest or lot.get("at") != r.at or lot.get("units") != r.units:
			continue
		if Board.freight_id(lot) != r.id or not lot.get("runs") is Array or lot.runs.size() > r.units:
			continue
		var recipe := Director.port_service(r.dest)
		if recipe.is_empty() or not recipe.inputs.has(lot.get("good")):
			continue
		for run in lot.runs:
			if not run is Dictionary or not issue.recent(run.get("done")) or not Director.whole(run.get("start"), r.at, run.done):
				continue
			if run.done - run.start not in [recipe.cycle, maxi(30, int(recipe.cycle) - 30)]:
				continue
			if run.get("made") != recipe["yield"] or not Director.whole(run.get("used"), 1, r.units):
				continue
			issue.add("news", "batch", r.dest, "supply.lots", "completed",
					{"good": recipe.good, "units": recipe["yield"]}, 92, str(int(run.start)), run.done)


# Match completed work to a second structured fact. Never interpret a free
# text outcome or a signal job as a public incident.
func _history() -> void:
	if w.record.recent.size() > Director.Record.HISTORY:
		return
	for r in w.record.recent:
		if not r is Dictionary or not issue.recent(r.get("at")) or not is_same(r.get("actor"), "owner"):
			continue
		if not Director.valid_site(r.get("site")) or not ports.has(int(r.site)):
			continue
		var site := int(r.site)
		if is_same(r.get("id"), "lark/0") and is_same(r.get("case"), "lark"):
			if site != Director.Rescue.INFIRMARY or w.rescue_story != "delivered" or r.get("track") != "rescue":
				continue
			if r.get("origin") != Director.Rescue.POD or r.get("units") != 2 or w.record.marks.get("lark") != 0:
				continue
			issue.add("news", "rescue", site, "record.recent", "ashore", {"people": 2}, 100,
					"lark", r.at, {"key": Director.Replay.LARK, "history": true})
		elif is_same(r.get("track"), "aid"):
			_aid(site, r)
		elif r.get("track") in Director.Orders.TYPES and Director.Orders.office(site,r.track):
			_orbit(site, r)


func _aid(site: int, r: Dictionary) -> void:
	if not Director.whole(r.get("origin"), 0, R.CONTACTS.size() - 1) or not Director.HAULERS.has(int(r.origin)):
		return
	var ship := int(r.origin)
	if R.CONTACTS[ship].sector != issue.sector:
		return
	var stream := "aid/" + str(ship)
	var start: Variant = w.record.marks.get(stream)
	if not Director.whole(start, 0, r.at) or not is_same(r.get("id"), "%s/%d" % [stream, start]):
		return
	if is_same(r.get("case"), "drive/%d/%d" % [ship, start]):
		issue.add("news", "assistance", site, "record.recent", "restarted", {}, 90, str(int(r.at)), r.at)


func _orbit(site: int, r: Dictionary) -> void:
	var stream := "%d/%s" % [site, r.track]
	var receipt: Variant = w.orbital.receipts.get(stream)
	if not receipt is Dictionary or not Director.whole(receipt.get("slot"), 0, floori(float(r.at) / Director.Orders.SHIFT)):
		return
	var slot := int(receipt.slot)
	if receipt.get("at") != r.at or receipt.get("port") != site or receipt.get("family") != r.track:
		return
	if not Director.whole(r.get("paid"), 1, MONEY) or receipt.get("paid") != r.paid:
		return
	var key := "orbital/v1/%d/%d/%s" % [site, slot, r.track]
	if not is_same(r.get("case"), key) or not is_same(r.get("id"), "orbit/%s/%d" % [stream, slot]):
		return
	issue.add("news", "mission", site, "orbital.receipts", r.track, {}, 90, key,
			r.at, {"key": key, "history": true})


func _transport() -> void:
	for line in Line.ROUTES.size():
		if line == Line.LINK:
			# Only the published timetable is available offline. No council
			# status, ballots, date of opening or cross-sector destination.
			if w.corridor in Line.PLANS:
				for site: int in Line.ROUTES[line]:
					if ports.has(site):
						issue.add("news", "linden", site, "corridor", w.corridor, {"line": line}, 60)
			continue
		var run := Line.service(w.now, line)
		if not _route(run.origin, run.dest):
			continue
		var facts := {"line": line, "destination": run.dest, "leave": run.leave, "arrive": run.arrive}
		var serial := "%d/%d" % [line, run.number]
		var crew := w.commuters
		if line == 0 and not run.docked and crew.get("leg") == run.number \
				and crew.get("origin") == run.origin and crew.get("dest") == run.dest:
			var group := Service.departure(run.origin, run.leave)
			if group.get("dest") == run.dest and group.slot == crew.get("slot") and group.seats == crew.get("seats") \
					and w.departures.get(str(int(run.origin))) == group.slot and group.seats <= Line.CAPACITY - 1 - run.riders:
				facts.people = group.seats
				issue.add("news", "crew", run.origin, "commuters", "aboard", facts, 98, serial, run.leave)
				continue
		issue.add("news", "ferry", run.origin, "public_line.service",
				"boarding" if run.docked else "crossing", facts, 55, serial)
	for site: int in ports:
		var team: Variant = w.duty.get(str(site))
		if not team is Dictionary or not _route(team.get("origin"), site) or Director.port_service(site).is_empty():
			continue
		if not Director.whole(team.get("until"), w.now + 1, w.now + Service.SHIFT) \
				or not Director.whole(team.get("slot"), 0, floori(float(w.now) / Service.SHIFT)):
			continue
		var arrived := int(team.until) - Service.SHIFT
		var start := int(team.slot) * Service.SHIFT
		var group := Service.departure(team.origin, start)
		if arrived < start or group.get("dest") != site or group.seats != team.get("seats"):
			continue
		if not Director.whole(w.departures.get(str(int(team.origin))), team.slot, floori(float(w.now) / Service.SHIFT)):
			continue
		issue.add("news", "crew", site, "duty", "on_shift",
				{"origin": int(team.origin), "people": group.seats, "until": int(team.until)}, 94, group.id, arrived)
