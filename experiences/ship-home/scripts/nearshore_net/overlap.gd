# SPDX-License-Identifier: GPL-3.0-or-later
extends RefCounted
## Resolve a race between an authenticated world fact and later, still
## unsubmitted local work. Never use manifest entries as evidence.
const Wire = preload("protocol.gd")
const Ledger = Wire.Ledger
const Catalog = Wire.Catalog


# Only a new, verified mark on a diverging stream can displace a personal
# draft. A reorder, a missing committed prefix or a different key is a
# conflict, even if both streams have the same saturated score.
static func _crossing(local: Dictionary, server: Ledger, waiting: Dictionary, rules: Dictionary) -> Dictionary:
	var fields := {}
	for event: String in [Catalog.VOYAGE, Catalog.DELIVERY]:
		var id: String = rules.evidence[event].career
		var before: String = local.acts.get(id, "")
		var after: String = server.data.acts.get(id, "")
		if before.begins_with(after) or after.begins_with(before):
			continue
		var prefix := 0
		while prefix < mini(before.length(), after.length()) \
				and before.substr(prefix, Ledger.STRIDE) == after.substr(prefix, Ledger.STRIDE):
			prefix += Ledger.STRIDE
		for offset: int in range(prefix, before.length(), Ledger.STRIDE):
			var mark := before.substr(offset + 1, Ledger.TOKEN)
			var key: String = rules.trials[id][before.unicode_at(offset) - 48]
			if waiting.get(mark) != key:
				return {"problem": "practice_source_conflict"}
		for offset: int in range(prefix, after.length(), Ledger.STRIDE):
			if server.seen[after.substr(offset + 1, Ledger.TOKEN)] == event:
				fields[id] = true
				break
	return {"fields": fields}


# Replay in durable order on the discarded, audited server ledger. In
# particular, a trial can spend the preceding receipt and make the next
# ordinary fact admissible. No predicted token enters the server seen set.
static func resolve(local: Dictionary, server: Ledger, rows: Array, waiting: Dictionary, rules: Dictionary) -> Dictionary:
	if waiting.is_empty() or server.data.rank < 0:
		return {}
	var crossed := _crossing(local, server, waiting, rules)
	if crossed.has("problem") or crossed.fields.is_empty():
		return crossed if crossed.has("problem") else {}
	var presented := {}
	for i in range(server.data.trials.size(), local.trials.size()):
		for ref: String in local.trials[i].refs:
			presented[ref] = true
	var capped := {}
	for row: Array in rows:
		if row[0] == "trial" and row[1] > server.data.rank:
			if row[1] != server.data.rank + 1 or row[1] > local.trials.size() \
					or local.trials[row[1] - 1] != {"career": row[2], "refs": row[3]} \
					or not server.certify(row[2], row[3], rules).is_empty():
				return {"problem": "trial_conflict"}
		if row[0] != "p":
			continue
		var mark := Ledger.token(row[2])
		if server.seen.has(mark):
			if server.seen[mark] != row[1]:
				return {"problem": "practice_source_conflict"}
			continue
		var spec: Dictionary = rules.evidence[row[1]]
		# Only a specimen already used by this pilot in this very stream
		# can need the bounded exception. Never forward this as a wire flag.
		var selected: bool = crossed.fields.has(spec.career) and presented.has(row[2])
		var problem := server.record_proof(row[1], row[2], rules, selected)
		if problem == "":
			continue
		if problem != "complete" or not crossed.fields.has(spec.career) or presented.has(row[2]) \
				or server.data.points.get(spec.career) != Catalog.STEPS[-1] \
				or (spec.major and not server.known.has(row[1])):
			return {"problem": "career_conflict"}
		# Exactly the result Receipts._filter would have obtained had the
		# world reply been visible at the time. This is NOT a server ACK.
		capped[row[2]] = row[1]
	# Every local choice used above needs its own durable trial, with the
	# same rank and references. Do not publish an orphaned reserved proof.
	if server.data.rank < local.rank:
		return {"problem": "trial_conflict"}
	return {"capped": capped}
