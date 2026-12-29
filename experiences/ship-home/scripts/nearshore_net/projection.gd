# SPDX-License-Identifier: GPL-3.0-or-later
extends RefCounted
## Reconcile a verified server head with the most recent local drafts, never
## the copies from request time. No starter grants, charges or profile writes.
const Wire = preload("protocol.gd")
const Catalog = Wire.Catalog
const Ledger = Wire.Ledger
const Course = Wire.Course
const Career = preload("../registry/career.gd")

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
	return {"seen": draft.seen}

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
		waiting: Dictionary, refs: Dictionary, rules: Dictionary) -> bool:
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

static func merge(course: Course, career: Career, data: Dictionary, rows: Array) -> Dictionary:
	var owner: String = data.player_id
	var before := course.snapshot()
	var next := Course.new()
	if not next.restore(before, owner) or career.owner != owner:
		return {"problem": "identity_changed"}
	var events: Array = before.events.duplicate()
	for event: String in data.lessons:
		if event not in events:
			events.append(event)
	if not next.restore_summary({"owner": owner, "events": events, "graduated": data.issued or course.graduated}, owner):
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
	if not _join_acts(local, data, history, seen, waiting, _refs(local, data, history, rows), rules):
		return {"problem": "practice_source_conflict"}
	var reg: Dictionary = data.registry
	if not Wire.prefix(local.trials, reg.trials) and not Wire.prefix(reg.trials, local.trials):
		return {"problem": "trial_conflict"}
	if reg.rank > local.rank:
		local.rank = reg.rank
		local.trials = reg.trials.duplicate(true)
	local.stabilized = local.stabilized or next.completed("stabilize")
	local.applied = maxi(local.applied, reg.applied)
	var covers: bool = data.stage == Wire.stage(events, next.graduated) and reg.applied == local.applied
	for id: String in local.points:
		var choices: Array = local.effects.get(id, [])
		var confirmed: Array = reg.effects.get(id, [])
		if Wire.prefix(choices, confirmed):
			if not confirmed.is_empty():
				local.effects[id] = confirmed.duplicate()
		elif Wire.prefix(confirmed, choices):
			covers = false
		else:
			return {"problem": "effect_conflict"}
		local.rights[id] = int(local.stages[id]) - local.effects.get(id, []).size()
	# A slow response cannot select a different title over a later local choice.
	if title == "" and reg.title != "":
		local.title = reg.title
	var restored := Career.new()
	if not restored.restore(_checked(local), owner) or (restored.rank >= 0) != next.graduated:
		return {"problem": "career_conflict"}
	if restored.score(Catalog.MAGIC) > 0 and not next.has_wand():
		return {"problem": "wand_required"}
	return {
		"course": next.snapshot() if next.summary() != course.summary() else {},
		"career": local if old_check != local.check else {},
		"import_keel": covers, "seen": seen
	}
