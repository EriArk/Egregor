# SPDX-License-Identifier: GPL-3.0-or-later
extends RefCounted
## One harvest allocation on the director's writer. No private warehouse,
## harvest timer, freight settlement or second payment for farm inputs.
const Food = preload("manifest.gd")
const Shop = Food.Shop
const Jobs = Shop.Jobs
const Trial = preload("../firstshift/trial.gd")
const Biome = preload("../island_biome.gd")
const VERSION := 1
# cinder_garden.gd: sow_rows, wheels and build_market. Contact, not berth.
const GARDEN := 12
const WORKER := "cinder/stand/upper"
const FIELD := "cinder-garden"
const PREFIX := "cinder-garden/mill/"
# Transfer value of one sack from the cooperative's own crop. This is
# the calibration used by frontier_provisions, never a second cash debit.
const GRAIN_VALUE := 32


static func _no(reason: String) -> Dictionary:
	return {"ok": false, "reason": reason}


static func grower(w, site: int) -> bool:
	var d: Dictionary = w.districts.get(site, {})
	return d.get("id") == Jobs.Roles.JOBS.farmer.anchor and d.output == Food.FOOD \
			and w.PORTS[site][0] == Food.FOOD and d.need != Food.FOOD and w.port_service(site).is_empty()


static func _entry(w, site: int) -> Dictionary:
	return {"habitat": Biome.describe(FIELD, w.R.ISLANDS[site][2])}


static func _name(born: int) -> String:
	return PREFIX + "%010d" % born


# The crop must be the current district output. SupplyTrace only records
# a productive draw, not maintenance, an idle warehouse or old opening stock.
# Allocate three places of this harvest to the ripe spike rows, immediately
# at the end of Life.shift. Nothing is added to stock here.
static func _harvest(w, site: int, born: int) -> Dictionary:
	var crop: Dictionary = w.supply.batch(site, born)
	var d: Dictionary = w.districts[site]
	if crop.is_empty() or crop.start != born or crop.done != born or crop.made < d.units \
			or crop.made < Jobs.Roles.JOBS.miller.inputs.grain:
		return {}
	var used := 0
	for row: Dictionary in crop.inputs:
		if row.good != d.need:
			return {}
		used += row.used
	return crop if used == w.League.shift_cost(d) else {}


static func _batch(w, site: int, born: int, dest: int, lot: String) -> Dictionary:
	var job: Dictionary = Jobs.Roles.JOBS.miller
	var entry := _entry(w, site)
	var start := Trial.minutes(entry, born)
	var value: int = job.inputs.grain * GRAIN_VALUE + job.pay
	return {"version": VERSION, "id": _name(born), "source": site, "dest": dest, "worker": WORKER,
			"born": born, "due": born + Trial.seconds(entry, job.minutes), "start": start,
			"finish": start + job.minutes, "wage": job.pay, "sku": job.output, "units": job.units,
			"goods_value": value, "inputs": {"grain": {"id": "shift-%d-%d" % [site, born],
			"lot": lot, "units": job.inputs.grain, "goods_value": value - job.pay}}}


static func _valid_batch(w, site: int, b: Variant, paid: bool) -> bool:
	if not b is Dictionary or not Shop._count(b.get("born"), w.now) or b.born == 0 \
			or b.born % w.districts[site].period or not b.get("dest") is int \
			or w.districts.get(b.dest, {}).get("id") != "homes" or not b.get("inputs") is Dictionary \
			or not b.inputs.get("grain") is Dictionary or not Shop._id(b.inputs.grain.get("lot")) \
			or not Shop._id(b.inputs.grain.get("id")):
		return false
	var expected := _batch(w, site, b.born, b.dest, b.inputs.grain.lot)
	if expected.due > Trial.FOREVER or expected.due > (b.born / w.Service.SHIFT + 1) * w.Service.SHIFT:
		return false
	if paid:
		if not Shop._count(b.get("paid_at"), w.now) or b.paid_at < expected.due:
			return false
		expected.paid_at = b.paid_at
	else:
		var crop := _harvest(w, site, b.born)
		if crop.is_empty() or crop.id != b.inputs.grain.id or crop.inputs[0].lot != b.inputs.grain.lot:
			return false
	return b == expected


# One sticker per real place. Keep the upstream lot on the sticker even
# when the director prunes its short report history.
static func _label(b: Dictionary, i: int) -> Dictionary:
	return {"source": b.source, "phase": "ready", "sku": b.sku, "units": 1,
			"goods_value": b.goods_value / b.units + int(i < b.goods_value % b.units),
			"born": b.born, "lot": b.inputs.grain.lot, "worker": b.worker}


static func _valid_labels(w, site: int, crates: Dictionary, last: Dictionary) -> bool:
	for key: String in crates:
		var c: Dictionary = crates[key]
		if not key.begins_with(PREFIX) and c.sku != "flour":
			continue
		if last.is_empty() or not Shop._count(c.get("born"), last.born) or c.born == 0 \
				or c.born % w.districts[site].period or not Shop._id(c.get("lot")):
			return false
		var i := int(key.get_file())
		if not Shop._count(i, last.units - 1) or key != _name(c.born) + "/" + str(i):
			return false
		if c.born / w.Service.SHIFT == last.born / w.Service.SHIFT \
				and (c.born != last.born or c.lot != last.inputs.grain.lot):
			return false
		var expected := _label(last, i)
		expected.born = c.born
		expected.lot = c.lot
		if c.has("reserved"):
			expected.reserved = c.reserved
		if c != expected:
			return false
	return true


# Read-only. Labels and open/claimed exports overlap on named freight.
# Food._inventory accounts for this union exactly once. Preserve the
# district's entire anonymous buffer in addition to the labelled stock.
static func read(w, site: int) -> Dictionary:
	if not grower(w, site) or site != GARDEN or not w.ports.has(str(site)):
		return _no("facility")
	var p: Dictionary = w.ports[str(site)]
	var m: Variant = p.get("mill")
	if not m is Dictionary or m.get("worker") != WORKER or not m.get("cash") is Dictionary \
			or m.cash.size() != 1 or not Shop._count(m.cash.get(WORKER), Shop.MONEY) \
			or not m.get("shift") is Dictionary:
		return _no("worker")
	var duty: Dictionary = m.shift
	if not Shop._count(duty.get("slot"), w.now / w.Service.SHIFT) or not Shop._count(duty.get("available")) \
			or not duty.get("skills") is Dictionary or not duty.get("tools") is Dictionary \
			or not duty.get("state") is Dictionary:
		return _no("worker")
	if not p.get("stock") is Array or p.stock.is_empty() or not Shop._count(p.stock[Food.FOOD], w.MAX_STOCK) \
			or not Shop._count(p.get("credits"), Shop.MONEY) or not Shop._count(m.get("held", 0), p.credits):
		return _no("stock")
	if m.has("work") and not _valid_batch(w, site, m.work, false):
		return _no("work")
	if m.has("receipt") and not _valid_batch(w, site, m.receipt, true):
		return _no("receipt")
	var work: Dictionary = m.get("work", {})
	var last: Dictionary = m.get("receipt", {})
	if not work.is_empty() and duty.slot != work.born / w.Service.SHIFT:
		return _no("worker")
	if not work.is_empty() and not last.is_empty() and (work.born < last.paid_at \
			or work.born / w.Service.SHIFT <= last.born / w.Service.SHIFT):
		return _no("work")
	var inv := Food._inventory(w, site, {})
	if not inv.ok:
		return inv
	if not _valid_labels(w, site, p.get("food_crates", {}), last):
		return _no("label")
	var free := {}
	for key: String in inv.free:
		if inv.free[key].sku == "flour":
			free[key] = inv.free[key].duplicate(true)
	var inbound: int = w.company.incoming(site, Food.FOOD, w.PORTS) + w.transit.incoming(site, Food.FOOD)
	var order: Dictionary = w.jobs.get(str(site), {})
	if order.get("good") == Food.FOOD:
		inbound += order.units
	var spendable: int = w.Exchange.budget(w, site) - m.get("held", 0)
	if spendable < 0 or m.cash[WORKER] > Shop.MONEY - work.get("wage", 0):
		return _no("budget")
	var budget: int = spendable - w.GALLEY_FEE - w.Exchange.WAGE
	var room: int = w.MAX_STOCK - p.stock[Food.FOOD] - inbound
	var loose := maxi(0, mini(inv.slots, inv.loose - w.districts[site].reserve))
	return {"ok": true, "source": site, "loose": loose, "room": room, "budget": budget,
			"slots": maxi(0, inv.slots), "free": free, "work": work.duplicate(true),
			"receipt": last.duplicate(true), "money": m.cash[WORKER] + work.get("wage", 0)}


static func valid(w, site: int) -> bool:
	var view := read(w, site)
	return view.ok and view.room >= view.work.get("units", 0)


# JSON numbers must be exact. Only decode this adapter's dictionaries in
# the detached load candidate, before valid() and the global balance check.
static func _integers(w, row: Dictionary, depth: int) -> bool:
	if depth < 0 or row.size() > w.MAX_STOCK:
		return false
	for key in row:
		var value: Variant = row[key]
		if value is Dictionary:
			if not _integers(w, value, depth - 1):
				return false
		elif value is float or value is int:
			if not w.whole(value, 0, Shop.MONEY):
				return false
			row[key] = int(value)
		elif not (value is String or value is bool):
			return false
	return true


static func decode(w, raw: Dictionary) -> Dictionary:
	if not raw.get("mill") is Dictionary or not raw.get("food_crates", {}) is Dictionary:
		return {}
	var fields := {"mill": raw.mill.duplicate(true)}
	if raw.has("food_crates"):
		fields.food_crates = raw.food_crates.duplicate(true)
	return fields if _integers(w, fields, 4) else {}


# A request informs production, never promises a route or a freight award.
static func quote(w, site: int, dest: int) -> Dictionary:
	var view := read(w, site)
	if not view.ok:
		return view
	if not view.work.is_empty() or view.receipt.get("born", -w.Service.SHIFT) / w.Service.SHIFT == w.now / w.Service.SHIFT:
		return _no("busy")
	if w.districts.get(dest, {}).get("id") != "homes":
		return _no("demand")
	var request := Food.needs(Food.point(w, dest))
	if not request.ok:
		return request
	var wanted: int = mini(request.wanted.flour, request.room.flour) - view.free.size()
	if wanted <= 0:
		return _no("covered")
	var m: Dictionary = w.ports[str(site)].mill
	var duty: Dictionary = m.shift
	if duty.slot != w.now / w.Service.SHIFT:
		return _no("worker")
	var crop := _harvest(w, site, w.now)
	if crop.is_empty() or duty.state.get("grain_ripe") != true:
		return _no("grain")
	var b := _batch(w, site, w.now, dest, crop.inputs[0].lot)
	var spec: Dictionary = Jobs.Roles.JOBS.miller
	var sacks: int = spec.inputs.grain
	var plan := Jobs.forecast("miller", {"venue": duty.get("venue"), "target": b.id,
			"day": b.start / Shop.Shift.DAY, "minute": b.start % Shop.Shift.DAY, "wanted": wanted,
			"available": duty.get("available"), "skills": duty.get("skills"), "tools": duty.get("tools"),
			"state": duty.state, "stock": {"grain": mini(crop.made, view.loose)},
			"space": maxi(0, view.room + sacks), "budget": {spec.budget: maxi(0, view.budget)}})
	if not plan.ok:
		return plan
	if plan.stock_delta != {"grain": -sacks, "flour": b.units} or plan.finish != b.finish or plan.cost != b.wage:
		return _no("recipe")
	if not Shop._count(b.due, Trial.FOREVER) or m.cash[WORKER] > Shop.MONEY - b.wage:
		return _no("overflow")
	if b.due > (duty.slot + 1) * w.Service.SHIFT:
		return _no("time")
	return {"ok": true, "batch": b, "wanted": wanted}


# Freeze wage as money in transit, like a passenger fare. Other buyers
# cannot spend it. The three farm pallets leave the port exactly once.
static func start(w, shown: Dictionary) -> Dictionary:
	var b: Variant = shown.get("batch")
	if not b is Dictionary or not b.get("source") is int or not b.get("dest") is int:
		return _no("invalid")
	var current := quote(w, b.source, b.dest)
	if not current.ok or current != shown:
		return _no("stale")
	var p: Dictionary = w.ports[str(b.source)]
	Food.Board.transfer(p, Food.FOOD, -current.batch.inputs.grain.units)
	p.credits -= current.batch.wage
	p.mill.work = current.batch.duplicate(true)
	return current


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
	var p: Dictionary = w.ports[str(site)]
	var m: Dictionary = p.mill
	var labels := {}
	for i in b.units:
		var key := "%s/%d" % [id, i]
		if p.get("food_crates", {}).has(key):
			return _no("duplicate")
		labels[key] = _label(b, i)
	Food.Board.transfer(p, Food.FOOD, b.units)
	if not p.has("food_crates"):
		p.food_crates = {}
	p.food_crates.merge(labels)
	m.cash[WORKER] += b.wage
	m.erase("work")
	b.paid_at = w.now
	m.receipt = b.duplicate(true)
	return {"ok": true, "replayed": false, "receipt": b, "crates": labels.duplicate(true)}
