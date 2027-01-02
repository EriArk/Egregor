# SPDX-License-Identifier: GPL-3.0-or-later
extends RefCounted
## One local bakery. Project changes to a detached slice of the owner's
## accounts and FIFO store. No clock, wallet, demand or stock of our own.
const Jobs = preload("../vocations/catalogue.gd")
const Shift = Jobs.Shift
const LIMIT := Shift.MAX_COUNT
const MONEY := Shift.MAX_QUOTE
const VERSION := 1
const TILL := "bakery_till"
const CAPTAIN := "captain_credits"
const STORE := "warehouse"
const GLASS_BAKERY := "glass-atoll/bakery"
const GLASS_CAFE := "glass/cafe"
const MARKUP := 10
# Shape a whole baker's load before firing. One loaf's dough makes two
# pairs. A load cannot yield both forms. The pastry bench has its own job.
const MENU := {
	"bread": {"job": "baker", "packs": 1, "unit": "loaf"},
	"buns": {"job": "baker", "packs": 2, "unit": "pair"},
	"cake": {"job": "pastry_chef", "packs": 1, "unit": "cake"},
}
# Delivered input values in the reference port, used ONLY for the retail
# ceiling. A disastrous firing is a loss, not a bill for its last customer.
const LANDED := {"flour": 78, "water": 4, "milk": 46, "fruit": 64}
const STORAGE := {"baker": 4, "pastry_chef": 8}


static func _count(n: Variant, high: int = LIMIT) -> bool:
	return n is int and n >= 0 and n <= high


static func _id(key: Variant) -> bool:
	return key is String and not key.strip_edges().is_empty()


# A new field written through dot syntax can be a StringName in an
# in-memory checkpoint. JSON restores it as String. Treat these as the
# same field, without widening the value types allowed for account IDs.
static func _field(key: Variant) -> bool:
	return (key is String or key is StringName) and _id(String(key))


static func _no(reason: String) -> Dictionary:
	return {"ok": false, "reason": reason}


static func _account(p: Dictionary, key: Variant) -> bool:
	return _id(key) and _count(p.cash.get(key), MONEY) and _count(p.held.get(key, 0), p.cash[key])


static func _base(p: Dictionary) -> bool:
	for field in ["cash", "held", "orders", "cover", "capacity", "work"]:
		if not p.get(field) is Dictionary:
			return false
	for key in p.cash:
		if not _account(p, key):
			return false
	for key in p.held:
		if not p.cash.has(key):
			return false
	return _id(p.get("site")) and _count(p.get("revision"), MONEY) and _count(p.get("at"), MONEY) \
			and p.get("lots") is Array and p.get("shelf") is Array and p.cash.has(TILL)


static func _yield_for(sku: String) -> int:
	var form: Dictionary = MENU[sku]
	return Jobs.Roles.JOBS[form.job].units * form.packs


# Demand is outstanding household orders, in sellable packs. Incoming
# supplies and accepted substitutes cover need but cannot be sold yet.
static func _market(p: Dictionary, sku: String, retail := false) -> Dictionary:
	var demand := 0
	var physical := 0
	var free := 0
	var capacity: Variant = p.capacity.get(sku)
	var cover: Variant = p.cover.get(sku, 0)
	if not _count(capacity) or not _count(cover):
		return _no("capacity")
	for buyer in p.orders:
		var order: Variant = p.orders[buyer]
		if not p.cash.has(buyer) or buyer in [TILL, CAPTAIN, STORE] or not order is Dictionary:
			return _no("order")
		if not _count(order.get(sku, 0), LIMIT - demand):
			return _no("order")
		demand += order.get(sku, 0)
	var seen := {}
	for lot in p.shelf:
		if not lot is Dictionary or not _valid_batch(lot) or seen.has(lot.id) or p.work.get("id") == lot.id \
				or lot.finish > p.at or not _count(lot.get("lost"), lot.made - 1) \
				or not _count(lot.get("left"), lot.made - lot.lost) or not _count(lot.get("reserved", 0), lot.left):
			return _no("shelf")
		seen[lot.id] = true
		if lot.sku != sku:
			continue
		physical += lot.left
		free += lot.left - lot.get("reserved", 0)
		if physical > capacity:
			return _no("capacity")
	var need := maxi(0, demand - cover)
	# Glass keeps a cafe forecast for supplies. Its empty till cannot
	# justify a shortage premium or a clearance discount.
	# Keep existing surplus and shortages from other orders.
	if retail and p.site == GLASS_BAKERY and sku == "bread" and need > free and p.cash.get(GLASS_CAFE) == 0:
		need = maxi(free, need - int(p.orders.get(GLASS_CAFE, {}).get(sku, 0)))
	var gap := need - free
	# One tray damps small orders. Always rebase on cost, never yesterday's
	# price. Overstock can clear below cost. No feedback from viewing a quote.
	var pressure := clampi(30 * gap / maxi(need, _yield_for(sku)), -15, 30)
	return {"ok": true, "free": free, "space": capacity - physical, "need": need,
			"gap": gap, "pressure": pressure}


static func _valid_batch(b: Dictionary) -> bool:
	if not _id(b.get("id")) or not MENU.has(b.get("sku")) or not b.get("inputs") is Dictionary:
		return false
	var job: Dictionary = Jobs.Roles.JOBS[MENU[b.sku].job]
	var inputs: Dictionary = job.inputs
	if b.get("method") != "standard":
		if not job.get("methods", {}).has(b.get("method")):
			return false
		inputs = job.methods[b.method].inputs
	for item: String in inputs:
		if not _id(b.inputs.get(item)):
			return false
	return b.inputs.size() == inputs.size() and _id(b.get("worker")) and _id(b.get("payee")) \
			and _count(b.get("start"), MONEY) and _count(b.get("finish"), MONEY) and b.finish == b.start + job.minutes \
			and _count(b.get("made")) and b.made == _yield_for(b.sku) and _count(b.get("wage")) and b.wage > 0 \
			and _count(b.get("goods_value"), inputs.size() * LIMIT) and _count(b.get("fee"), inputs.size() * LIMIT) \
			and _count(b.get("storage"))


static func _payees(p: Dictionary, b: Dictionary) -> bool:
	return _id(b.get("worker")) and b.worker not in [TILL, STORE, CAPTAIN] \
			and p.cash.has(b.get("payee")) and b.payee not in [TILL, STORE, CAPTAIN] and p.cash.has(STORE)


# The authoritative delivered invoices have already paid supplier and
# carrier. Keep the original counts to apportion even indivisible fees.
static func _stock(lots: Array, ctx: Dictionary) -> bool:
	var seen := {}
	ctx.stock = {}
	ctx.reserved = {}
	for lot in lots:
		if not lot is Dictionary or not _id(lot.get("id")) or seen.has(lot.id) or lot.get("phase") != "delivered":
			return false
		seen[lot.id] = true
		if not _id(lot.get("sku")) or not _count(lot.get("units")) or lot.units == 0 \
				or not _count(lot.get("left"), lot.units) or not _count(lot.get("reserved", 0), lot.left) \
				or not _count(lot.get("goods_value")) or not _count(lot.get("fee")):
			return false
		var k: String = lot.sku
		ctx.stock[k] = ctx.stock.get(k, 0) + lot.left
		ctx.reserved[k] = ctx.reserved.get(k, 0) + lot.get("reserved", 0)
		if ctx.stock[k] > LIMIT:
			return false
	return true


# Every bakery recipe currently takes one measure of each input. Give
# remainder credits to the first measures, conserving the invoice exactly.
static func _draw(lots: Array, plan: Dictionary, batch: Dictionary) -> bool:
	for sku: String in plan.stock_delta:
		if sku == plan.effect.output:
			continue
		if plan.stock_delta[sku] != -1:
			return false
		for lot: Dictionary in lots:
			if lot.sku != sku or lot.left == lot.get("reserved", 0):
				continue
			for field in ["goods_value", "fee"]:
				var total: int = lot[field]
				batch[field] += total / int(lot.units) + int(lot.units - lot.left < total % int(lot.units))
			batch.inputs[sku] = lot.id
			lot.left -= 1
			break
		if not batch.inputs.has(sku):
			return false
	return true


static func _start(p: Dictionary, op: Dictionary) -> Dictionary:
	if not p.work.is_empty():
		return _no("busy")
	if not MENU.has(op.get("sku")) or not op.get("shift") is Dictionary or not _count(op.get("storage")):
		return _no("recipe")
	if not _payees(p, op):
		return _no("worker")
	var market := _market(p, op.sku)
	if not market.ok:
		return market
	var form: Dictionary = MENU[op.sku]
	var available: int = p.cash[TILL] - p.held.get(TILL, 0)
	if available < op.storage:
		return _no("budget")
	var ctx: Dictionary = op.shift.duplicate()
	if not _stock(p.lots, ctx):
		return _no("stock")
	ctx.day = int(op.at) / Shift.DAY
	ctx.minute = int(op.at) % Shift.DAY
	ctx.space = int(market.space) / int(form.packs)
	ctx.wanted = (maxi(0, market.gap) + int(form.packs) - 1) / int(form.packs)
	ctx.committed = 0
	ctx.budget = {TILL: available - op.storage}
	var plan := Jobs.forecast(form.job, ctx)
	if not plan.ok:
		return plan
	if plan.cost > LIMIT or p.cash[op.payee] > MONEY - plan.cost or p.cash[STORE] > MONEY - op.storage:
		return _no("overflow")
	var batch := {"id": "%s/oven/%d" % [p.site, op.revision], "sku": op.sku, "method": plan.method,
			"worker": op.worker, "payee": op.payee, "target": plan.effect.target, "start": plan.start,
			"finish": plan.finish, "made": plan.effect.amount * form.packs,
			"inputs": {}, "goods_value": 0, "fee": 0, "storage": op.storage, "wage": plan.cost}
	for lot: Dictionary in p.shelf:
		if lot.id == batch.id:
			return _no("batch")
	if not _draw(p.lots, plan, batch) or not _valid_batch(batch):
		return _no("recipe")
	p.lots = p.lots.filter(func(lot): return lot.left > 0)
	p.held[TILL] = p.held.get(TILL, 0) + batch.wage + batch.storage
	p.work = batch
	return {"ok": true, "batch": batch.id, "inputs": batch.inputs, "finish": batch.finish}


static func _finish(p: Dictionary, op: Dictionary) -> Dictionary:
	var b: Dictionary = p.work
	if not _valid_batch(b) or op.get("batch") != b.id or b.start > p.at:
		return _no("batch")
	if op.at < b.finish:
		return _no("early")
	if not _count(op.get("lost"), b.made):
		return _no("loss")
	if not _payees(p, b):
		return _no("worker")
	var market := _market(p, b.sku)
	if not market.ok:
		return market
	if market.space < b.made - op.lost or p.held.get(TILL, 0) < b.wage + b.storage:
		return _no("reserve")
	if p.cash[b.payee] > MONEY - b.wage or p.cash[STORE] > MONEY - b.storage:
		return _no("overflow")
	p.held[TILL] -= b.wage + b.storage
	p.cash[TILL] -= b.wage + b.storage
	p.cash[b.payee] += b.wage
	p.cash[STORE] += b.storage
	p.work = {}
	b.lost = op.lost
	b.left = b.made - b.lost
	if b.left > 0:
		p.shelf.append(b)
	return {"ok": true, "batch": b.id, "worker": b.worker, "payee": b.payee, "wage": b.wage,
			"inputs": b.inputs, "goods_value": b.goods_value, "fee": b.fee,
			"storage": b.storage, "lost": b.lost, "stocked": b.left}


# One half-up rounding per pack after yield, losses, margin and pressure.
static func _price(b: Dictionary, pressure: int) -> int:
	var job: Dictionary = Jobs.Roles.JOBS[MENU[b.sku].job]
	var benchmark: int = job.pay + STORAGE[MENU[b.sku].job]
	for item: String in job.inputs:
		benchmark += LANDED[item] * job.inputs[item]
	var ceiling: int = (benchmark * (100 + MARKUP) * 3 + b.made * 100) / (b.made * 200)
	var cost: int = b.goods_value + b.fee + b.storage + b.wage
	var count: int = b.made - b.lost
	return clampi((cost * (100 + MARKUP + pressure) + count * 50) / (count * 100), 1, ceiling)


static func quote(p: Dictionary, sku: String, units: Variant = 1) -> Dictionary:
	return _quote(p, sku, units, true)


# Only a completed sale in a V2 Glass book uses the old forecast price.
static func _quote(p: Dictionary, sku: String, units: Variant, retail: bool) -> Dictionary:
	if not _base(p) or not MENU.has(sku) or not _count(units) or units == 0:
		return _no("invalid")
	var market := _market(p, sku, retail)
	if not market.ok:
		return market
	if market.free < units:
		return {"ok": false, "reason": "stock", "free": market.free, "gap": market.gap}
	var offer := {"ok": true, "version": VERSION, "site": p.site, "revision": p.revision,
			"sku": sku, "unit": MENU[sku].unit, "units": units, "free": market.free,
			"gap": market.gap, "pressure": market.pressure, "lines": [], "total": 0}
	var left: int = units
	for lot: Dictionary in p.shelf:
		if lot.sku != sku:
			continue
		var take := mini(left, lot.left - lot.get("reserved", 0))
		if take == 0:
			continue
		var price := _price(lot, market.pressure)
		offer.lines.append({"batch": lot.id, "units": take, "price": price})
		offer.total += take * price
		left -= take
		if left == 0:
			break
	return offer


static func _buy(p: Dictionary, op: Dictionary) -> Dictionary:
	if not p.cash.has(op.get("buyer")) or op.buyer in [TILL, STORE] or not op.get("offer") is Dictionary:
		return _no("buyer")
	var ticket: Dictionary = op.offer
	if not ticket.get("sku") is String or not _count(ticket.get("total"), MONEY):
		return _no("quote")
	var current := quote(p, ticket.sku, ticket.get("units"))
	if not current.ok or current != ticket:
		return _no("quote")
	var buyer: String = op.buyer
	if buyer == CAPTAIN:
		if not _count(op.get("room")) or op.room < current.units:
			return _no("capacity")
	elif p.orders.get(buyer, {}).get(current.sku, 0) < current.units:
		return _no("order")
	if p.cash[buyer] - p.held.get(buyer, 0) < current.total:
		return _no("budget")
	if p.cash[TILL] > MONEY - current.total:
		return _no("overflow")
	var i := 0
	for lot: Dictionary in p.shelf:
		if lot.id == current.lines[i].batch:
			lot.left -= current.lines[i].units
			i += 1
			if i == current.lines.size():
				break
	p.shelf = p.shelf.filter(func(lot): return lot.left > 0)
	p.cash[buyer] -= current.total
	p.cash[TILL] += current.total
	if buyer != CAPTAIN:
		p.orders[buyer][current.sku] -= current.units
	current.buyer = buyer
	return current


## (site, expected revision) is the operation key. Commit the complete
## projection once, together with the customer's item or consumption.
## Retry the identical command on loss of acknowledgement, never rebase it.
static func project(point: Dictionary, op: Dictionary) -> Dictionary:
	if not _base(point) or op.get("site") != point.site or not _count(op.get("revision"), MONEY) \
			or not _count(op.get("at"), MONEY) or not op.get("kind") is String:
		return _no("invalid")
	if op.revision != point.revision:
		if op.revision == point.revision - 1 and point.get("last") == op and point.get("receipt") is Dictionary:
			return {"ok": true, "replayed": true, "receipt": point.receipt.duplicate(true)}
		return _no("stale")
	if op.at < point.at:
		return _no("clock")
	# A start or intervening sale must leave a revision for the wage.
	if point.revision == MONEY or (point.revision == MONEY - 1 and (op.kind == "start" or
			(op.kind == "buy" and not point.work.is_empty()))):
		return _no("overflow")
	var p := point.duplicate(true)
	var receipt: Dictionary
	match op.kind:
		"start": receipt = _start(p, op)
		"finish": receipt = _finish(p, op)
		"buy": receipt = _buy(p, op)
		_: return _no("kind")
	if not receipt.ok:
		return receipt
	receipt.version = VERSION
	receipt.site = p.site
	receipt.revision = op.revision
	p.at = op.at
	p.revision += 1
	p.last = op.duplicate(true)
	p.receipt = receipt.duplicate(true)
	return {"ok": true, "replayed": false, "point": p, "receipt": receipt.duplicate(true)}
