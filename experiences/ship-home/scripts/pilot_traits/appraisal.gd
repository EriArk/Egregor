# SPDX-License-Identifier: GPL-3.0-or-later
extends RefCounted
## A personal notebook for the existing shipyard buyer. The caller owns the
## short-lived state. No wallet, lookup of distant yards or writes to a bid.
const Career = preload("../registry/career.gd")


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


## The game prices salvage in assay units without hidden grades or quality.
## Compare the unit value of this actual lot, the number of full loads and
## the buyer's ability to take the offered lot. No changes to the contract.
static func inspect(book: Career, bid: Dictionary, aboard: int, capacity: int) -> Dictionary:
	if not book or capacity <= 0 or aboard <= 0:
		return {}
	var result := {}
	var units: int = bid.units
	if units > 0 and book.has("trade", "grade_error"):
		result.average = float(bid.cr) / units
	if book.has("trade", "volume_error"):
		result.loads = ceili(float(aboard) / capacity)
		result.capacity = capacity
	if book.has("trade", "flaw_threshold") and units < mini(aboard, capacity):
		result.shortfall = mini(aboard, capacity) - units
	return result
