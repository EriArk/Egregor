# SPDX-License-Identifier: GPL-3.0-or-later
extends RefCounted
## Decode only the extra books. Director has already checked and restored
## the base fields. Never round JSON, coerce a string or alias the input.
const Shop = preload("provisions.gd")


static func copy(w, value: Variant, depth := 8) -> Variant:
	if depth < 0:
		return null
	if value is Dictionary:
		var fields := {}
		for key in value:
			if not Shop._field(key):
				return null
			var field: Variant = copy(w, value[key], depth - 1)
			if field == null:
				return null
			fields[String(key)] = field
		return fields
	if value is Array:
		var rows := []
		for item in value:
			var row: Variant = copy(w, item, depth - 1)
			if row == null:
				return null
			rows.append(row)
		return rows
	if value is String or value is bool:
		return value
	# A sale quote can have a negative gap and price pressure.
	if w.whole(value, -Shop.MONEY, Shop.MONEY):
		return int(value)
	return null


static func _counts(row: Variant, allowed: Dictionary) -> bool:
	if not row is Dictionary:
		return false
	for key in row:
		if not allowed.has(key) or not Shop._count(row[key]):
			return false
	return true


# An unstarted shift may lack a qualification or a working tool. Once
# work has drawn inputs the recorded assignment must justify that draw.
static func shift(duty: Dictionary, role: String, active: bool) -> bool:
	var job: Dictionary = Shop.Jobs.Roles.JOBS[role]
	if duty.get("venue") != job.workplace or not Shop._count(duty.get("available")):
		return false
	for field in ["skills", "tools", "state"]:
		if not duty.get(field) is Dictionary:
			return false
		for n in duty[field].values():
			if (field == "skills" and not Shop._count(n)) or (field != "skills" and not n is bool):
				return false
	return not active or (duty.available >= job.minutes and duty.skills.get(job.skill, 0) >= job.level
			and duty.tools.get(job.tool, false) and duty.state.get(job.condition, false))


static func _revision(site: String, id: Variant, before: int) -> int:
	if not Shop._id(id):
		return -1
	var suffix: String = id.get_file()
	if not suffix.is_valid_int() or suffix.length() > 16:
		return -1
	var n := int(suffix)
	return n if Shop._count(n, before - 1) and id == "%s/oven/%d" % [site, n] else -1


# The projection discards exhausted input rows. A manifest position is
# always one measure, unlike a local multi-measure invoice. Remember its
# withdrawal while the batch is in the oven or still on the shelf.
static func _inputs(inputs: Dictionary, drawn: Dictionary) -> bool:
	var seen := {}
	for id in inputs.values():
		if not Shop._id(id) or seen.has(id):
			return false
		seen[id] = true
		if id.begins_with("lot-") and "/" in id:
			if drawn.has(id):
				return false
			drawn[id] = true
	return true


static func _batch(p: Dictionary, b: Dictionary, drawn: Dictionary) -> bool:
	return Shop._valid_batch(b) and Shop._payees(p, b) and Shop._id(b.get("target")) \
			and b.start <= p.at and _inputs(b.inputs, drawn)


static func _started(p: Dictionary, op: Dictionary) -> bool:
	var b: Dictionary = p.work
	if b.is_empty() or not op.get("shift") is Dictionary or op.at != b.start \
			or b.id != "%s/oven/%d" % [p.site, op.revision]:
		return false
	for key in ["worker", "payee", "sku", "storage"]:
		if op.get(key) != b[key]:
			return false
	var role: String = Shop.MENU[b.sku].job
	var duty: Dictionary = op.shift
	return shift(duty, role, true) and duty.get("target") == b.target and duty.get("method", "standard") == b.method \
			and duty.get("pay", Shop.Jobs.Roles.JOBS[role].pay) == b.wage \
			and Shop._count(duty.get("deadline", Shop.MONEY), Shop.MONEY) and duty.get("deadline", Shop.MONEY) >= b.finish \
			and p.receipt == {"ok": true, "version": Shop.VERSION, "site": p.site, "revision": op.revision,
					"batch": b.id, "inputs": b.inputs, "finish": b.finish}


static func _finished(p: Dictionary, op: Dictionary, drawn: Dictionary) -> bool:
	var r: Dictionary = p.receipt
	if not p.work.is_empty() or _revision(p.site, op.get("batch"), op.revision) < 0 \
			or not Shop._count(op.get("lost")) or r.get("lost") != op.lost or r.get("batch") != op.batch \
			or not Shop._count(r.get("stocked")) or not Shop._payees(p, r) or not r.get("inputs") is Dictionary \
			or not Shop._count(r.get("storage")) or not Shop._count(r.get("wage")) or r.wage == 0 \
			or not Shop._count(r.get("goods_value"), r.inputs.size() * Shop.LIMIT) \
			or not Shop._count(r.get("fee"), r.inputs.size() * Shop.LIMIT):
		return false
	if r.stocked == 0:
		# A complete loss pays once and leaves no row on the shelf.
		for sku: String in Shop.MENU:
			if r.lost != Shop._yield_for(sku):
				continue
			var job: Dictionary = Shop.Jobs.Roles.JOBS[Shop.MENU[sku].job]
			if op.at < job.minutes or not _inputs(r.inputs, drawn):
				return false
			if not p.shelf.is_empty() and p.shelf.back().id == r.batch:
				return false
			for recipe: Dictionary in [job] + job.get("methods", {}).values():
				if r.inputs.size() == recipe.inputs.size() and r.inputs.has_all(recipe.inputs.keys()):
					return true
		return false
	if p.shelf.is_empty():
		return false
	var b: Dictionary = p.shelf.back()
	if r.batch != b.id or r.stocked != b.left or r.stocked + r.lost != b.made or op.at < b.finish:
		return false
	for key in ["worker", "payee", "wage", "storage", "goods_value", "fee", "lost", "inputs"]:
		if r[key] != b[key]:
			return false
	return true


static func _sale(p: Dictionary, op: Dictionary) -> bool:
	var q: Variant = op.get("offer")
	if not q is Dictionary or not Shop.MENU.has(q.get("sku")) or not q.get("lines") is Array \
			or not Shop._count(q.get("total"), Shop.MONEY) or not Shop._count(q.get("units")) or q.units == 0 \
			or not Shop._count(q.get("free")) or q.free < q.units or not q.get("gap") is int \
			or not Shop._count(q.free + q.gap) or q.get("unit") != Shop.MENU[q.sku].unit \
			or not Shop._id(op.get("buyer")) or q.has("buyer") or p.receipt != q.merged({"buyer": op.buyer}):
		return false
	if op.buyer == Shop.CAPTAIN:
		if not Shop._count(op.get("room")) or op.room < q.units:
			return false
	elif not p.orders.has(op.buyer):
		return false
	var pressure := clampi(30 * int(q.gap) / maxi(q.free + q.gap, Shop._yield_for(q.sku)), -15, 30)
	if q.get("pressure") != pressure:
		return false
	if not p.work.is_empty() and (p.work.start > op.at or _revision(p.site, p.work.id, op.revision) < 0):
		return false
	if p.revision == op.revision + 1:
		var market := Shop._market(p, q.sku)
		if not market.ok or market.free + q.units != q.free:
			return false
	var previous := -1
	var total := 0
	var units := 0
	for line in q.lines:
		if not line is Dictionary or not Shop._count(line.get("units"), q.units - units) or line.units == 0 \
				or not Shop._count(line.get("price"), Shop.LIMIT) or line.price == 0:
			return false
		var rev := _revision(p.site, line.get("batch"), op.revision - 1)
		if rev <= previous:
			return false
		previous = rev
		units += line.units
		total += line.units * line.price
		if total > q.total:
			return false
	return units == q.units and total == q.total


# A dispatch or delivery can advance the revision without replacing the
# last shop receipt. Never promote that receipt to a more recent command.
static func _receipt(p: Dictionary, drawn: Dictionary) -> bool:
	if not p.has("last") and not p.has("receipt"):
		return p.work.is_empty() and p.shelf.is_empty()
	if not p.get("last") is Dictionary or not p.get("receipt") is Dictionary:
		return false
	var op: Dictionary = p.last
	var r: Dictionary = p.receipt
	if op.is_empty() and r.is_empty():
		return p.work.is_empty() and p.shelf.is_empty()
	if not Shop._count(op.get("revision"), p.revision - 1) or not Shop._count(op.get("at"), p.at) \
			or op.get("site") != p.site or r.get("site") != p.site or r.get("revision") != op.revision \
			or r.get("version") != Shop.VERSION or r.get("ok") != true:
		return false
	match op.get("kind"):
		"start": return _started(p, op)
		"finish": return _finished(p, op, drawn)
		"buy": return _sale(p, op)
	return false


# p is Food.point(), with the board invoice included. Only the stored
# hold can stand behind oven wages, never the inbound freight reservation.
static func valid(p: Dictionary, stored_hold: int, drawn: Dictionary) -> bool:
	if not Shop._base(p) or p.cash.has(Shop.CAPTAIN) or not _counts(p.capacity, Shop.MENU) \
			or not _counts(p.cover, Shop.MENU) or not p.get("bins") is Dictionary \
			or not _counts(p.bins, p.bins) or not _counts(p.get("incoming", {}), p.bins):
		return false
	for order in p.orders.values():
		if not _counts(order, Shop.MENU):
			return false
	var ctx := {}
	if not Shop._stock(p.lots, ctx) or not _counts(ctx.stock, p.bins):
		return false
	for item in p.bins:
		if p.bins[item] < ctx.stock.get(item, 0) + p.get("incoming", {}).get(item, 0):
			return false
	var work: Dictionary = p.work
	if not work.is_empty():
		if not _batch(p, work, drawn) or work.has("lost") or work.has("left") or work.has("reserved") \
				or stored_hold < work.wage + work.storage or p.cash[work.payee] > Shop.MONEY - work.wage \
				or p.cash[Shop.STORE] > Shop.MONEY - work.storage:
			return false
	for sku: String in Shop.MENU:
		var market := Shop._market(p, sku)
		if not market.ok or (work.get("sku") == sku and market.space < work.made):
			return false
	var next := 0
	var until := 0
	for b: Dictionary in p.shelf:
		var rev := _revision(p.site, b.id, p.revision - 1)
		if rev < next or b.start < until or b.left == 0 or not _batch(p, b, drawn):
			return false
		next = rev + 2
		until = b.finish
	if not work.is_empty() and (_revision(p.site, work.id, p.revision) < next or work.start < until):
		return false
	return _receipt(p, drawn)
