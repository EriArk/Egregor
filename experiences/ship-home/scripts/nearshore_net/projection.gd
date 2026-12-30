# SPDX-License-Identifier: GPL-3.0-or-later
extends RefCounted
## Reconcile a verified server head with the most recent local drafts, never
## the copies from request time. No starter grants, charges or profile writes.
const Wire = preload("protocol.gd")
const Catalog = Wire.Catalog
const Ledger = Wire.Ledger
const Course = Wire.Course
const Career = preload("../registry/career.gd")
const Overlap = preload("overlap.gd")

static func _checked(data: Dictionary) -> Dictionary:
	data.erase("check")
	data.check = JSON.stringify(data, "", true).sha256_text()
	return data

# The API now supplies the bounded slot stream and up to five prior references
# per profession. Rebuild the same Ledger as Career without inventing a result.
static func _audit(data: Dictionary, rules: Dictionary) -> Dictionary:
	var reg: Dictionary = data.registry
	var draft := Ledger.new()
	draft.start(data.player_id, data.issued)
	var value: Dictionary = draft.data.duplicate()
	for key: String in ["rank", "applied", "title", "points", "trials", "effects", "last"]:
		value[key] = reg[key]
	value.stages = data.stages
	value.rights = data.rights
	value.acts = data.history.acts
	value.prior = data.history.prior
	if not draft.read(_checked(value), data.player_id, rules) or draft.major_keys() != reg.major:
		return {}
	var verified := {}
	for key: String in draft.seen.values():
		if key in [Catalog.DELIVERY, Catalog.VOYAGE]:
			var id: String = rules.evidence[key].career
			verified[id] = mini(Catalog.STEPS[-1], int(verified.get(id, 0)) + int(rules.evidence[key].points))
	if verified != data.verified:
		return {}
	for id: String in value.prior:
		for ref: String in value.prior[id]:
			if not Wire.source(draft.seen[Ledger.token(ref)], ref):
				return {}
	var minimum: int = ceili(data.lessons.size() / float(Wire.BATCH)) + int(data.issued) + draft.seen.size() + reg.trials.size()
	minimum += int(reg.title != "") + int(reg.applied > 0)
	for list: Array in reg.effects.values():
		minimum += list.size()
	if data.version < minimum:
		return {}
	return {"seen": draft.seen.duplicate(), "draft": draft}

static func _refs(local: Dictionary, data: Dictionary, history: Dictionary, rows: Array) -> Dictionary:
	var refs := {}
	for source: Dictionary in [local.last, data.registry.last]:
		for last: Dictionary in source.values():
			refs[Ledger.token(last.ref)] = last.ref
	for source: Dictionary in [local.prior, history.prior]:
		for values: Array in source.values():
			for ref: String in values:
				refs[Ledger.token(ref)] = ref
	for row: Array in rows:
		if row[0] in ["p", "w", "held"]:
			refs[Ledger.token(row[2])] = row[2]
	return refs

static func _join_acts(local: Dictionary, remote: Dictionary, history: Dictionary, seen: Dictionary,
		waiting: Dictionary, refs: Dictionary, rules: Dictionary, capped: Dictionary) -> bool:
	for id: String in history.acts:
		var incoming: String = history.acts[id]
		var existing: String = local.acts.get(id, "")
		if existing.begins_with(incoming):
			continue
		var score: int = remote.registry.points[id]
		var combined := incoming
		for start: int in range(0, existing.length(), Ledger.STRIDE):
			var token := existing.substr(start + 1, Ledger.TOKEN)
			var key: String = rules.trials[id][existing.unicode_at(start) - 48]
			if seen.has(token):
				if seen[token] != key:
					return false
			else:
				# A new remote result may precede a local one still in flight.
				# No confirmed mark may disappear or move to another career.
				if waiting.get(token) != key:
					return false
				if capped.get(refs.get(token, "")) == key:
					continue
				combined += existing.substr(start, Ledger.STRIDE)
				score = mini(Catalog.STEPS[-1], score + int(rules.evidence[key].points))
		if score < local.points.get(id, 0):
			return false
		var recent := []
		var first := maxi(0, combined.length() - Catalog.GATES.size() * Ledger.STRIDE)
		for start: int in range(first, combined.length(), Ledger.STRIDE):
			var token := combined.substr(start + 1, Ledger.TOKEN)
			if not refs.has(token):
				return false
			recent.append(refs[token])
		var slot := combined.unicode_at(combined.length() - Ledger.STRIDE) - 48
		local.acts[id] = combined
		local.points[id] = score
		local.stages[id] = Catalog.level(score)
		local.last[id] = {"event": rules.trials[id][slot], "ref": recent.pop_back()}
		local.prior[id] = recent
	return true

# Keep the confirmed prefix. If its winner was also paid for later, swap
# the two effects within the existing paid slots. Never use a spare right.
static func _effects(local: Dictionary, reg: Dictionary, rows: Array, head: Dictionary) -> Dictionary:
	var displaced := []
	var replacements := []
	var covers := true
	for id: String in local.points:
		var choices: Array = local.effects.get(id, [])
		var confirmed: Array = reg.effects.get(id, [])
		var merged := choices.duplicate()
		for i: int in confirmed.size():
			if i >= choices.size():
				merged.append(confirmed[i])
				continue
			if merged[i] == confirmed[i]:
				continue
			var later := merged.find(confirmed[i], i + 1)
			if later >= 0:
				merged[later] = merged[i]
			merged[i] = confirmed[i]
		# Validate every changed slot against its original draft, including
		# the far end of a chain of swaps. Only covered rows can be retired.
		for i: int in choices.size():
			if choices[i] == merged[i]:
				continue
			if i < head.get("choices", {}).get(id, 0):
				return {"problem": "effect_conflict"}
			var found := false
			for row: Array in rows:
				if row[0] == "special" and row[1] == id and row[3] == i + 1 and row[2] == choices[i]:
					replacements.append({"row": row, "effect": merged[i]})
					if i < confirmed.size():
						displaced.append(row)
					found = true
					break
			if not found:
				return {"problem": "effect_conflict"}
		if choices.size() > confirmed.size():
			covers = false
		if not merged.is_empty():
			local.effects[id] = merged
		local.rights[id] = int(local.stages[id]) - merged.size()
	return {"displaced": displaced, "replacements": replacements, "covers": covers}

static func merge(course: Course, career: Career, data: Dictionary, rows: Array, head: Dictionary = {}) -> Dictionary:
	var owner: String = data.player_id
	var lessons := course.snapshot()
	if lessons.get("owner") != owner or career.owner != owner:
		return {"problem": "identity_changed"}
	# Validate the server history on its own. A local draft must neither
	# fill a hole in a reply nor acquire historical status from a set union.
	var receipts := Wire.Lessons.read(data.lessons, data.issued)
	if receipts.is_empty():
		return {"problem": "course_conflict"}
	var changed: bool = data.issued and not course.graduated
	lessons.graduated = data.issued or course.graduated
	# The local tray can be open when a different installation reports
	# the original, indivisible 84 delivery. Translate that independent
	# receipt only into the unfinished local tray, keeping its witnesses.
	# The remote head and any already delivered kit stay byte-for-byte intact.
	if course.recorded("allot") and not course.recorded("badge") \
			and receipts.prior.has("badge") and Course.Plan.legacy_delivery(receipts.ledger):
		for claim: String in Course.Plan.TRAY:
			if not course.recorded(claim):
				lessons.events.append(claim)
				lessons.remote.append(claim)
	for event: String in data.lessons:
		if not course.recorded(event):
			# Keep a whole 84 delivery whole. The head retains individual
			# acknowledgements while a new account catches up. Adding even
			# one to the old snapshot would turn it into a partial tray.
			if event in Course.Plan.TRAY and course.carried("badge") and course.completed(event):
				continue
			# An old signed save has both gates implicitly. While catching
			# up across a batch boundary, keep a lone confirmed gate in the
			# journal head until both can be stored in the signed snapshot.
			if course.completed(event) and event in Course.Plan.NEW_FACTS and not receipts.ledger.has_all(Course.Plan.NEW_FACTS):
				continue
			lessons.events.append(event)
			lessons.remote.append(event)
			changed = true
		if receipts.prior.has(event) and not course.carried(event):
			lessons.prior.append(event)
			changed = true
	var next := Course.new()
	if not next.restore(lessons, owner):
		return {"problem": "course_conflict"}
	var local := career.snapshot()
	var rules := Career.rules()
	var waiting := {}
	var title := ""
	for row: Array in rows:
		if row[0] == "p":
			waiting[Ledger.token(row[2])] = row[1]
		elif row[0] == "title":
			title = row[1]
	var history: Dictionary = data.history
	var audit := _audit(data, rules)
	if audit.is_empty():
		return {"problem": "invalid_history"}
	var seen: Dictionary = audit.seen
	var old_check: String = local.check
	var reg: Dictionary = data.registry
	if not Wire.prefix(local.trials, reg.trials) and not Wire.prefix(reg.trials, local.trials):
		return {"problem": "trial_conflict"}
	var resolution := Overlap.resolve(local, audit.draft, rows, waiting, rules)
	if resolution.has("problem"):
		return resolution
	var capped: Dictionary = resolution.get("capped", {})
	if not _join_acts(local, data, history, seen, waiting, _refs(local, data, history, rows), rules, capped):
		return {"problem": "practice_source_conflict"}
	if reg.rank > local.rank:
		local.rank = reg.rank
		local.trials = reg.trials.duplicate(true)
	local.stabilized = local.stabilized or next.completed("stabilize")
	local.applied = maxi(local.applied, reg.applied)
	var effects := _effects(local, reg, rows, head)
	if effects.has("problem"):
		return effects
	var covers: bool = effects.covers and data.stage == Wire.stage(lessons.events, next.graduated) and reg.applied == local.applied
	# A slow response cannot select a different title over a later local choice.
	if title == "" and reg.title != "":
		local.title = reg.title
	var restored := Career.new()
	if not restored.restore(_checked(local), owner) or (restored.rank >= 0) != next.graduated:
		return {"problem": "career_conflict"}
	if restored.score(Catalog.MAGIC) > 0 and not next.has_wand():
		return {"problem": "wand_required"}
	return {
		"course": next.snapshot() if changed else {},
		"career": local if old_check != local.check else {},
		"import_keel": covers or not effects.displaced.is_empty(), "displaced": effects.displaced,
		"replacements": effects.replacements, "seen": seen, "capped": capped
	}
