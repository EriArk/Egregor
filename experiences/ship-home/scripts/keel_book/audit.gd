# SPDX-License-Identifier: GPL-3.0-or-later
extends RefCounted
## Read a detached candidate before touching the live book. The checksum is
## for interrupted/corrupt local saves; the profile supplies authentication.
const R = preload("rules.gd")
const Pilot = preload("pilot.gd")
const Trade = preload("trade.gd")
const Lots = preload("lots.gd")
const Yard = preload("yard.gd")
const FIELDS := ["version", "at", "cash", "pilot", "sales", "alder", "yard", "check"]
const CHECK_SIZE := 75 # ,"check":"<64 hex>"
const RECEIPTS := 16 # RegionDirector.RECEIPT_LIMIT

static func snapshot(book: Dictionary) -> Dictionary:
	if book.is_empty():
		return {}
	var result := book.duplicate(true)
	# Adding a key via dot notation can introduce StringName. Keep the
	# in-memory snapshot identical to its strict JSON representation.
	result["check"] = JSON.stringify(book, "", true).sha256_text()
	return result

# JSON numbers may be floats. Reject strings, booleans in numeric positions,
# non-finite or fractional counts, excessive recursion, cycles and huge rows.
static func _decode(value: Variant, budget: Array, depth: int) -> Variant:
	budget[0] -= 1
	if budget[0] < 0 or depth > 8:
		return null
	if value is int or value is float:
		return int(value) if R.whole(value, -2, R.MAX_TOTAL) else null
	if value is bool:
		return value
	if value is String:
		return value if value.length() <= 64 else null
	if value is Array and value.size() <= 66:
		var rows := []
		for entry: Variant in value:
			var item: Variant = _decode(entry, budget, depth + 1)
			if item == null:
				return null
			rows.append(item)
		return rows
	if value is Dictionary and value.size() <= 12:
		var record := {}
		for key: Variant in value:
			if not key is String or key.length() > 16:
				return null
			var field: Variant = _decode(value[key], budget, depth + 1)
			if field == null:
				return null
			record[key] = field
		return record
	return null

static func read(data: Variant, now: int) -> Dictionary:
	if not R.whole(now) or not R.exact(data, FIELDS):
		return {}
	var decoded: Variant = _decode(data, [1200], 0)
	if not decoded is Dictionary or not decoded.check is String or decoded.check.length() != 64:
		return {}
	var book: Dictionary = decoded
	var check: String = book.check
	book.erase("check")
	var text := JSON.stringify(book, "", true)
	if text.to_utf8_buffer().size() + CHECK_SIZE > R.MAX_BYTES or text.sha256_text() != check:
		return {}
	if not R.whole(book.version, R.VERSION, R.VERSION) or not R.whole(book.at, 0, now) or not R.whole(book.cash, 0, R.CEILING):
		return {}
	var personal := Pilot.read(book.pilot, book.at)
	if personal.is_empty() or not Trade.valid(book.sales, book.at) or not Lots.valid(book.alder, book.at):
		return {}
	if not Yard.valid(book.yard, book.at, book.pilot, book.alder) or not _allocations(book.yard, book.alder):
		return {}
	if not book.alder.shipment.is_empty() and (book.alder.shipment.leg + 1) * Lots.Line.LEG <= now:
		return {}
	if book.yard.run.get("due", now + 1) <= now:
		return {}
	var spent: int = personal.spent + Yard.spent(book.yard)
	if book.cash != R.OPENING + book.sales.income - spent:
		return {}
	return book

# Count the retained shift once, whichever hull received its output. A paid
# delivery can be split between the shelf, that shift and subsequent runs.
static func _allocations(y: Dictionary, q: Dictionary) -> bool:
	var batches := [y.run, y.latest]
	if not y.reserve.is_empty() and y.reserve.batch != y.latest:
		batches.append(y.reserve.batch)
	var receipts := {}
	var counts := {}
	for row: Dictionary in q.get("office", []):
		receipts[row.ref] = row
		counts[row.ref] = row.left
	for row: Dictionary in q.queue:
		var key := Vector2i(Trade.LAB, row.leg * Lots.Line.LEG + Lots.Line.DWELL)
		receipts[key] = row
		counts[key] = row.left
	var used := 0
	for batch: Dictionary in batches:
		for part: Dictionary in batch.get("inputs", []):
			if part.source != Trade.LAB:
				continue
			var key: Variant = part.ref if part.has("ref") else Vector2i(part.source, part.born)
			var receipt: Dictionary = receipts.get(key, part)
			if receipt.units != part.units or receipt.price != part.price:
				return false
			if part.has("ref"):
				if receipt.born != part.born or receipt.at != part.at:
					return false
			else:
				used += part.used
			receipts[key] = receipt
			counts[key] = counts.get(key, 0) + part.used
			if counts[key] > part.units:
				return false
	return used <= q.used

# Match the retained suffix in order, even for two handovers at the same tick.
# An older receipt may already have rolled out of the shared freight log.
static func _confirmed(rows: Array, notes: Array) -> bool:
	var i := rows.size() - 1
	for j in range(notes.size() - 1, -1, -1):
		if i < 0:
			break
		var note: Dictionary = notes[j]
		if not Trade.sample_import(note.source, note.dest, note.good):
			continue
		if note.carrier != Lots.CAPTAIN or note.units != rows[i].units or note.at != rows[i].at:
			return false
		i -= 1
	return i < 0 or (notes.size() == RECEIPTS and rows[i].at <= notes.front().at)

static func _slots(row: Dictionary) -> int:
	return ((1 << int(row.left)) - 1) << int(row.ahead)

# Cross-check the active batch against the physical port, the Alder counters
# and the existing pending SupplyTrace runs. No copy of the whole save in the
# ledger. RegionDirector has checked the regional arrays before this call.
static func fits(book: Dictionary, region: Dictionary) -> bool:
	var port: Dictionary = region.ports[str(R.HOME)]
	var y: Dictionary = book.yard
	var q: Dictionary = book.alder
	if not port.get("stock") is Array or port.stock.size() <= R.SAMPLE or not R.whole(port.stock[R.SAMPLE], 0, Lots.CAPACITY):
		return false
	if port.get("batches") != y.batches or port.get("batch_due") != y.run.get("due", 0):
		return false
	if (port.get("melt", {}).get("kind") == "assembling") != y.run.get("cast", false):
		return false
	if not q.queue.is_empty():
		var row: Dictionary = q.queue.back()
		if row.ahead + row.left > port.stock[R.SAMPLE]:
			return false
	var occupied := 0
	if q.has("office"):
		if not _confirmed(q.office, region.get("freight_receipts", [])):
			return false
		for row: Dictionary in q.office:
			if row.ahead + row.left > port.stock[R.SAMPLE]:
				return false
			occupied |= _slots(row)
		for row: Dictionary in q.queue:
			if occupied & _slots(row):
				return false
	var totals: Dictionary = region.get("transit", {}).get("totals", {}).get(str(R.HOME), {})
	if totals.get("crates", 0) < q.received:
		return false
	var inbound := false
	for load: Dictionary in region.get("transit", {}).get("loads", []):
		if load.home == Trade.LAB and load.dest == R.HOME and load.good == R.SAMPLE:
			if q.shipment.get("leg") != load.leg or q.shipment.units != load.units:
				return false
			inbound = true
	if inbound != (not q.shipment.is_empty()):
		return false
	var pending := {}
	for source: Dictionary in y.run.get("inputs", []):
		if source.source != Trade.LAB:
			pending[Vector2i(source.source, source.born)] = source
	for lot: Dictionary in region.get("supply_lots", []):
		if occupied and lot.dest == R.HOME and lot.good == R.SAMPLE and (occupied & _slots(lot)):
			return false
		if lot.dest != R.HOME or lot.runs.is_empty() or lot.runs.back().done != -1:
			continue
		var run: Dictionary = lot.runs.back()
		var key := Vector2i(lot.source, lot.born)
		if not pending.has(key) or y.run.start != run.start or pending[key].used != run.used:
			return false
		for field: String in ["good", "at", "units", "carrier"]:
			if pending[key][field] != lot[field]:
				return false
		pending.erase(key)
	return pending.is_empty()
