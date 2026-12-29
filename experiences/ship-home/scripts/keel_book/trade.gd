# SPDX-License-Identifier: GPL-3.0-or-later
extends RefCounted
## Observe successful settlements only. Goods, freight and berth charges have
## already changed hands. Move a share of the port's actual receipts once.
const R = preload("rules.gd")
const Line = preload("../public_line.gd")
const Board = preload("../contract_board.gd")
const LAB: int = Line.ROUTES[Line.ALDER][0]
const CLIENTS := [R.Channel.GATE, R.HOME + 2] # Keel Exchange and Long Window buy parts.
const SOURCES := ["board", "alder", "artel", "handling"]
const MAX_LOT := 4
const MAX_UNIT := 5 * R.FOUNDING_PRICE # scarcity plus the continuity premium
const MAX_HANDLING := 28 # RegionDirector.handling_tariff(LOT)

static func fresh() -> Dictionary:
	return {"orders": 0, "units": 0, "turnover": 0, "income": 0, "last": {}, "history": []}

static func _lane(kind: String, peer: int) -> String:
	return kind + "/" + str(peer) if kind == "board" else kind

static func _id(kind: String, peer: int, ref: int) -> String:
	if kind == "board":
		return Board.freight_id({"source": R.HOME, "dest": peer, "born": ref})
	return "%s-%d-%d-%d" % [kind, R.HOME, peer, ref]

static func _valid_sale(kind: String, peer: int, ref: int, at: int, units: int, amount: int) -> bool:
	if kind == "handling":
		return peer in [R.Channel.GATE, R.HOME + 1, R.HOME + 2] and ref <= at and units == 0 and amount >= 1 and amount <= MAX_HANDLING
	if units < 1 or units > MAX_LOT or amount % units or amount < R.FOUNDING_PRICE * units or amount > MAX_UNIT * units:
		return false
	match kind:
		"board":
			return peer in CLIENTS and ref <= at
		"artel":
			return peer in CLIENTS and units <= 2
		"alder":
			return peer == LAB and ref % 2 == 1 and at == ref * Line.LEG + Line.DWELL and units <= 2
	return false

static func _credit(w, book: Dictionary, kind: String, peer: int, ref: int, units: int, amount: int) -> bool:
	var sales: Dictionary = book.sales
	var lane := _lane(kind, peer)
	if ref <= sales.last.get(lane, -1) or not _valid_sale(kind, peer, ref, w.now, units, amount):
		return false
	var free := maxi(0, w.available_credits(R.HOME) - R.SERVICE_FLOOR)
	var share := mini(amount / R.SHARE_DIVISOR, mini(free, R.CEILING - int(book.cash)))
	if sales.turnover > R.MAX_TOTAL - amount or sales.orders >= R.LIMIT:
		return false
	w.ports[str(R.HOME)].credits -= share
	book["cash"] += share
	sales["income"] += share
	sales["turnover"] += amount
	sales["orders"] += 1
	sales["units"] += units
	sales.last[lane] = ref
	sales.history.append({"kind": kind, "peer": peer, "ref": ref, "tick": w.now,
		"units": units, "amount": amount, "credits": share})
	if sales.history.size() > R.KEEP:
		sales.history.pop_front()
	return true

static func _settled(w, job: Dictionary) -> bool:
	if job.get("phase") != "delivered" or not is_same(w.jobs.get(str(job.dest)), job):
		return false
	# Connections.received has already credited this exact lot. The rolling
	# freight_receipts array is appended *after* the supplier hook.
	var receipt: Dictionary = w.supply.lots.get(Board.freight_id(job), {})
	# Canisters have no supply lot. Only the later handling hook needs them.
	if receipt.is_empty():
		if job.good != Board.FUEL or w.freight_receipts.is_empty():
			return false
		receipt = w.freight_receipts.back()
	return receipt.at == w.now and receipt.carrier == job.owner and receipt.good == job.good \
		and receipt.source == job.source and receipt.dest == job.dest and receipt.units == job.units

static func freight(w, book: Dictionary, job: Dictionary) -> bool:
	if job.get("source") != R.HOME or job.get("good") != R.COMPONENT or not _settled(w, job):
		return false
	return _credit(w, book, "board", job.dest, job.born, job.units, job.goods_value)

static func handling(w, book: Dictionary, job: Dictionary, paid: int) -> bool:
	if paid <= 0 or job.get("dest") != R.HOME or not _settled(w, job):
		return false
	if not w.ships.has(str(job.owner)):
		return false
	var ship: Dictionary = w.ships[str(job.owner)]
	if ship.site != R.HOME or paid != w.handling_due(ship.credits + paid, R.HOME, job.units):
		return false
	return _credit(w, book, "handling", job.source, job.born, 0, paid)

# At this point the artel has already paid for packing stock. Its running
# sold count changes only when the current order has left the book.
static func packed(w, book: Dictionary) -> bool:
	var shop: Dictionary = w.company.book
	var order: Dictionary = shop.get("order", {})
	if shop.get("home") != R.HOME or order.get("stage") not in ["packing", "ready"]:
		return false
	return _credit(w, book, "artel", order.dest, shop.sold, order.units, order.raw)

static func alder(w, book: Dictionary, row: Dictionary, price: int) -> bool:
	if row.get("home") != R.HOME or row.get("dest") != LAB or row.get("good") != R.COMPONENT:
		return false
	if row.get("ready") != w.now or row.site != R.HOME or w.transit.loads.is_empty() or not is_same(w.transit.loads.back(), row):
		return false
	var remaining: int = w.ports[str(R.HOME)].stock[R.COMPONENT] - w.reserved_exports(R.HOME, R.COMPONENT)
	var free: int = remaining + row.units - w.districts[R.HOME].reserve
	if price != w.goods_unit_price(R.COMPONENT, free):
		return false
	return _credit(w, book, "alder", LAB, row.leg, row.units, row.units * price)

static func receipts(sales: Dictionary) -> Array:
	var rows: Array = sales.history.duplicate(true)
	for row: Dictionary in rows:
		row["lot"] = _id(row.kind, row.peer, row.ref)
		row["source"] = R.HOME
		row["dest"] = row.peer
		if row.kind == "handling":
			row["source"] = row.peer
			row["dest"] = R.HOME
			row["lot"] = Board.freight_id({"source": row.peer, "dest": R.HOME, "born": row.ref})
	return rows

static func valid(s: Variant, now: int) -> bool:
	if not R.exact(s, ["orders", "units", "turnover", "income", "last", "history"]) or not R.whole(s.orders):
		return false
	if not R.whole(s.units, 0, s.orders * MAX_LOT) or not R.whole(s.turnover, s.orders, s.orders * MAX_LOT * MAX_UNIT):
		return false
	if not R.whole(s.income, 0, s.turnover / R.SHARE_DIVISOR) or not s.last is Dictionary:
		return false
	if not s.history is Array or s.history.size() != mini(s.orders, R.KEEP):
		return false
	var lanes := ["alder", "handling", "artel"]
	for peer: int in CLIENTS:
		lanes.append(_lane("board", peer))
	if s.last.size() > mini(s.orders, lanes.size()):
		return false
	for lane: String in s.last:
		if lane not in lanes or not R.whole(s.last[lane], 0, R.LIMIT if lane == "artel" else now):
			return false
		if lane == "alder" and (s.last[lane] % 2 != 1 or s.last[lane] * Line.LEG + Line.DWELL > now):
			return false
	var seen := {}
	var at := 0
	var units: int = s.units
	var amount: int = s.turnover
	var income: int = s.income
	for row: Variant in s.history:
		if not R.exact(row, ["kind", "peer", "ref", "tick", "units", "amount", "credits"]) or not row.kind is String or row.kind not in SOURCES:
			return false
		if not R.whole(row.tick, at, now) or not R.whole(row.ref) or not R.whole(row.peer):
			return false
		if not R.whole(row.units, 0, MAX_LOT) or not R.whole(row.amount, 1, MAX_UNIT * MAX_LOT) or not R.whole(row.credits, 0, row.amount / R.SHARE_DIVISOR):
			return false
		if not _valid_sale(row.kind, row.peer, row.ref, row.tick, row.units, row.amount):
			return false
		var lane := _lane(row.kind, row.peer)
		if seen.get(lane, -1) >= row.ref:
			return false
		seen[lane] = row.ref
		at = row.tick
		units -= row.units
		amount -= row.amount
		income -= row.credits
	for lane: String in seen:
		if s.last.get(lane) != seen[lane]:
			return false
	var earlier: int = s.orders - s.history.size()
	return s.last.size() - seen.size() <= earlier and R.whole(units, 0, earlier * MAX_LOT) \
		and R.whole(amount, earlier, earlier * MAX_LOT * MAX_UNIT) and R.whole(income, 0, amount / R.SHARE_DIVISOR)
