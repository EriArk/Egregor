# SPDX-License-Identifier: GPL-3.0-or-later
extends RefCounted
## A personal notebook for the existing shipyard buyer. The caller owns the
## short-lived state. No wallet, lookup of distant yards or writes to a bid.
const Career = preload("../registry/career.gd")
const Parts = preload("../yard_catalog.gd")


static func _matches(book: Career, memory: Dictionary, session: int) -> bool:
	return book != null and not book.owner.is_empty() and memory.get("owner") == book.owner \
		and memory.get("session") == session


## Called only for the row personally inspected, after Parts.eligible. One
## pair per SKU from the finite yard catalogue. Repainting an identical quote
## must not erase the previous observation or refresh the old timestamp.
static func observe(book: Career, memory: Dictionary, session: int, bid: Dictionary,
		tick: int, utc: int) -> Dictionary:
	if not book or not book.has("trade", "price_memory"):
		return {}
	var result := memory if _matches(book, memory, session) else {
		"owner": book.owner, "session": session, "items": {}}
	if bid.get("units", 0) <= 0 or bid.get("cr", 0) <= 0 or bid.get("site", -1) < 0:
		return result
	var sku: String = bid.sale
	var pair: Dictionary = result.items.get(sku, {})
	var last: Dictionary = pair.get("last", {})
	if not last.is_empty() and tick >= last.tick and utc >= last.utc:
		if bid.site == last.site and bid.units == last.units and bid.cr == last.cr:
			if tick == last.tick:
				return result
			# Same price inspected again. Retain the earlier distinct price.
			last = pair.get("previous", {})
	else:
		last = {}
	var fresh := result.duplicate()
	fresh.items = result.items.duplicate()
	fresh.items[sku] = {"previous": last, "last": {"site": bid.site, "units": bid.units,
		"cr": bid.cr, "tick": tick, "utc": utc}}
	return fresh


## A remembered price always carries its lot size, place and observation
## time. A zero-demand offer is not a new valuation of the cargo.
static func previous(book: Career, memory: Dictionary, session: int, bid: Dictionary,
		tick: int, shift: float) -> Dictionary:
	if not _matches(book, memory, session) or not book.has("trade", "price_memory"):
		return {}
	var pair: Dictionary = memory.items.get(bid.sale, {})
	var latest: Dictionary = pair.get("last", {})
	if latest.is_empty() or tick < latest.tick:
		return {}
	var same: bool = bid.site == latest.site and bid.units == latest.units and bid.cr == latest.cr
	var row: Dictionary = pair.get("previous", {}) if same else latest
	if row.is_empty() or tick < row.tick or tick - row.tick > book.adjust("trade", "price_memory", shift):
		return {}
	return row.duplicate()


## The yard buys assay units. Read only this row's accepted offsets, at the
## same coverage (including incoming samples) as Parts.bid. A stale row can
## still be reviewed by the normal sale flow but supplies no new evidence.
static func at_yard(book: Career, pc, row: Dictionary) -> Dictionary:
	if not book or book.owner.is_empty() or not Parts.eligible(pc):
		return {}
	var store = pc.ship.store
	var w = pc.ship.flight.avionics.world
	var sku: String = row.id
	var bid: Dictionary = row.bid
	var aboard: int = store.drift.stock.get(sku, 0)
	if not Parts.NAMES.has(sku) or aboard <= 0 or aboard != row.aboard \
			or not w.devices.online() or bid != Parts.lot(pc, sku):
		return {}
	var rates := {}
	if bid.units > 0:
		var site := str(bid.site)
		var incoming: Dictionary = w.jobs.get(site, {})
		var coverage: int = w.ports[site].stock[2]
		if incoming.get("good", -1) == 2:
			coverage += int(incoming.units)
		var base := 0
		for offset: int in bid.units:
			base += w.goods_unit_price(2, coverage + offset)
		rates = {"base": base, "first": Parts.bid(pc, sku), "last": Parts.bid(pc, sku, bid.units - 1)}
	return inspect(book, bid, aboard, store.Fleet.MODELS[store.model].lot, rates)


## Round outwards so the displayed interval always includes the observation.
## Resolution starts at half a count or half a credit per assay unit.
static func _percent(part: int, total: int, error: float) -> Vector2i:
	if part == 0 or part == total:
		return Vector2i.ONE * (0 if part == 0 else 100)
	return Vector2i(maxi(0, floori(100.0 * (part - error) / total)),
			mini(100, ceili(100.0 * (part + error) / total)))


## Stock records counts, not purity, damage or cubic metres. Assess the
## material's share of the offer and the last load at this hull's lot size.
## A taper in the buyer's rates is a price warning only.
static func inspect(book: Career, bid: Dictionary, aboard: int, capacity: int,
		rates: Dictionary = {}) -> Dictionary:
	if not book or book.owner.is_empty() or capacity <= 0 or aboard <= 0:
		return {}
	var units: int = bid.units
	if units < 0 or units > mini(aboard, capacity):
		return {}
	var last := (aboard - 1) % capacity + 1
	var result := {"loads": ceili(float(aboard) / capacity), "capacity": capacity,
			"fill": _percent(last, capacity, book.adjust("trade", "volume_error", 0.5))}
	if units == 0 or bid.cr <= 0:
		return result
	result.average = float(bid.cr) / units
	if rates.is_empty():
		return result
	if rates.base > 0 and rates.base <= bid.cr:
		result.premium = _percent(bid.cr - rates.base, bid.cr,
				book.adjust("trade", "grade_error", 0.5 * units))
	# Baseline sensitivity is one credit per accepted unit below the
	# opening rate. Unpurchased cargo never contributes to this gap.
	var loss: int = rates.first * units - bid.cr
	if units > 1 and rates.first > rates.last and rates.last > 0 \
			and loss >= book.adjust("trade", "flaw_threshold", float(units)):
		result.taper = Vector2i(rates.first, rates.last)
	return result
