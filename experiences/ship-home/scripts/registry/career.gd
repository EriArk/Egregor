# SPDX-License-Identifier: GPL-3.0-or-later
extends RefCounted
## Per-captain career and procedure proposals. No node, wallet, SDK or file IO.
## Persist proposal.next with the action's other effects before publishing it.

const Catalog = preload("catalog.gd")
const Ledger = preload("ledger.gd")
const Names = preload("names.gd")
const MAX_BATCH := 64
var _book: Ledger = Ledger.new()
var _rules: Dictionary = Catalog.rules()

var rank: int:
	get:
		return int(_book.data.get("rank", -1))
var applied: int:
	get:
		return int(_book.data.get("applied", 0))
var owner: String:
	get:
		return str(_book.data.get("owner", ""))
var stabilized: bool:
	get:
		return bool(_book.data.get("stabilized", false))

static func rules() -> Dictionary:
	return Catalog.rules()

func reset(player: String, graduated: bool = false) -> void:
	_book = Ledger.new()
	if Ledger.valid_owner(player):
		_book.start(player, graduated)

func snapshot() -> Dictionary:
	return _book.snapshot()

func restore(data: Variant, player: String) -> bool:
	var loaded := Ledger.new()
	if not loaded.read(data, player, _rules):
		return false
	_book = loaded
	return true

# This shortcut is for the working copy of the verified graduation transaction.
# The course, including initial stabilization, must have been accepted upstream.
func graduate() -> bool:
	if owner.is_empty() or rank != -1:
		return false
	_book.data.stabilized = true
	_book.data.rank = 0
	return true

func score(id: String) -> int:
	return int(_book.data.points.get(id, 0)) if not owner.is_empty() else 0

func stage(id: String) -> int:
	return Catalog.level(score(id))

func available(id: String) -> int:
	return int(_book.data.rights.get(id, 0)) if not owner.is_empty() else 0

func has(id: String, effect: String) -> bool:
	return not owner.is_empty() and effect in _book.data.effects.get(id, [])

func modifier(id: String, effect: String) -> float:
	if not has(id, effect):
		return 1.0
	return float(Catalog.FACTORS[id][effect]) / 100.0

func adjust(id: String, effect: String, base: float) -> float:
	return base * modifier(id, effect)

func power() -> Dictionary:
	return Catalog.body(applied)

func trust(client: String) -> int:
	if owner.is_empty() or not _book.data.clients.has(client):
		return 0
	return int(_book.data.clients[client][1])

func can_lead(id: String, job: String) -> bool:
	if rank < 0 or not _rules.trials.has(id) or job not in _rules.trials[id]:
		return false
	var required: int = _rules.responsibility[job]
	return required >= 0 and stage(id) >= required

func permits(privilege: String) -> bool:
	for i: int in range(rank + 1):
		if privilege in Catalog.RANK_JOBS[i]:
			return true
	return false

func summary() -> Dictionary:
	if owner.is_empty():
		return {}
	var result := {"major": _book.major_keys()}
	for key: String in ["rank", "applied", "title", "points", "effects", "trials", "last"]:
		result[key] = _book.data[key]
	return result.duplicate(true)

func qualification() -> Dictionary:
	if owner.is_empty():
		return {}
	var index := maxi(0, rank)
	var total := Catalog.gate_score(_book.data.points)
	var majors := _book.major_keys()
	var promote := rank >= 0 and rank < Catalog.GATES.size()
	var general := []
	for level: int in range(applied + 1, rank + 1):
		general.append(level)
	return {
		"rank": rank, "target": rank + 1 if promote else -1, "general": general,
		"score": total, "gate": Catalog.GATES[index] if promote else 0,
		"major": majors, "required": Catalog.MAJORS[index] if promote else 0,
		"reason": _book.gate_error()
	}

# Six most recent results, newest first, excluding those already presented.
func trial_sources(id: String) -> Array:
	if owner.is_empty() or not _book.data.last.has(id):
		return []
	var refs: Array = _book.data.prior[id].duplicate()
	refs.append(_book.data.last[id].ref)
	refs.reverse()
	var options := []
	for source: String in refs:
		if not _book.used.has(Ledger.token(source)):
			options.append(source)
	return options

# Each previous act can support a different practical demonstration. The stand
# chooses the variant and verifies performance before committing a trial.
func trial_options(id: String) -> Array:
	var options := []
	for source: String in trial_sources(id):
		var key: String = _book.seen[Ledger.token(source)]
		options.append({
			"source": source, "key": key, "name": event_name(key),
			"major": _rules.evidence[key].major
		})
	return options

# Given no refs, offer the latest unused result per selected discipline.
# Existing acts only. The caller checks the physical stand and the choice.
func trial_action(path: String, refs: Array = []) -> Dictionary:
	if owner.is_empty() or (path != "mixed" and not _rules.trials.has(path)):
		return {}
	var sources := refs.duplicate()
	var count := Catalog.MIXED if path == "mixed" else 1
	if sources.is_empty():
		for id: String in Catalog.IDS:
			if (path != "mixed" and path != id) or not _book.data.last.has(id):
				continue
			var options := trial_sources(id)
			if not options.is_empty():
				sources.append(options[0])
				if sources.size() == count:
					break
	if sources.size() != count:
		return {}
	var proofs := []
	for source: Variant in sources:
		if not Ledger.valid_id(source):
			return {}
		var key: String = _book.seen.get(Ledger.token(source), "")
		if key.is_empty():
			return {}
		proofs.append({"key": key, "source": source, "owner": owner, "contribution": true})
	return {"kind": "trial", "owner": owner, "path": path, "target": rank + 1, "proofs": proofs}

# No change until the caller saves and restores next. A declined or stale
# confirmation never returns a candidate. Check the external version as well.
func preview(action: Dictionary, wand: bool = false) -> Dictionary:
	return _preview(_book, _rules, action, wand)

func decide(action: Dictionary, confirmed: bool, base: String, wand: bool = false) -> Dictionary:
	if not confirmed:
		return _failure("declined")
	if owner.is_empty() or base.get_slice("/", 0) != _book.fingerprint():
		return _failure("stale")
	var result := preview(action, wand)
	if result.ok and result.base != base:
		return _failure("stale")
	return result

static func propose(data: Variant, player: String, action: Dictionary, wand: bool = false) -> Dictionary:
	var book := Ledger.new()
	var table := rules()
	if not book.read(data, player, table):
		return _failure("snapshot")
	return _preview(book, table, action, wand)

static func _failure(reason: String) -> Dictionary:
	return {"ok": false, "reason": reason}

static func _preview(book: Ledger, table: Dictionary, action: Dictionary, wand: bool) -> Dictionary:
	if book.data.is_empty() or not action.get("owner") is String or action.owner != book.data.owner:
		return _failure("owner")
	if not action.get("kind") is String:
		return _failure("action")
	var draft := Ledger.new()
	draft.copy_from(book)
	var result := {"ok": true}
	var error := _apply(draft, table, action, wand, result)
	if not error.is_empty():
		return _failure(error)
	var pending := draft.snapshot()
	if JSON.stringify(pending).to_utf8_buffer().size() > Ledger.MAX_BYTES:
		return _failure("capacity")
	result.base = book.fingerprint() + "/" + str(pending.check)
	result.next = pending
	return result

static func _apply(book: Ledger, table: Dictionary, action: Dictionary, wand: bool, result: Dictionary) -> String:
	var data: Dictionary = book.data
	match action.kind:
		"stabilize", "graduate":
			if not Ledger.exact(action, ["owner", "kind"]):
				return "action"
			if data.rank >= 0 or (action.kind == "stabilize" and data.stabilized):
				return "duplicate"
			data.stabilized = true
			if action.kind == "graduate":
				data.rank = 0
		"practice", "batch":
			return _practice(book, table, action, wand, result)
		"trial":
			return _trial(book, table, action, wand)
		"general":
			if not Ledger.exact(action, ["owner", "kind", "target"]):
				return "action"
			if not Ledger.whole(action.target, data.applied + 1, data.rank):
				return "rank"
			result.before = Catalog.body(data.applied)
			result.procedures = range(data.applied + 1, int(action.target) + 1)
			data.applied = int(action.target)
			result.after = Catalog.body(data.applied)
			result.cost = 0
		"effect":
			if not Ledger.exact(action, ["owner", "kind", "id", "effect"]):
				return "action"
			if not Ledger.valid_id(action.id) or not Ledger.valid_id(action.effect):
				return "effect"
			var error := book.choose(action.id, action.effect, table)
			if not error.is_empty():
				return error
			result.before = 1.0
			result.after = float(table.factors[action.id][action.effect]) / 100.0
			result.cost = 0
		"title":
			if not Ledger.exact(action, ["owner", "kind", "id"]) or not Ledger.valid_id(action.id):
				return "action"
			if not data.points.has(action.id):
				return "path"
			if data.title == action.id:
				return "duplicate"
			data.title = action.id
		"contract":
			if not Ledger.exact(action, ["owner", "kind", "client", "serial", "outcome"]):
				return "action"
			if not Ledger.valid_id(action.client, 48) or not Ledger.valid_id(action.outcome):
				return "contract"
			if not Ledger.whole(action.serial, 1, Ledger.MAX_SERIAL):
				return "contract"
			return book.contract(action.client, int(action.serial), action.outcome)
		_:
			return "action"
	return ""

static func _practice(book: Ledger, table: Dictionary, action: Dictionary, wand: bool, result: Dictionary) -> String:
	var proofs: Array
	if action.kind == "practice":
		if not Ledger.exact(action, ["owner", "kind", "proof"]):
			return "action"
		proofs = [action.proof]
	else:
		if not Ledger.exact(action, ["owner", "kind", "proofs"]) or not action.proofs is Array:
			return "action"
		proofs = action.proofs
	if proofs.is_empty() or proofs.size() > MAX_BATCH:
		return "batch"
	result.changes = []
	for proof: Variant in proofs:
		var error := book.proof_error(proof, table, wand)
		if not error.is_empty():
			return error
		var id: String = table.evidence[proof.key].career
		var old: int = book.data.points.get(id, 0)
		error = book.record_proof(proof.key, proof.source, table)
		if not error.is_empty():
			return error
		var points: int = book.data.points[id]
		result.changes.append({
			"id": id, "key": proof.key, "points": points - old, "score": points,
			"earned": Catalog.level(points) - Catalog.level(old)
		})
	return ""

static func _trial(book: Ledger, table: Dictionary, action: Dictionary, wand: bool) -> String:
	if not Ledger.exact(action, ["owner", "kind", "target", "path", "proofs"]):
		return "action"
	var next: int = book.data.rank + 1
	if not Ledger.whole(action.target, next, next):
		return "rank"
	if not Ledger.valid_id(action.path) or not action.proofs is Array:
		return "proof"
	if action.proofs.size() != (Catalog.MIXED if action.path == "mixed" else 1):
		return "proof"
	var refs := []
	for proof: Variant in action.proofs:
		var error := book.proof_error(proof, table, wand)
		if not error.is_empty():
			return error
		if book.seen.get(Ledger.token(proof.source), "") != proof.key:
			return "unrecorded"
		refs.append(proof.source)
	return book.certify(action.path, refs, table)

# Presentation is opt-in. Reading rules, restoring and applying acts never
# consults the language service or stores display text.
static func rank_letter(value: int) -> String:
	return Catalog.LETTERS[value] if value >= 0 and value < Catalog.LETTERS.size() else ""

static func rank_title(value: int) -> String:
	if value < -1 or value >= Catalog.LETTERS.size():
		return ""
	return Names.local(Names.RANK_NAMES[value + 1])

static func career_name(id: String) -> String:
	return Names.local(Names.CAREERS.get(id, ""))

static func stage_title(id: String, level: int) -> String:
	if not Names.TITLES.has(id) or level < 0 or level > Catalog.STEPS.size():
		return ""
	return Names.local(Names.TITLES[id][level])

static func effect_name(id: String, effect: String) -> String:
	if not Catalog.FACTORS.has(id) or not Catalog.FACTORS[id].has(effect):
		return ""
	return Names.local(Names.EFFECTS.get(effect, ""))

static func event_name(key: String) -> String:
	return Names.local(Names.EVENTS.get(key, ""))

static func trial_name(path: String) -> String:
	return Names.local(Names.TRIALS.get(path, ""))

static func reason_text(reason: String) -> String:
	return Names.local(Names.REASONS.get(reason, ""))

static func privilege_name(privilege: String) -> String:
	return Names.local(Names.PRIVILEGES.get(privilege, ""))

func profile(id: String) -> Dictionary:
	if owner.is_empty() or not _rules.jobs.has(id):
		return {}
	var level := stage(id)
	var marks: Array = _book.milestones.get(id, [])
	var last: Dictionary = _book.data.last.get(id, {})
	var choices := []
	for effect: String in _rules.effects[id]:
		choices.append({
			"effect": effect, "name": effect_name(id, effect), "applied": has(id, effect),
			"factor": float(Catalog.FACTORS[id][effect]) / 100.0,
			"available": rank >= 0 and available(id) > 0 and not has(id, effect)
		})
	var results := []
	for key: String in _rules.trials[id]:
		var spec: Dictionary = _rules.evidence[key]
		results.append({
			"key": key, "name": event_name(key), "points": spec.points, "major": spec.major,
			"repeat": spec.repeat, "recorded": _book.known.has(key), "lead": can_lead(id, key)
		})
	return {
		"id": id, "name": career_name(id), "score": score(id), "stage": level,
		"title": stage_title(id, level), "selected": _book.data.title == id,
		"milestones": marks.duplicate(), "last": last.duplicate(), "available": available(id),
		"next": Catalog.STEPS[level] if level < Catalog.STEPS.size() else -1,
		"next_title": stage_title(id, level + 1), "job": _rules.jobs[id][level],
		"next_job": _rules.jobs[id][level + 1] if level < Catalog.STEPS.size() else "",
		"effects": choices, "results": results, "trial": trial_name(id), "options": trial_options(id)
	}
