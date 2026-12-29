# SPDX-License-Identifier: GPL-3.0-or-later
extends RefCounted
## SupplyTrace covers same-sector freight. Alder and paid lab imports have
## separate receipts but share the same physical FIFO of samples at the yard.
const R = preload("rules.gd")
const Line = preload("../public_line.gd")
const Trade = preload("trade.gd")
const Board = Trade.Board
const Exchange = preload("../transit_exchange.gd")
const SAMPLE := R.SAMPLE
const CAPACITY := 36 # RegionDirector.MAX_STOCK + LOT
const HOLD := Exchange.FEEDER_HOLD
const DRAW_LANES := ["alder", "75", "77", "78"]
const SAMPLE_PRICE := 4 # RegionDirector.GOODS_BASE_PRICE[SAMPLE]
const CAPTAIN := -2 # RegionDirector.CAPTAIN

static func fresh() -> Dictionary:
	return {"leg": -1, "received": 0, "used": 0, "moved": 0, "queue": [], "draws": {}, "shipment": {}}

static func loaded(w, q: Dictionary, row: Dictionary, price: int) -> bool:
	if not q.shipment.is_empty() or row.get("home") != Trade.LAB or row.get("dest") != R.HOME or row.get("good") != SAMPLE:
		return false
	if row.get("ready") != w.now or row.site != Trade.LAB or not R.whole(row.get("units"), 1, HOLD):
		return false
	if row.leg <= q.leg or row.leg % 2 or row.leg * Line.LEG + Line.DWELL != w.now:
		return false
	if w.transit.loads.is_empty() or not is_same(w.transit.loads.back(), row):
		return false
	var remaining: int = w.ports[str(Trade.LAB)].stock[SAMPLE] - w.reserved_exports(Trade.LAB, SAMPLE)
	var free: int = remaining + row.units - w.districts.get(Trade.LAB, {}).get("reserve", 3)
	if price != w.goods_unit_price(SAMPLE, free):
		return false
	q["shipment"] = {"leg": row.leg, "units": row.units, "price": price}
	return true

static func arrived(w, q: Dictionary, run: Dictionary, row: Dictionary) -> bool:
	if row.get("home") != Trade.LAB or row.get("dest") != R.HOME or row.get("good") != SAMPLE:
		return false
	if row.get("leg") != -1 or row.get("site") != R.HOME or not R.whole(row.get("units"), 1, HOLD):
		return false
	if w.now < Line.LEG or w.now % Line.LEG != 0 or run != Line.service(w.now - 1, Line.ALDER, w.corridor):
		return false
	if run.dest != R.HOME or run.number <= q.leg or run.number != q.shipment.get("leg"):
		return false
	if row.units != q.shipment.units or row.ready != w.now + Exchange.CHANGE:
		return false
	if w.transit.totals.get(str(R.HOME), {}).get("crates", 0) < q.received + row.units:
		return false
	var stock: int = w.ports[str(R.HOME)].stock[SAMPLE]
	var prior: int = stock - row.units
	if prior < 0 or stock > CAPACITY:
		return false
	if not q.queue.is_empty() and prior < q.queue.back().ahead + q.queue.back().left:
		return false
	q.queue.append({"leg": run.number, "ahead": prior, "units": row.units, "left": row.units, "price": q.shipment.price})
	q["shipment"] = {}
	q["leg"] = run.number
	q["received"] += row.units
	return true

# The desk has paid this stop and already put the samples on the shelf.
# The newest receipt also guards a split invoice after its lot is exhausted.
static func received(w, q: Dictionary, order: Dictionary, receipt: Dictionary, ref: int) -> bool:
	var rows: Array = q.get("office", [])
	var prior: int = w.ports[str(R.HOME)].stock[SAMPLE] - receipt.units
	if not R.whole(order.price, SAMPLE_PRICE, SAMPLE_PRICE * 2) or not R.whole(receipt.units, 1, Trade.MAX_LOT):
		return false
	if prior < 0 or prior + receipt.units > CAPACITY:
		return false
	if not q.queue.is_empty() and prior < q.queue.back().ahead + q.queue.back().left:
		return false
	if not rows.is_empty():
		var last: Dictionary = rows.back()
		if ref <= last.ref + last.ref % 2 or prior < last.ahead + last.left:
			return false
		if last.left == 0:
			rows.pop_back()
	rows.append({"ref": ref, "born": order.at, "at": receipt.at, "price": order.price,
		"units": receipt.units, "left": receipt.units, "ahead": prior})
	q["office"] = rows
	return true

# Called just *after* a proven stock withdrawal. A row spans an interval
# [ahead, ahead + left) in the stock before the draw, as in SupplyTrace.
static func draw(q: Dictionary, units: int, productive: bool) -> Array:
	var inputs := []
	var rows: Array = q.get("office", [])
	for row: Dictionary in q.queue + rows:
		var used := clampi(units - int(row.ahead), 0, row.left)
		row["ahead"] = maxi(0, row.ahead - units)
		if used == 0:
			continue
		row["left"] -= used
		if row.has("ref"):
			if productive:
				inputs.append({"source": Trade.LAB, "good": SAMPLE, "born": row.born, "at": row.at,
					"units": row.units, "used": used, "price": row.price, "ref": row.ref, "carrier": CAPTAIN})
		elif productive:
			q["used"] += used
			inputs.append({"source": Trade.LAB, "good": SAMPLE, "born": row.leg * Line.LEG + Line.DWELL,
				"at": (row.leg + 1) * Line.LEG, "units": row.units, "used": used, "price": row.price})
		else:
			q["moved"] += used
	while not q.queue.is_empty() and q.queue.front().left == 0:
		q.queue.pop_front()
	while rows.size() > 1 and rows.front().left == 0:
		rows.pop_front()
	return inputs

static func moved(q: Dictionary, lane: String, ref: int, units: int) -> bool:
	if ref <= q.draws.get(lane, -1):
		return false
	q.draws[lane] = ref
	draw(q, units, false)
	return true

static func inputs(w, q: Dictionary) -> Array:
	var result := draw(q, R.Yard.INPUTS[SAMPLE], true)
	# Read the confirmed board allocations, never consume stock a second time.
	for part: Dictionary in w.supply.batch(R.HOME, w.now).get("inputs", []):
		var lot: Dictionary = w.supply.lots[part.lot]
		result.append({"source": lot.source, "good": lot.good, "born": lot.born,
			"at": lot.at, "units": lot.units, "used": part.used, "carrier": lot.carrier})
	return result

static func describe(batch: Dictionary) -> Dictionary:
	if batch.is_empty():
		return {}
	var report := batch.duplicate(true)
	report["id"] = "shift-%d-%d" % [R.HOME, batch.start]
	report["dest"] = R.HOME
	for item: Dictionary in report.inputs:
		item["dest"] = R.HOME
		if item.has("ref"):
			item["lot"] = "office-%d-%d-%d" % [item.source, R.HOME, item.ref]
		elif item.source == Trade.LAB:
			item["leg"] = (item.born - Line.DWELL) / Line.LEG
			item["lot"] = "alder-%d-%d-%d-%d" % [item.source, R.HOME, item.leg, item.good]
		else:
			item["lot"] = Board.freight_id(item)
	return report

static func _office(rows: Variant, now: int) -> bool:
	if not rows is Array or rows.size() > CAPACITY:
		return false
	var last := 0
	var at := 0
	var end := 0
	for row: Variant in rows:
		if not R.exact(row, ["ref", "born", "at", "price", "units", "left", "ahead"]):
			return false
		# A buyer occurs at most once per invoice, including two-stop orders.
		if not R.whole(row.ref, last + 1, Trade.office_ref(R.LIMIT, 2)) or not R.whole(row.born, at, now) \
				or not R.whole(row.at, row.born, now) or not R.whole(row.price, SAMPLE_PRICE, SAMPLE_PRICE * 2):
			return false
		if not R.whole(row.units, 1, Trade.MAX_LOT) or not R.whole(row.left, int(rows.size() > 1), row.units):
			return false
		if not R.whole(row.ahead, end, CAPACITY - row.left) or (row.left != row.units and row.ahead != 0):
			return false
		last = row.ref + row.ref % 2
		at = row.at
		end = row.ahead + row.left
	return true

static func valid(q: Variant, now: int) -> bool:
	var fields := ["leg", "received", "used", "moved", "queue", "draws", "shipment"]
	if q is Dictionary and q.has("office"):
		fields.append("office")
		if not _office(q.office, now):
			return false
	if not R.exact(q, fields):
		return false
	if not R.whole(q.leg, -1, now / Line.LEG - 1) or (q.leg != -1 and q.leg % 2 != 0):
		return false
	if not R.whole(q.received, 0, (q.leg + 1) * HOLD) or (q.leg == -1) != (q.received == 0):
		return false
	if not R.whole(q.used, 0, q.received) or not R.whole(q.moved, 0, q.received - q.used):
		return false
	if not q.shipment is Dictionary:
		return false
	if not q.shipment.is_empty():
		var ship: Dictionary = q.shipment
		if not R.exact(ship, ["leg", "units", "price"]) or not R.whole(ship.leg, q.leg + 1, now / Line.LEG) or ship.leg % 2:
			return false
		if ship.leg * Line.LEG + Line.DWELL > now or (ship.leg + 1) * Line.LEG <= now:
			return false
		if not R.whole(ship.units, 1, HOLD) or not R.whole(ship.price, SAMPLE_PRICE, SAMPLE_PRICE * 2):
			return false
	if not q.draws is Dictionary or q.draws.size() > DRAW_LANES.size():
		return false
	for lane: String in q.draws:
		if lane not in DRAW_LANES or not R.whole(q.draws[lane], 0, now):
			return false
	if not q.queue is Array or q.queue.size() > CAPACITY:
		return false
	var last := -1
	var end := 0
	var count: int = q.used + q.moved
	for item: Variant in q.queue:
		if not R.exact(item, ["leg", "ahead", "units", "left", "price"]) or not R.whole(item.leg, last + 1, q.leg) or item.leg % 2:
			return false
		if not R.whole(item.price, SAMPLE_PRICE, SAMPLE_PRICE * 2) or not R.whole(item.units, 1, HOLD) or not R.whole(item.left, 1, item.units):
			return false
		if not R.whole(item.ahead, end, CAPACITY - item.left) or (item.left != item.units and item.ahead != 0):
			return false
		last = item.leg
		end = item.ahead + item.left
		count += item.left
	return count == q.received and (last < 0 or last == q.leg)

static func valid_inputs(parts: Variant, start: int, q: Dictionary) -> bool:
	if not parts is Array or parts.size() > R.Yard.INPUTS[0] + R.Yard.INPUTS[SAMPLE]:
		return false
	var seen := {}
	var totals := {0: 0, SAMPLE: 0}
	for item: Variant in parts:
		if not item is Dictionary or not R.whole(item.get("source")) or not R.whole(item.get("good")):
			return false
		if not R.Yard.INPUTS.has(item.good) or not R.whole(item.get("born"), 0, start) or not R.whole(item.get("at"), item.born, start):
			return false
		if not R.whole(item.get("units"), 1, Trade.MAX_LOT) or not R.whole(item.get("used"), 1, item.units):
			return false
		if item.has("ref"):
			var rows: Array = q.get("office", [])
			if rows.is_empty() or item.size() != 9 or item.source != Trade.LAB or item.good != SAMPLE \
					or item.get("carrier") != CAPTAIN or not R.whole(item.get("price"), SAMPLE_PRICE, SAMPLE_PRICE * 2) \
					or not R.whole(item.ref, 1, rows.back().ref):
				return false
		elif item.source == Trade.LAB:
			if item.size() != 7 or not R.whole(item.get("price"), SAMPLE_PRICE, SAMPLE_PRICE * 2) or item.good != SAMPLE or item.units > HOLD or item.at != item.born + Line.CROSSING:
				return false
			var leg: int = item.at / Line.LEG - 1
			if item.at % Line.LEG or leg < 0 or leg % 2 or leg > q.leg or item.used > q.used:
				return false
		elif item.size() != 7 or item.source not in [R.Channel.GATE, R.HOME + 1, R.HOME + 2] \
				or not R.whole(item.get("carrier"), CAPTAIN, R.HOME + 3) or item.carrier not in [CAPTAIN, R.HOME + 3]:
			return false
		var key: Variant = item.ref if item.has("ref") else Vector2i(item.source, item.born)
		if seen.has(key):
			return false
		seen[key] = true
		totals[item.good] += item.used
		if totals[item.good] > R.Yard.INPUTS[item.good]:
			return false
	return true
