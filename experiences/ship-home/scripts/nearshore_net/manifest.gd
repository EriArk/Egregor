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

# Read this optional index only after parse() has checked the current
# pilot, epoch and issued hull. These are facts for local characters.
# The award outbox still accepts only the individual delivery receipts.
static func supply(yard: Dictionary) -> Dictionary:
	var ports := {}
	for receipt: Dictionary in yard.deliveries:
		ports[_port(receipt.dest)] = true
	var rows: Variant = yard.get("supplied", [])
	if not rows is Array:
		return ports
	var seen := {}
	for row in rows:
		if not row is Dictionary or not Ledger.valid_id(row.get("good")):
			return ports
		var dest := _port(row.get("dest"))
		if dest < 0 or row.dest != "port-" + str(dest):
			return ports
		if not Ledger.whole(row.get("units"), 1, MAXIMUM) or not Ledger.whole(row.get("loads"), 1, int(row.units)):
			return ports
		if not Ledger.whole(row.get("rescued"), 0, int(row.loads)):
			return ports
		if not seen.has(dest):
			seen[dest] = {}
		if seen[dest].has(row.good):
			return ports
		seen[dest][row.good] = true
	for dest in seen:
		ports[dest] = true
	return ports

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
			# An earlier selector already has first claim to the remaining
			# room. This is a capacity estimate only, including on restart.
			book.record_proof(row[1], row[2], rules)
		elif row[0] == "held":
			held[row[2]] = row
	var accepted := []
	var careers := {}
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
			careers[rules.evidence[row[1]].career] = true
	if accepted.is_empty():
		return false
	var offset := 0
	if not state.pending.is_empty() and state.pending.order.action not in ["lesson", "issue"]:
		offset = 1
	# Protect the sealed request and the order used in the capacity check.
	# An earlier trial can be what makes a new specimen admissible at 1000.
	# Unrelated drafts need not make a selector miss its 12-receipt window.
	for i in range(offset, state.rows.size()):
		var prior: Array = state.rows[i]
		if prior[0] in ["w", "general", "special", "title"] \
				or (prior[0] == "p" and careers.has(rules.evidence[prior[1]].career)):
			offset = i + 1
		elif prior[0] == "trial" and (prior[2] == "mixed" or careers.has(prior[2])):
			offset = i + 1
	state.rows = state.rows.slice(0, offset) + accepted + state.rows.slice(offset)
	return true
