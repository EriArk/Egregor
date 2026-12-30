# SPDX-License-Identifier: GPL-3.0-or-later
extends RefCounted
## Personal course ledger. The authenticated caller witnesses physical results
## and commits this snapshot together with the actual kit, hull and pilot card.
## No scene, clock, file I/O, grant, network authority or input handling here.
const Plan = preload("syllabus.gd")
const Intake = preload("intake.gd")
const Guide = preload("guide.gd")
const Voices = preload("voices.gd")
const SCHEMA = 2

# Optional presentation only. Never part of proof, import or the course rules.
var describe_field := Callable()
var _owner: String = ""
# The journal retains older paid or out-of-order results. Only the reachable
# prefix may drive tools, entry, navigation and graduation.
var _ledger: Dictionary = {}
var _prior: Dictionary = {}
var _done: Dictionary = {}
var _met: Dictionary = {}
var _examined: Dictionary = {}
var _proofs: Dictionary = {}
var _issued: bool = false
var graduated: bool:
	get:
		return _issued


static func rules() -> Dictionary:
	var result: Dictionary = {
		"required": [], "magic": [], "optional": [], "any_of": [], "requires": {},
		"requires_any": Plan.REQUIRES_ANY.duplicate(true),
		"yard": Plan.YARD.duplicate(), "wand": Plan.WAND,
	}
	for goal: String in Plan.GOALS:
		var row: Dictionary = Plan.GOALS[goal]
		if row.get("either", false):
			result.any_of.append(row.facts.duplicate())
	for id: String in Plan.STEPS:
		var group := Plan.group(id)
		if group != "choice":
			result[group].append(id)
		result.requires[id] = Plan.STEPS[id].needs.duplicate()
	return result


static func _valid_owner(owner: String) -> bool:
	if owner.is_empty() or owner.length() > 128 or owner.strip_edges() != owner:
		return false
	if owner.to_lower() in ["guest", "player-"]:
		return false
	for i: int in owner.length():
		var code: int = owner.unicode_at(i)
		if code <= 32 or code == 127:
			return false
	return true


func reset(owner: String) -> void:
	if not _valid_owner(owner):
		return
	_owner = owner
	_ledger = {}
	_prior = {}
	_done = {}
	_met = {}
	_examined = {}
	_proofs = {}
	_issued = false


func serial() -> String:
	if _owner.is_empty():
		return ""
	var player: String = _owner.to_lower().trim_prefix("player-")
	return "WF-" + ("nearshore/wayfarer/1/" + player).sha256_text().left(12).to_upper()


func completed(event: String) -> bool:
	return _done.has(event)


func recorded(event: String) -> bool:
	return _ledger.has(event)


func carried(event: String) -> bool:
	return _prior.has(event)


func available(event: String) -> bool:
	return not _owner.is_empty() and Plan.STEPS.has(event) and _missing(event, _done, _issued).is_empty()


func has_wand() -> bool:
	return _issued and completed(Plan.WAND)


func ready_to_graduate() -> bool:
	return not _issued and not _owner.is_empty() and Plan.eligible(_done)


func graduate() -> bool:
	if not ready_to_graduate():
		return false
	_issued = true
	return true


static func _missing(event: String, done: Dictionary, issued: bool, proof: Variant = "") -> String:
	var needed := Plan.missing(event, done, issued)
	if not needed.is_empty():
		return needed
	if event == "handoff" and proof is String and proof == "sample_received" and not done.has("collect"):
		return "collect"
	return ""


# Reject unknown fields as well as implicit conversions (including StringName).
static func _shape(data: Variant, fields: Array) -> bool:
	if not data is Dictionary or data.size() != fields.size():
		return false
	for key: Variant in data:
		if not key is String or key not in fields:
			return false
	return true


static func _provenance(proof: String, prior: Dictionary) -> bool:
	if proof == "prior_tenancy":
		return prior.has_all(["badge","reach"])
	if proof == "prior_trial":
		return prior.has_all(["start","helm","match_hull"])
	return true


func _check(event: String, detail: Dictionary) -> String:
	if not Plan.STEPS.has(event):
		return "unknown"
	if _owner.is_empty() or not detail.get("actor") is String or detail.actor != _owner:
		return "actor"
	var fields: Array = ["actor", "place", "proof"]
	if Plan.needs_serial(event):
		if not detail.get("serial") is String or detail.serial != serial():
			return "serial"
		fields.append("serial")
	if not _shape(detail, fields):
		return "format"
	if not detail.place is String or not Plan.at(event, detail.place):
		return "place"
	if not _missing(event, _done, _issued, detail.proof).is_empty():
		return "requires"
	if not detail.proof is String or not Plan.accepts(event, detail.proof) or not _provenance(detail.proof,_prior):
		return "proof"
	return ""


# Preview and replay use the same checks. No replay grants a second receipt.
func feedback(event: String, detail: Dictionary = {}) -> Dictionary:
	var reason: String = _check(event, detail)
	var needed: String = _missing(event, _done, _issued, detail.proof) if reason == "requires" else ""
	var focus: String = needed if not needed.is_empty() else event
	# Walk to something the pilot can do now, even on an early visit.
	while Plan.STEPS.has(focus):
		var prior: String = _missing(focus, _done, _issued)
		if prior.is_empty():
			break
		focus = prior
	if focus == "graduate" and not ready_to_graduate():
		focus = _next("required")
	var page: Dictionary = lesson(focus)
	return {
		"ok": reason.is_empty(), "repeat": reason.is_empty() and completed(event),
		"reason": reason, "needed": needed, "focus": focus, "hint": Guide.correction(reason, page),
	}


func record(event: String, detail: Dictionary = {}) -> bool:
	if completed(event) or recorded(event) or not _check(event, detail).is_empty():
		return false
	_ledger[event] = true
	_done = Plan.active(_ledger, _issued)
	_proofs[event] = detail.proof
	return true


# Only proof witnessed here is available. A compact account summary cannot
# tell us which docking mode was used or which handoff was chosen.
func witnessed(event: String) -> String:
	return _proofs.get(event, "")


func meet(place: String, actor: String) -> bool:
	if actor != _owner or not completed("fall") or place not in Plan.ON_FOOT or _met.has(place):
		return false
	_met[place] = true
	return true


func met(place: String) -> bool:
	return _met.has(place)


# Looking at a specific object need not include a scan, pickup or handoff.
# Never infer such a visit from seeing a character or importing a lesson ID.
func inspect(item: String, place: String, actor: String) -> bool:
	if actor != _owner or not completed("fall") or _examined.has(item):
		return false
	if not Plan.OBJECTS.has(item) or Plan.OBJECTS[item] != place:
		return false
	_examined[item] = true
	return true


func examined(item: String) -> bool:
	return _examined.has(item)


func conversation(place: String, wearing := false, upgrading := false) -> Dictionary:
	if _owner.is_empty() or place not in Plan.ON_FOOT:
		return {}
	return Voices.read(place, met(place), _done, _examined, _issued, ready_to_graduate(), serial(), wearing, upgrading)


func chapter_done(chapter: String) -> bool:
	var found := false
	for goal: String in Plan.GOALS:
		if Plan.GOALS[goal].chapter == chapter:
			found = true
			if not Plan.achieved(goal, _done, _issued):
				return false
	return found


func progress() -> Dictionary:
	var done := 0
	var total := Plan.GOALS.size()
	var remaining := {}
	for goal: String in Plan.GOALS:
		if Plan.achieved(goal, _done, _issued):
			done += 1
		else:
			remaining[Plan.GOALS[goal].chapter] = true
	return {"done": done, "total": total, "remaining": total - done, "chapters_left": remaining.size()}


func lesson(event: String) -> Dictionary:
	if event != "graduate" and not Plan.STEPS.has(event):
		return {}
	var step: Dictionary = Plan.STEPS.get(event, {"chapter":"handover", "place":"yard", "proof":"signed"})
	var needed: String = _next("required") if event == "graduate" else _missing(event, _done, _issued)
	var number: String = serial() if event in ["clearance", "hull", "match_hull", "graduate"] else ""
	var result: Dictionary = Guide.page("badge" if event in Plan.TRAY else event, step, number)
	if event in Plan.TRAY:
		result.id = event
	var goal := Plan.goal_for(event)
	if not goal.is_empty():
		result.goal = goal
		result.chapter = Plan.GOALS[goal].chapter
		result.title = Guide.objective(goal)
		result.purpose = Guide.route(Guide.PURPOSE[goal])
		if goal == "guard" and not Plan.achieved(goal, _done, _issued):
			result.hint = Guide.route("Block, dodge or parry")
			result.explanation = Guide.route("Face the dummy and watch its swing.")
		var stop := _walk_to(event)
		if stop != step.place:
			result.place = stop
			result.landmark = Guide.text(Guide.LANDMARKS[stop])
	Intake.describe(result,self,_owner)
	if event == "scan" and not completed("scan") and completed("touchdown") and describe_field.is_valid():
		describe_field.call(result, get_instance_id())
	result.progress = progress()
	result.completed = _issued if event == "graduate" else completed(event)
	result.needed = needed
	return result


# Walking directions can lead to the next exercise while the proof still
# belongs to its actual witness (for instance Brin's yard at the lift).
static func _walk_to(event: String) -> String:
	match event:
		"equip": return "court"
		"match_hull": return "deck"
		"graduate": return "yard"
		_: return Plan.STEPS[event].place


# Pick the next playable action within a goal. A stowed weapon does not
# redirect a pilot to the workshop. Both training lanes provide free gear.
func _focus(goal: String, place := "") -> String:
	var row: Dictionary = Plan.GOALS[goal]
	for id: String in row.facts:
		if completed(id) or id in ["blade", "firearm"]:
			continue
		if not place.is_empty() and place != Plan.STEPS[id].place and place != _walk_to(id):
			continue
		if (id == "badge" and completed("stabilize")) or _missing(id, _done, _issued).is_empty() \
				or (id == "aim_hit" and available("firearm")) or (id == "strike" and available("blade")):
			return id
		if not row.get("either", false):
			break
	return ""


func _next(group: String, place: String = "") -> String:
	if group == "required":
		for goal: String in Plan.GOALS:
			if not Plan.achieved(goal, _done, _issued):
				return _focus(goal, place)
		return ""
	for id: String in Plan.STEPS:
		if id not in Plan.TRAY and Plan.group(id) == group and not completed(id) and _missing(id, _done, _issued).is_empty():
			return id
	return ""


# Stable rows for the log. Visiting a room or trying another defence
# cannot advance the counter past the one real outcome.
func itinerary() -> Array[Dictionary]:
	var rows: Array[Dictionary] = []
	if _owner.is_empty():
		return rows
	for goal: String in Plan.GOALS:
		var achieved := Plan.achieved(goal, _done, _issued)
		var id := _focus(goal) if not achieved else ""
		var available := not id.is_empty()
		if goal == "graduate":
			id = "graduate"
			available = ready_to_graduate()
		elif id.is_empty():
			id = Plan.GOALS[goal].facts[-1]
			if achieved and Plan.GOALS[goal].get("either", false):
				for fact: String in Plan.GOALS[goal].facts:
					if completed(fact):
						id = fact
						break
		var page := lesson(id)
		page["completed"] = achieved
		page["available"] = available
		rows.append(page)
	return rows


func current() -> Dictionary:
	if _owner.is_empty() or _issued:
		return {}
	var id: String = _next("required")
	return lesson("graduate" if id.is_empty() else id)


# A caller can prefer a live lesson on site without changing the itinerary.
func current_at(place: String) -> Dictionary:
	if _owner.is_empty() or _issued:
		return {}
	var id: String = _next("required", place)
	return current() if id.is_empty() else lesson(id)


func magic_step() -> Dictionary:
	if not _issued:
		return {}
	var id: String = _next("magic")
	if id.is_empty():
		for extra: String in ["effect", "weave"]:
			if not completed(extra):
				return lesson(extra)
		return {}
	return lesson(id)


func summary() -> Dictionary:
	if _owner.is_empty():
		return {}
	var events: Array = []
	for id: String in Plan.STEPS:
		if recorded(id):
			events.append(id)
	return {"owner": _owner, "events": events, "graduated": _issued}


func snapshot() -> Dictionary:
	if _owner.is_empty():
		return {}
	var data: Dictionary = summary()
	data["schema"] = SCHEMA
	data["prior"] = _prior.keys()
	data["met"] = _met.keys()
	data["examined"] = _examined.keys()
	data["proofs"] = _proofs.duplicate()
	# A server-only result has no local proof variant. Explicitly distinguish
	# that case from a lost entry in the local record.
	var remote: Array = []
	for id: String in data.events:
		if not _proofs.has(id):
			remote.append(id)
	data["remote"] = remote
	return data


# Validate the entire set before using it. The server may sort event IDs
# differently. No graph edge, graduation check or wand gate is skipped.
static func _read_events(data: Dictionary, owner: String, projection := false) -> Dictionary:
	if not _valid_owner(owner) or not data.owner is String or data.owner != owner:
		return {}
	if not data.graduated is bool or not data.events is Array or data.events.size() > Plan.STEPS.size():
		return {}
	var done: Dictionary = {}
	for id: Variant in data.events:
		if not id is String or not Plan.STEPS.has(id) or done.has(id):
			return {}
		done[id] = true
	var prior := {}
	if projection:
		prior = Plan.previous_set(done, data.graduated)
	elif data.schema == 1:
		prior = done.duplicate()
	else:
		if not data.prior is Array or data.prior.size() > done.size():
			return {}
		for id: Variant in data.prior:
			if not id is String or prior.has(id) or not done.has(id):
				return {}
			prior[id] = true
	if not Plan.valid_ledger(done, data.graduated, prior):
		return {}
	return {"done": done, "prior": prior}


# Only the verified account adapter supplies this projection. Refuse stale
# replies that would discard a local result, even during an interrupted sync.
func restore_summary(data: Variant, owner: String) -> bool:
	if not _shape(data, ["owner", "events", "graduated"]):
		return false
	var parsed: Dictionary = _read_events(data, owner, true)
	if parsed.is_empty() or (not _owner.is_empty() and _owner != owner):
		return false
	if (_issued and not data.graduated) or not parsed.done.has_all(_ledger.keys()):
		return false
	_owner = owner
	_ledger = parsed.done
	_prior = parsed.prior
	_issued = data.graduated
	_done = Plan.active(_ledger, _issued)
	return true


func restore(data: Variant, owner: String) -> bool:
	var fields := ["schema", "owner", "events", "graduated", "met", "examined", "proofs", "remote"]
	if data is Dictionary and typeof(data.get("schema")) in [TYPE_INT, TYPE_FLOAT] and data.schema == SCHEMA:
		fields.append("prior")
	if not _shape(data, fields):
		return false
	# JSON numbers come back as floats. Reject truncation, strings and flags.
	if typeof(data.schema) not in [TYPE_INT, TYPE_FLOAT] or (data.schema != 1 and data.schema != SCHEMA):
		return false
	var parsed: Dictionary = _read_events(data, owner)
	if parsed.is_empty() or (not _owner.is_empty() and _owner != owner):
		return false
	if not data.met is Array or data.met.size() > Plan.ON_FOOT.size():
		return false
	var visits: Dictionary = {}
	for place: Variant in data.met:
		if not place is String or place not in Plan.ON_FOOT or visits.has(place) or not parsed.done.has("fall"):
			return false
		visits[place] = true
	if not data.examined is Array or data.examined.size() > Plan.OBJECTS.size():
		return false
	var items: Dictionary = {}
	for item: Variant in data.examined:
		if not item is String or not Plan.OBJECTS.has(item) or items.has(item) or not parsed.done.has("fall"):
			return false
		items[item] = true
	if not data.proofs is Dictionary or data.proofs.size() > parsed.done.size():
		return false
	if not data.remote is Array or data.remote.size() + data.proofs.size() != parsed.done.size():
		return false
	var remote: Dictionary = {}
	for id: Variant in data.remote:
		if not id is String or not parsed.done.has(id) or remote.has(id) or data.proofs.has(id):
			return false
		remote[id] = true
	var proofs: Dictionary = {}
	for id: Variant in data.proofs:
		if not id is String or not parsed.done.has(id):
			return false
		var proof: Variant = data.proofs[id]
		if not proof is String or not Plan.accepts(id, proof) or not _provenance(proof,parsed.prior) \
				or (id == "handoff" and proof == "sample_received" and not parsed.done.has("collect")):
			return false
		proofs[id] = proof
	_owner = owner
	_ledger = parsed.done
	_prior = parsed.prior
	_issued = data.graduated
	_done = Plan.active(_ledger, _issued)
	_met = visits
	_examined = items
	_proofs = proofs
	return true
