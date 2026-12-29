# SPDX-License-Identifier: GPL-3.0-or-later
extends RefCounted
## No second cash pool. Check the envelope before Director restores a detached
## world, then check its shared reservations in fits(). Numeric JSON is integral.
const M = preload("market.gd")
const Check = preload("../registry/ledger.gd")
const Trade = preload("../keel_book/trade.gd")
const Line = M.Line
const MAX_LINKS := 24
const MAX_BYTES := 3072
const STORED := ["reserved", "waiting", "blocked"]
const STAGES := ["reserved", "waiting", "blocked", "crossing", "quay", "aboard", "audit"]
const FIELDS := ["job", "source", "good", "price", "line", "leg", "plan", "stops", "threshold",
		"mill", "at", "phase", "step", "relief", "changed", "picked", "repair", "batch", "due", "done", "hauler", "quoted", "direct"]


static func valid(v: Dictionary, ports: Dictionary) -> bool:
	if not v.has("trade_office"):
		return _paid_stops(v, {})
	var data: Variant = v.trade_office
	if not Check.exact(data, ["owner", "serial", "order", "links", "last"]) or not data.owner is String \
			or not Check.valid_owner(data.owner) or not Check.whole(data.serial, 1, M.MAX) \
			or not Check.whole(v.get("now"), 0, M.MAX) or not data.order is Dictionary \
			or not data.links is Dictionary or data.links.size() > MAX_LINKS or not data.last is Array:
		return false
	if v.has("keel_book"):
		var bank: Variant = v.keel_book
		if not bank is Dictionary or not bank.get("pilot") is Dictionary or bank.pilot.get("id") != data.owner:
			return false
	for id in data.links:
		var link: Variant = data.links[id]
		if not id is String or id.length() > 32 or not link is Array or link.size() != 4 \
				or not Check.whole(link[0], 1, 7) or not Check.whole(link[1], 1, 32) or not Check.whole(link[2], 0, 31) \
				or not Check.whole(link[3], 1, int(data.serial)):
			return false
		var fields := str(id).split("/")
		if fields.size() != 3:
			return false
		var a := fields[0].to_int()
		var b := fields[1].to_int()
		var g := fields[2].to_int()
		if id != M.key(a, b, g) or a not in ports or b not in ports or a == b or g not in [0, 1, 2, 3]:
			return false
		if (int(link[0]) & M.REGULAR) != 0 and (int(link[0]) & M.TRIAL) == 0:
			return false
	if not data.last.is_empty():
		var last: Array = data.last
		if last.size() != 5 or not Check.whole(last[0], 1, int(data.serial)) or not Check.whole(last[1], 0, int(v.now)) \
				or not Check.whole(last[2], 0, M.MAX) or int(last[2]) not in ports \
				or not Check.whole(last[3], 0, M.MAX) or last[4] not in ["delivered", "cancelled", "returned", "closed"]:
			return false
		if not data.order.is_empty() and last[0] >= data.serial:
			return false
	if data.order.is_empty():
		if data.last.is_empty() or data.last[0] != data.serial:
			return false
	elif not _order(data.order, ports, int(v.now), str(v.get("corridor", ""))):
		return false
	return _paid_stops(v, data) and JSON.stringify(data).to_utf8_buffer().size() <= MAX_BYTES


# The Director supplies both records when restoring. A paid first stop
# cannot come back aboard, nor can an unpaid stop disappear on reload.
static func _paid_stops(v: Dictionary, data: Dictionary) -> bool:
	if not v.has("keel_book"):
		return true
	var bank: Variant = v.keel_book
	if not bank is Dictionary or not bank.get("sales") is Dictionary or not bank.sales.get("last") is Dictionary:
		return false
	var paid: Variant = bank.sales.last.get("office", 0)
	if not bank.get("alder") is Dictionary or not bank.alder.get("office", []) is Array:
		return false
	var rows: Array = bank.alder.get("office", [])
	if data.is_empty():
		return paid == 0 and rows.is_empty()
	var serial := int(data.serial)
	if not Check.whole(paid, 0, Trade.office_ref(serial, 2)):
		return false
	var imported: Dictionary = {}
	if not rows.is_empty():
		if not rows.back() is Dictionary or not Check.whole(rows.back().get("ref"), 1, Trade.office_ref(serial, 2)):
			return false
		if rows.back().ref >= Trade.office_ref(serial, 1):
			imported = rows.back()
			if paid >= Trade.office_ref(serial, 1):
				return false
	if data.order.is_empty():
		return imported.is_empty() or data.last[4] != "cancelled"
	var r: Dictionary = data.order
	# A split order may remain open long after the yard has used the first stop.
	for i in int(r.step):
		var stop: Dictionary = r.stops[i]
		if Trade.sample_import(r.source, stop.dest, r.good):
			return imported.get("ref") == Trade.office_ref(serial, i + 1) and imported.born == r.at \
				and imported.at >= r.picked and imported.price == r.price and imported.units == stop.units
	if not imported.is_empty():
		return false
	if r.source != Trade.R.HOME or r.step == 0:
		return paid < Trade.office_ref(serial, 1)
	return paid == Trade.office_ref(serial, int(r.step))


static func _order(r: Dictionary, ports: Dictionary, now: int, corridor: String) -> bool:
	if not Check.exact(r, FIELDS) or not r.job is String or (r.job not in M.TRADE and r.job not in M.LOGISTICS) \
			or r.job == "transfer_rerouted" or not Check.whole(r.source, 0, M.MAX) or int(r.source) not in ports \
			or not Check.whole(r.good, 0, M.FUEL) or not Check.whole(r.price, 1, 64) \
			or not Check.whole(r.line, -1, Line.ROUTES.size() - 1) or not Check.whole(r.leg, -1, M.MAX) \
			or not Check.whole(r.quoted, -1, Line.ROUTES.size() - 1) \
			or not r.plan is String or (r.plan != "" and not Line.PLANS.has(r.plan)) \
			or not Check.whole(r.at, 0, now) or not Check.whole(r.picked, -1, now) or r.phase not in STAGES \
			or not r.stops is Array or r.stops.size() not in [1, 2] or not Check.whole(r.step, 0, r.stops.size()) \
			or not Check.whole(r.threshold, 0, 31) or not Check.whole(r.mill, -1, M.MAX) \
			or not Check.whole(r.batch, -1, M.MAX) or not Check.whole(r.due, 0, M.MAX) \
			or not Check.whole(r.hauler, -1, M.MAX) or not r.relief is bool or not r.changed is bool \
			or not r.repair is bool or not r.done is bool or not r.direct is bool:
		return false
	if r.direct and (not r.changed or r.phase != "aboard"):
		return false
	if r.job != "line_opened" and r.threshold != 0:
		return false
	if r.job not in ["line_restored", "exchange_restored"] and r.done:
		return false
	if r.job == "exchange_restored" and (r.done and (r.due <= 0 or r.due > now) or (r.due > 0 and r.batch < 0)):
		return false
	if r.job == "line_restored" and r.done and r.hauler == -1:
		return false
	if r.job == "line_restored" and (r.hauler != -1 or r.done) and r.phase != "audit":
		return false
	var units := 0
	var seen := {}
	for stop in r.stops:
		if not Check.exact(stop, ["dest", "units", "fee", "before", "gap"]) or not Check.whole(stop.dest, 0, M.MAX) \
				or int(stop.dest) not in ports or stop.dest == r.source or seen.has(int(stop.dest)) \
				or not Check.whole(stop.units, 1, 4) or not Check.whole(stop.fee, 1, M.MAX) \
				or not Check.whole(stop.before, 0, 32) or not Check.whole(stop.gap, 0, 32):
			return false
		units += int(stop.units)
		seen[int(stop.dest)] = true
		if (r.good == M.FUEL and stop.before + stop.units > M.Board.DEPOT_CAPACITY / M.Board.CANISTER) \
				or (r.job == "line_restored" and stop.before != 0) \
				or (r.job == "line_opened" and r.threshold >= stop.before + stop.units):
			return false
	if units > 4 or (r.job == "batch_verified" and units < 2) or (r.job == "shortage_relieved" and seen.size() != 2) \
			or (seen.size() > 1 and r.job not in ["shortage_relieved", "special_cargo"]):
		return false
	if (r.job in ["line_restored", "special_cargo"] and r.good != M.FUEL) \
			or (r.good == M.FUEL and r.job not in ["line_restored", "special_cargo", "line_opened"]):
		return false
	if r.job == "exchange_restored":
		if r.mill != r.source and not seen.has(int(r.mill)):
			return false
	elif r.mill != -1 or r.batch != -1 or r.due != 0 or r.repair:
		return false
	if r.job != "line_restored" and r.hauler != -1:
		return false
	if r.phase == "audit":
		if r.job not in ["exchange_restored", "line_restored"] or r.step != seen.size():
			return false
	elif r.step >= seen.size() or (r.step > 0 and r.phase != "aboard"):
		return false
	if (r.picked >= 0) != (r.phase in ["aboard", "audit"]) or (r.picked >= 0 and r.picked < r.at):
		return false
	if r.job != "transfer_kept":
		return r.phase in ["reserved", "aboard", "audit"] and r.line == -1 and r.quoted == -1 and r.leg == -1 and r.plan == "" and not r.changed
	if r.quoted < 0 or int(r.source) not in Line.ROUTES[int(r.quoted)] or (not r.changed and r.quoted != r.line):
		return false
	if r.line < 0 or r.leg < 0 or r.phase == "reserved" or (r.plan == "" and r.line != Line.ALDER):
		return false
	var run := voyage(r)
	if run.origin != r.source or seen.has(int(run.dest)) or run.leave <= r.at or run.arrive > M.MAX - M.WINDOW:
		return false
	if r.phase in ["waiting", "crossing"] and not compatible(r, corridor):
		return false
	match r.phase:
		"waiting": return now < run.leave
		"crossing": return now >= run.leave and now < run.arrive
		"blocked": return now >= run.leave
		"quay": return now >= run.arrive
		"aboard": return r.picked >= (run.leave if r.direct else run.arrive)
	return false


static func voyage(order: Dictionary) -> Dictionary:
	var line := int(order.line)
	return Line.service(int(order.leg) * Line.period(line, order.plan), line, order.plan)


static func compatible(order: Dictionary, plan: String) -> bool:
	if order.get("phase") not in ["waiting", "crossing"]:
		return true
	return order.line == Line.ALDER or (plan != "" and (order.line != Line.LINK or order.plan == plan))


static func decode(value: Variant) -> Variant:
	if value is float:
		return int(value)
	if value is Dictionary:
		var model := {}
		for field in value:
			model[field] = decode(value[field])
		return model
	if value is Array:
		var entries := []
		for entry in value:
			entries.append(decode(entry))
		return entries
	return value
