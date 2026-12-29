# SPDX-License-Identifier: GPL-3.0-or-later
extends RefCounted
## Ember Hill's material ledger. Read the actual FIFO at the district
## turn. Neither a relief crew nor a feeding bell is a delivery.
const Mill = preload("mill.gd")
const Route = preload("relay_route.gd")
const Ranch = preload("../ranch_plan.gd")
const Food = Mill.Food
const Shop = Food.Shop
const Jobs = Shop.Jobs
const Trial = Mill.Trial
const SITE := Route.PASTURE
const WORKER := "ranch/stand/herder"
const PREFIX := "ember-isle/dairy/"
const SAMPLES := 2
# home.gd charges two habitat points for gathering plants. This cutting
# is fed on the spot, never deposited as an extra item in either pantry.
const CUT := 2
const GROUND := 45
const HERD := 5
const SPEC: Dictionary = Jobs.Roles.JOBS.herder
const VERSION := 1


static func farm(w, site: int) -> bool:
	if site != SITE or not w.ports.has(str(site)) or not w.R.ISLANDS.has(site):
		return false
	var d: Dictionary = w.districts.get(site, {})
	return w.R.CONTACTS[site].site == 14 and w.R.BERTH_CONTACT[14] == site \
			and d.get("id") == SPEC.anchor and d.output == Food.FOOD and d.need == SAMPLES \
			and w.PORTS[site] == [Food.FOOD, SAMPLES] and w.port_service(site).is_empty() \
			and w.Life.PRODUCE.get(d.id) == SPEC.output


static func clock(w) -> Dictionary:
	return {"habitat": Mill.Biome.describe(Ranch.KEY, w.R.ISLANDS[SITE][2])}


static func name_of(born: int) -> String:
	return PREFIX + "%010d" % born


static func cutting(habitat: int) -> int:
	return maxi(0, (habitat - GROUND) / CUT)


# Post assignment comes from the scheduler. The animal health condition
# and the remaining interval come from the district, never from that post.
static func duty(w, row: Variant, at: int, active: bool) -> bool:
	if not row is Dictionary or row.size() != 6 or row.get("venue") != SPEC.workplace \
			or not Shop._count(row.get("slot"), at / w.Service.SHIFT) \
			or not Shop._count(row.get("since"), Trial.FOREVER) or not Shop._count(row.get("until"), Trial.FOREVER) \
			or row.since < row.slot * w.Service.SHIFT or row.until <= row.since \
			or row.until > (row.slot + 1) * w.Service.SHIFT or not row.get("skills") is Dictionary \
			or not row.get("tools") is Dictionary or row.skills.size() != 1 or row.tools.size() != 1 \
			or not Shop._count(row.skills.get(SPEC.skill)) or not row.tools.get(SPEC.tool) is bool:
		return false
	return not active or (row.since <= at and at + Trial.seconds(clock(w), SPEC.minutes) <= row.until
			and row.skills[SPEC.skill] >= SPEC.level and row.tools[SPEC.tool])


# SupplyTrace deliberately doesn't store prices. Keep just the actual
# delivered invoice while any of its samples are still in the FIFO.
static func invoice(w, id: String, bill: Variant, lot: Dictionary) -> bool:
	if not bill is Dictionary or bill.size() != 3 or lot.get("dest") != SITE or lot.get("good") != SAMPLES \
			or id != Food.Board.freight_id(lot) or bill.get("units") != lot.units \
			or not Shop._count(bill.units, w.LOT) or bill.units == 0 \
			or not Shop._count(bill.get("goods_value")) or bill.goods_value == 0 or bill.goods_value % bill.units \
			or not Shop._count(bill.get("fee")):
		return false
	var rate: int = w.freight_quote(1, w.distance_between(lot.source, SITE))
	# A continuity premium cannot exceed the gap to 75% of the
	# station float, scaled at four times the commodity's base price.
	var base: int = w.GOODS_BASE_PRICE[SAMPLES]
	var price: int = bill.goods_value / bill.units
	return bill.fee >= bill.units * rate and bill.fee <= w.LOT * rate \
			and price >= base and price <= w.goods_unit_price(SAMPLES, 0) + 3 * base


# Run after SupplyTrace.prune, including arrivals at other ports. Only
# records for physical supplies and the live draw need an external link.
static func retire(w) -> void:
	var book: Dictionary = w.ports[str(SITE)].get("dairy", {})
	if book.is_empty():
		return
	var drawn: Dictionary = book.get("work", {}).get("inputs", {}).get("samples", {}).get("lines", {})
	for key: String in book.prices.keys():
		if not drawn.has(key) and w.supply.lots.get(key, {}).get("left", 0) == 0:
			book.prices.erase(key)


static func received(w, job: Dictionary) -> bool:
	var port: Dictionary = w.ports[str(SITE)]
	if not port.has("dairy") or job.get("dest") != SITE or job.get("good") != SAMPLES \
			or job.get("phase") != "delivered" or not is_same(job, w.jobs.get(str(SITE))):
		return false
	var id := Food.Board.freight_id(job)
	var lot: Dictionary = w.supply.lots.get(id, {})
	var bill := {"units": job.units, "goods_value": job.goods_value, "fee": job.fee}
	if not invoice(w, id, bill, lot) or lot.at != w.now or lot.left != lot.units or lot.carrier != job.owner:
		return false
	var prices: Dictionary = port.dairy.prices
	if prices.has(id):
		return prices[id] == bill
	retire(w)
	prices[id] = bill
	return true


# Split both the price and the freight fee by the *original* position.
# Previous turns and maintenance may already have used some places.
static func _share(total: int, count: int, first: int, used: int) -> int:
	return total / count * used + clampi(total % count - first, 0, used)


# Capture the specific input intervals BEFORE the one native draw. Gaps
# are real anonymous samples (including the opening six), with no carrier.
static func samples(w, prices: Dictionary) -> Dictionary:
	var required: int = w.League.shift_cost(w.districts[SITE])
	var stock: Array = w.ports[str(SITE)].stock
	if stock[SAMPLES] - w.reserved_exports(SITE, SAMPLES) < required:
		return {}
	var left := required
	var lines := {}
	var amount := 0
	for id: String in w.supply.lots:
		var lot: Dictionary = w.supply.lots[id]
		if lot.dest != SITE or lot.good != SAMPLES or lot.left == 0:
			continue
		var used := clampi(required - lot.ahead, 0, lot.left)
		if used == 0:
			continue
		if used > left or not invoice(w, id, prices.get(id), lot):
			return {}
		var bill: Dictionary = prices[id]
		var first: int = lot.units - lot.left
		var cost := _share(bill.goods_value, lot.units, first, used) + _share(bill.fee, lot.units, first, used)
		lines[id] = {"source": lot.source, "carrier": lot.carrier, "hull": lot.hull, "at": lot.at, "born": lot.born,
				"first": first, "used": used, "bill": bill.duplicate(), "cost": cost}
		amount += cost
		left -= used
	amount += left * w.GOODS_BASE_PRICE[SAMPLES]
	return {"units": required, "local": left, "lines": lines, "goods_value": amount}


# A captain's ship and the Marigold are distinct carriers. When a
# retained lot spans later draws, match the original run, not the last one.
static func _provenance(w, id: String, line: Dictionary, born: int, active: bool) -> bool:
	if line.carrier == w.CAPTAIN:
		if line.get("hull") not in w.Fleet.MODELS:
			return false
	elif line.get("hull") != "" or w.R.CONTACTS[line.carrier].sector != w.R.CONTACTS[SITE].sector:
		return false
	var lot: Dictionary = w.supply.lots.get(id, {})
	if lot.is_empty():
		return not active
	if lot.source != line.source or lot.born != line.born or lot.at != line.at or lot.units != line.bill.units \
			or lot.carrier != line.carrier or lot.hull != line.hull \
			or lot.dest != SITE or lot.good != SAMPLES or lot.left > lot.units - line.first - line.used:
		return false
	var prices: Dictionary = w.ports[str(SITE)].dairy.prices
	if (active or prices.has(id)) and prices.get(id) != line.bill:
		return false
	var prior := 0
	for run: Dictionary in lot.runs:
		if run.start == born:
			return run.used == line.used and run.done == born and run.made == w.districts[SITE].units \
					and prior <= line.first and line.first <= prior + lot.moved
		prior += run.used
	return false


# While work is live, every recorded interval must also be present in
# the native shift report. A paid slip outlives the rolling trace.
static func supplied(w, born: int, draw: Variant, active: bool) -> bool:
	var required: int = w.League.shift_cost(w.districts[SITE])
	if not draw is Dictionary or draw.size() != 4 or draw.get("units") != required \
			or not Shop._count(draw.get("local"), required) or not draw.get("lines") is Dictionary \
			or draw.lines.size() > required:
		return false
	var left: int = required - draw.local
	var amount: int = draw.local * w.GOODS_BASE_PRICE[SAMPLES]
	var batch: Dictionary = w.supply.batch(SITE, born)
	if not batch.is_empty() and (batch.done != born or batch.made != w.districts[SITE].units):
		return false
	if active and batch.get("inputs", []).size() != draw.lines.size():
		return false
	# A paid receipt may outlive part of the short trace. Every input
	# still visible in that trace must agree, even after the work ended.
	for input: Dictionary in batch.get("inputs", []):
		if not draw.lines.has(input.lot) or input.good != SAMPLES:
			return false
	for id: String in draw.lines:
		var line: Variant = draw.lines[id]
		if not line is Dictionary or line.size() != 9 or not Shop._count(line.get("at"), born) \
				or not Shop._count(line.get("born"), line.at) or not Shop._count(line.get("source")) \
				or not w.PORTS.has(line.source) or line.source == SITE \
				or w.R.CONTACTS[line.source].sector != w.R.CONTACTS[SITE].sector \
				or not line.get("carrier") is int or not (line.carrier == w.CAPTAIN or w.FLEET.has(line.carrier)) \
				or not Shop._count(line.get("used"), left) or line.used == 0 \
				or not line.get("bill") is Dictionary or not Shop._count(line.bill.get("units"), w.LOT) \
				or not Shop._count(line.get("first"), line.bill.units - line.used):
			return false
		var source := {"source": line.source, "dest": SITE, "born": line.born, "good": SAMPLES, "units": line.bill.units}
		if not invoice(w, id, line.bill, source):
			return false
		var cost := _share(line.bill.goods_value, line.bill.units, line.first, line.used)
		cost += _share(line.bill.fee, line.bill.units, line.first, line.used)
		if line.get("cost") != cost or not _provenance(w, id, line, born, active):
			return false
		left -= line.used
		amount += cost
	return left == 0 and draw.get("goods_value") == amount


static func batch(w, born: int, samples_used: Dictionary, town: Dictionary, shift: Dictionary) -> Dictionary:
	var entry := clock(w)
	var start := Trial.minutes(entry, born)
	var due := born + Trial.seconds(entry, SPEC.minutes)
	# One on-farm sack at the cooperative's cereal transfer value. The
	# district already paid its sample supplier. Neither is charged twice.
	var feed := {"units": SPEC.inputs.feed, "habitat": town.habitat, "cut": CUT * SPEC.inputs.feed,
			"herd": town.herd, "comfort": town.comfort, "goods_value": Mill.GRAIN_VALUE * SPEC.inputs.feed}
	return {"version": VERSION, "id": name_of(born), "source": SITE, "dest": Route.TOWN, "worker": WORKER,
			"shift": shift.duplicate(true), "born": born, "due": due, "start": start, "finish": start + SPEC.minutes,
			"wage": SPEC.pay,
			"sku": SPEC.output, "units": SPEC.units, "goods_value": feed.goods_value + samples_used.goods_value + SPEC.pay,
			"inputs": {"feed": feed, "samples": samples_used, "range": {"id": "shift-%d-%d" % [SITE, born],
					"units": w.districts[SITE].units}}}


static func valid_batch(w, b: Variant, paid: bool) -> bool:
	if not b is Dictionary or not Shop._count(b.get("born"), w.now) or b.born == 0 \
			or b.born % w.districts[SITE].period or not duty(w, b.get("shift"), b.born, true) \
			or not b.get("inputs") is Dictionary \
			or not b.inputs.get("feed") is Dictionary or not supplied(w, b.born, b.inputs.get("samples"), not paid):
		return false
	var feed: Dictionary = b.inputs.feed
	if not Shop._count(feed.get("herd"), 12) or feed.herd < HERD or not Shop._count(feed.get("comfort"), 100) \
			or feed.comfort < 35 or not Shop._count(feed.get("habitat"), 100) or cutting(feed.habitat) < SPEC.inputs.feed:
		return false
	var expected := batch(w, b.born, b.inputs.samples, feed, b.shift)
	var minute: int = expected.start % Shop.Shift.DAY
	if minute < SPEC.window[0] or minute + SPEC.minutes > SPEC.window[1] or expected.due > Trial.FOREVER \
			or expected.due > (b.born / w.Service.SHIFT + 1) * w.Service.SHIFT:
		return false
	if paid:
		if not Shop._count(b.get("paid_at"), w.now) or b.paid_at < expected.due:
			return false
		expected.paid_at = b.paid_at
	return b == expected
