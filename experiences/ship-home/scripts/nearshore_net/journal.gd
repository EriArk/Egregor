# SPDX-License-Identifier: GPL-3.0-or-later
extends RefCounted
## An offline outbox, never an independent profile. Rows only retain information
## needed to submit a result after Career has rotated its six full references.
const Wire = preload("protocol.gd")
const Catalog = Wire.Catalog
const Ledger = Wire.Ledger
const Career = preload("../registry/career.gd")
const Yard = Wire.Yard
const SCHEMA := 1
const MAX_BYTES := 262144 # Local only. No part of the complete outbox goes on the wire.
const MAX_ROWS := 2048
const FIELDS := ["schema", "epoch", "owner", "head", "rows", "pending", "check"]
const HEAD := [
	"version", "stamp", "started_at", "lessons", "rank", "applied",
	"title", "points", "verified", "major", "choices"
]

static func fresh(owner: String) -> Dictionary:
	var state := {"schema": SCHEMA, "epoch": Wire.EPOCH, "owner": owner, "head": {}, "rows": [], "pending": {}}
	seal(state)
	return state

static func seal(state: Dictionary) -> void:
	state.erase("check")
	state["check"] = JSON.stringify(state, "", true).sha256_text()

static func floor_of(data: Dictionary) -> Dictionary:
	var reg: Dictionary = data.registry
	var choices := {}
	for id: String in reg.effects:
		choices[id] = reg.effects[id].size()
	return {
		"version": data.version, "stamp": Wire.digest(data), "started_at": data.started_at,
		"lessons": data.lessons, "rank": reg.rank, "applied": reg.applied,
		"title": reg.title, "points": reg.points, "verified": data.verified,
		"major": reg.major, "choices": choices
	}

static func newer(head: Dictionary, data: Dictionary) -> bool:
	if head.is_empty():
		return true
	if data.version < head.version or (head.version > 0 and data.started_at != head.started_at):
		return false
	if head.version == data.version:
		return Wire.digest(data) == head.stamp
	var reg: Dictionary = data.registry
	if not Wire.prefix(head.lessons, data.lessons) or reg.rank < head.rank or reg.applied < head.applied:
		return false
	if "badge" in head.lessons:
		# Later practice cannot rewrite a completed delivery or a signature.
		for id: String in data.lessons.slice(head.lessons.size()):
			if id in Wire.Course.Plan.TRAY or (head.rank >= 0 and Wire.Course.Plan.group(id) == "required"):
				return false
	if head.title != "" and reg.title == "":
		return false
	for id: String in head.points:
		if reg.points.get(id, 0) < head.points[id] or data.verified.get(id, 0) < head.verified.get(id, 0):
			return false
		if reg.effects.get(id, []).size() < head.choices.get(id, 0):
			return false
	for key: String in head.major:
		if key not in reg.major:
			return false
	return true

static func _digest(value: Variant) -> bool:
	return value is String and value.length() == 64 and Yard.valid_key(value.left(32)) and Yard.valid_key(value.right(32))

static func _head(head: Variant, owner: String) -> bool:
	if not head is Dictionary or head.is_empty():
		return head is Dictionary
	if not Ledger.exact(head, HEAD) or not Ledger.whole(head.version, 0, Wire.LIMIT) or not _digest(head.stamp):
		return false
	if (head.version == 0 and head.started_at != null) or (head.version > 0 and not Wire.timestamp(head.started_at)):
		return false
	if not Ledger.whole(head.rank, -1, Catalog.GATES.size()) or not Ledger.whole(head.applied, 0, maxi(0, head.rank)):
		return false
	if owner.is_empty() or Yard.uuid(owner) != owner or Wire.Lessons.read(head.lessons, head.rank >= 0).is_empty():
		return false
	if head.version < ceili(head.lessons.size() / float(Wire.BATCH)) + int(head.rank >= 0):
		return false
	if not head.title is String or not head.points is Dictionary or not head.verified is Dictionary or not head.choices is Dictionary:
		return false
	if not head.points.has_all(head.verified.keys()) or not head.points.has_all(head.choices.keys()):
		return false
	if head.title != "" and not head.points.has(head.title):
		return false
	for id: String in head.points:
		if id not in Catalog.IDS or not Ledger.whole(head.points[id], 1, Catalog.STEPS[-1]):
			return false
		if not Ledger.whole(head.verified.get(id, 0), 0, head.points[id]):
			return false
		if not Ledger.whole(head.choices.get(id, 0), 0, Catalog.level(head.points[id])):
			return false
	if not head.major is Array:
		return false
	var previous := ""
	var rules := Catalog.rules()
	for key: Variant in head.major:
		if not key is String or key <= previous or not rules.evidence.has(key) or not rules.evidence[key].major:
			return false
		previous = key
	return true

static func _key(value: Variant) -> bool:
	return value is String and (value == "" or Yard.valid_key(value))

# p = witnessed local practice, w = pending world receipt (no local credit yet).
# All other rows lock the actual choice, ordinal/rank and source of consent.
static func _row(row: Variant, rules: Dictionary) -> bool:
	if not row is Array or row.is_empty() or not row[0] is String:
		return false
	match row[0]:
		"p", "w", "held":
			if row.size() != 3 or not row[1] is String or not rules.evidence.has(row[1]) or not Wire.source(row[1], row[2]):
				return false
			return (row[0] != "p") == (row[1] in [Catalog.DELIVERY, Catalog.VOYAGE])
		"trial":
			if row.size() != 4 or not Ledger.whole(row[1], 1, Catalog.GATES.size()) or not row[2] is String or not row[3] is Array:
				return false
			var mixed: bool = row[2] == "mixed"
			if (not mixed and row[2] not in Catalog.IDS) or row[3].size() != (Catalog.MIXED if mixed else 1):
				return false
			var seen := {}
			for ref: Variant in row[3]:
				if not Ledger.valid_id(ref) or seen.has(ref):
					return false
				seen[ref] = true
			return true
		"general":
			return row.size() == 3 and Ledger.whole(row[1], 1, Catalog.GATES.size()) and _key(row[2])
		"special":
			return row.size() == 5 and row[1] is String and row[1] in Catalog.IDS \
				and row[2] is String and Catalog.FACTORS[row[1]].has(row[2]) \
				and Ledger.whole(row[3], 1, Catalog.STEPS.size()) and _key(row[4])
		"title":
			return row.size() == 3 and row[1] is String and row[1] in Catalog.IDS \
				and row[2] is String and (row[2] == "" or row[2] in Catalog.IDS)
	return false

static func body(row: Array) -> Dictionary:
	match row[0]:
		"p", "w":
			return {"action": "practice", "event": row[1], "ref": row[2]}
		"trial":
			if row[2] == "mixed":
				return {"action": "trial", "career": row[2], "refs": row[3].duplicate()}
			return {"action": "trial", "career": row[2], "ref": row[3][0]}
		"general":
			return {"action": "general"}
		"special":
			return {"action": "special", "career": row[1], "effect": row[2]}
		"title":
			return {"action": "title", "career": row[1]}
	return {}

static func _pending(state: Dictionary) -> bool:
	var pending: Variant = state.pending
	if not pending is Dictionary or pending.is_empty():
		return pending is Dictionary
	if state.head.is_empty() or not Ledger.exact(pending, ["order", "expected"]) or not _digest(pending.expected):
		return false
	var order: Variant = pending.order
	if not order is Dictionary or not order.get("operation_id") is String or not Yard.valid_key(order.operation_id):
		return false
	if not Ledger.whole(order.get("version"), 0, Wire.LIMIT - 1) or order.version != state.head.version:
		return false
	var action: Dictionary = order.duplicate()
	action.erase("operation_id")
	action.erase("version")
	if not action.get("action") is String:
		return false
	if action.action == "lesson":
		if not Ledger.exact(action, ["action", "events"]) or not action.events is Array or action.events.size() not in range(1, Wire.BATCH + 1):
			return false
	elif action.action == "issue":
		if action.size() != 1:
			return false
	else:
		return not state.rows.is_empty() and action == body(state.rows[0])
	return Wire.Lessons.permits(state.head, action) or Wire.Lessons.permits(state.head, action, true)

# Called only on a validated journal. Never convert a saved lesson into an
# accepted fact or rewrite its operation ID merely because the graph changed.
static func obsolete(state: Dictionary) -> bool:
	var order: Dictionary = state.pending.get("order", {})
	return order.get("action") in ["issue", "lesson"] and not Wire.Lessons.permits(state.head, order)

static func valid_rows(rows: Variant) -> bool:
	if not rows is Array or rows.size() > MAX_ROWS:
		return false
	var rules := Catalog.rules()
	var seen := {}
	var keys := {}
	var prior := {}
	var titles := 0
	for row: Variant in rows:
		if not _row(row, rules):
			return false
		if row[0] in ["p", "w", "held"]:
			if seen.has(row[2]):
				return false
			seen[row[2]] = true
		elif row[0] == "title":
			titles += 1
			if titles > 2:
				return false
		else:
			var kind: String = row[1] if row[0] == "special" else row[0]
			var count: int = row[3] if row[0] == "special" else row[1]
			if prior.get(kind, 0) >= count:
				return false
			prior[kind] = count
			if row[0] != "trial" and row[-1] != "":
				if keys.has(row[-1]):
					return false
				keys[row[-1]] = true
	return true

static func restore(raw: Variant, owner: String) -> Dictionary:
	if raw is Dictionary and raw.is_empty():
		return fresh(owner)
	var state := Wire.normalized(raw, MAX_BYTES, true)
	if not Ledger.exact(state, FIELDS) or not Ledger.whole(state.schema, SCHEMA, SCHEMA):
		return {}
	if not state.owner is String or state.owner != owner or not state.epoch is String or state.epoch != Wire.EPOCH:
		return {}
	if not _digest(state.check) or not _head(state.head, owner) or not valid_rows(state.rows) or not _pending(state):
		return {}
	var expected: String = state.check
	seal(state)
	return state if expected == state.check else {}

static func _proof(book: Ledger, proof: Variant, rules: Dictionary, wand: bool) -> bool:
	return book.proof_error(proof, rules, wand).is_empty() and Wire.source(proof.key, proof.source) \
		and book.seen.get(Ledger.token(proof.source)) == proof.key

static func coalesce_general(state: Dictionary) -> void:
	# A different session may already have reached the next rank. Supersede a
	# stale, unsubmitted target only after explicit approval of that full rank.
	var rank: int = state.head.get("rank", -1)
	if rank < 2 or state.pending.get("order", {}).get("action") == "general":
		return
	var approved := false
	for i: int in range(state.rows.size() - 1, -1, -1):
		var row: Array = state.rows[i]
		if row[0] == "general":
			if row[1] == rank:
				approved = true
			elif approved and row[1] < rank:
				state.rows.remove_at(i)

# Only existing personal acts may enter the queue. World refs require observe_manifest.
static func append(state: Dictionary, career: Career, wand: bool, raw: Dictionary, op: String) -> bool:
	var action := Wire.normalized(raw, 16384, true)
	if not action.get("owner") is String or action.owner != state.owner or not action.get("kind") is String:
		return false
	if not _key(op) or (op != "" and action.kind not in ["general", "effect"]):
		return false
	var book := Ledger.new()
	var rules := Catalog.rules()
	if not book.read(career.snapshot(), state.owner, rules):
		return false
	var rows: Array = state.rows
	match action.kind:
		"practice", "batch":
			var single: bool = action.kind == "practice"
			if not Ledger.exact(action, ["owner", "kind", "proof" if single else "proofs"]):
				return false
			var proofs: Variant = [action.proof] if single else action.proofs
			if not proofs is Array or proofs.is_empty() or proofs.size() > Career.MAX_BATCH:
				return false
			for proof: Variant in proofs:
				if not _proof(book, proof, rules, wand) or proof.key in [Catalog.DELIVERY, Catalog.VOYAGE]:
					return false
				rows.append(["p", proof.key, proof.source])
		"trial":
			if not Ledger.exact(action, ["owner", "kind", "path", "proofs", "target"]) or not action.proofs is Array:
				return false
			if career.rank <= 0 or not Ledger.whole(action.target, career.rank, career.rank) or not action.path is String:
				return false
			var refs := []
			for proof: Variant in action.proofs:
				if not _proof(book, proof, rules, wand):
					return false
				refs.append(proof.source)
			if book.data.trials[-1] != {"career": action.path, "refs": refs}:
				return false
			rows.append(["trial", career.rank, action.path, refs])
		"general":
			if not Ledger.exact(action, ["owner", "kind", "target"]) or career.rank <= 0 or career.rank != career.applied:
				return false
			if not Ledger.whole(action.target, career.rank, career.rank):
				return false
			rows.append(["general", career.rank, op])
			coalesce_general(state)
		"effect":
			if not Ledger.exact(action, ["owner", "kind", "id", "effect"]) or not action.id is String or not action.effect is String:
				return false
			var chosen: Array = book.data.effects.get(action.id, [])
			if chosen.is_empty() or chosen[-1] != action.effect:
				return false
			rows.append(["special", action.id, action.effect, chosen.size(), op])
		"title":
			if not Ledger.exact(action, ["owner", "kind", "id"]) or not action.id is String or action.id != book.data.title:
				return false
			var previous: String = state.head.get("title", "")
			var sending: bool = state.pending.get("order", {}).get("action") == "title"
			# Never edit a submitted command. Coalesce only unsubmitted choices.
			for i: int in range(rows.size() - 1, -1, -1):
				if rows[i][0] == "title":
					if sending and i == 0:
						previous = rows[i][1]
					else:
						rows.remove_at(i)
			rows.append(["title", action.id, previous])
		_:
			return false
	return valid_rows(rows)
