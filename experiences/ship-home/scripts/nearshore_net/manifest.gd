# SPDX-License-Identifier: GPL-3.0-or-later
extends RefCounted
## Read the small, private part of a successful dispatch manifest. These are
## selectors for the server's ledger, not proofs of a payment or local awards.
const Wire = preload("protocol.gd")
const Catalog = Wire.Catalog
const Ledger = Wire.Ledger
const Career = preload("../registry/career.gd")
const LIMIT := 12
const MAXIMUM := 9007199254740991

static func _port(value: Variant) -> int:
	if not value is String or not value.begins_with("port-") or value.length() > 14:
		return -1
	var digits: String = value.substr(5)
	if not Wire.digits(digits):
		return -1
	return int(digits)

static func _entry(row: Variant, delivery: bool) -> Array:
	if not row is Dictionary or not Ledger.whole(row.get("revision"), 1, MAXIMUM):
		return []
	var start := _port(row.get("source"))
	var end := _port(row.get("dest"))
	if start < 0 or end < 0 or start == end:
		return []
	if delivery:
		if not row.get("id") is String or row.id.length() > 88 or not Wire.source(Catalog.DELIVERY, "freight/" + row.id):
			return []
		if not Ledger.valid_id(row.get("good")) or not Ledger.whole(row.get("units"), 1, MAXIMUM):
			return []
		if not Ledger.whole(row.get("fee"), 1, MAXIMUM) or not Ledger.whole(row.get("loaded"), 0, int(row.revision) - 1):
			return []
		if not Ledger.whole(row.get("tick"), 0, MAXIMUM) or not Ledger.whole(row.get("supplier_value"), 0, MAXIMUM):
			return []
		return ["w", Catalog.DELIVERY, "freight/" + row.id]
	if not Ledger.whole(row.get("departed"), 1, MAXIMUM) or not Ledger.whole(row.get("arrived"), int(row.departed), MAXIMUM):
		return []
	return ["w", Catalog.VOYAGE, "voyage/" + str(int(row.revision))]

static func parse(data: Dictionary, owner: String) -> Dictionary:
	if not data.get("player_id") is String or data.player_id != owner:
		return {}
	var yard: Variant = data.get("nearshore")
	if not yard is Dictionary or not yard.get("epoch") is String or yard.epoch != Wire.EPOCH:
		return {}
	if not Ledger.whole(yard.get("origin"), Wire.Yard.HOME, Wire.Yard.HOME):
		return {}
	if not yard.get("serial") is String or yard.serial != Wire.Yard.serial(owner):
		return {}
	if not yard.get("booked") is bool or not yard.booked or not yard.get("stage") is String or yard.stage != "issued":
		return {}
	if not yard.get("owner") is String or yard.owner != "pilot":
		return {}
	var entries := {}
	for field: String in ["voyages", "deliveries"]:
		var rows: Variant = yard.get(field)
		if not rows is Array or rows.size() > LIMIT:
			return {}
		# Rust returns newest first. Send the oldest first before it rotates out.
		for i: int in range(rows.size() - 1, -1, -1):
			var row := _entry(rows[i], field == "deliveries")
			if row.is_empty() or entries.has(row[2]):
				return {}
			entries[row[2]] = row
	return {"entries": entries}

static func enqueue(state: Dictionary, entries: Dictionary, career: Career) -> bool:
	if entries.is_empty() or career.rank < 0:
		return false
	var rules := Catalog.rules()
	var book := Ledger.new()
	if not book.read(career.snapshot(), state.owner, rules):
		return false
	var already := {}
	var held := {}
	for row: Array in state.rows:
		if row[0] == "w":
			already[row[2]] = true
		elif row[0] == "held":
			held[row[2]] = row
	var accepted := []
	for ref: String in entries:
		var row: Array = entries[ref]
		if already.has(ref) or book.seen.has(Ledger.token(ref)):
			continue
		# Capacity check only on this discarded copy. World credit is applied
		# to the real Career solely from a validated server projection.
		if book.record_proof(row[1], ref, rules).is_empty():
			if held.has(ref):
				state.rows.erase(held[ref])
			accepted.append(row)
	if accepted.is_empty():
		return false
	var offset := 0
	if not state.pending.is_empty() and state.pending.order.action not in ["lesson", "issue"]:
		offset = 1
	while offset < state.rows.size() and state.rows[offset][0] == "w":
		offset += 1
	state.rows = state.rows.slice(0, offset) + accepted + state.rows.slice(offset)
	return true
