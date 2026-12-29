# SPDX-License-Identifier: GPL-3.0-or-later
extends RefCounted
## A view of one visit. Profile remains the only writer. In particular, never
## retain the Career object across accept/sync, or present preview.next as live.
const Profile = preload("../nearshore/profile.gd")
const Career = Profile.Career
const Keel = Profile.Fund
const Rules = Keel.Rules
const Traits = preload("../pilot_traits/effects.gd")
const Language = preload("../game_language.gd")
const MODES := ["clinic", "capsules", "council"]

var pilot: Profile
var actor := ""
var revision := -1
var mode := ""
var language := ""
var equipment := {}
var body := {}
var rank := -1
var applied := 0
var stabilized := false
var wand := false
var gate := {}
var fields := {}
var rights := 0
var paths := []
var receipts := []
var cash := 0
var server_cash := -1
var deferred := {}
var _profile := ""
var _check := ""
var _lessons := {}
var _outfit := []
var _options := {}


static func t(key: String) -> String:
	return Language.t(key, "clinic-folio")


func _read() -> Dictionary:
	if not pilot or not pilot.active() or pilot.actor != actor or pilot.profile != _profile \
			or not pilot.world or not pilot.career or not pilot.course or not pilot.gear:
		return {}
	var book := pilot.career
	var day := pilot.course
	var keel: Keel = pilot.world.keel
	if not keel or book.owner != actor or book.stabilized != day.completed("stabilize") \
			or pilot.gear.has_wand() != day.has_wand():
		return {}
	var lessons := day.summary()
	var registry := book.snapshot()
	if lessons.get("owner") != actor or not keel.matches_personal(actor, lessons, registry):
		return {}
	var report := keel.display(actor)
	if report.is_empty() or report.issued != day.graduated or report.serial != day.serial():
		return {}
	return {"check": registry.check, "lessons": lessons, "cash": report.fund.cash,
		"procedures": report.procedures, "outfit": [pilot.gear.get_instance_id(),
			pilot.gear.profile_revision(), pilot.gear.generation(), pilot.gear.slots()]}


func read(who: Profile, place: String, version: int, kit: Dictionary) -> bool:
	if not who or place not in MODES or version < 0 or who.actor.is_empty():
		return false
	pilot = who
	actor = who.actor
	_profile = who.profile
	var info := _read()
	if info.is_empty():
		return false
	_check = info.check
	_lessons = info.lessons
	_outfit = info.outfit
	cash = info.cash
	receipts = info.procedures
	var sync := clinic_info() if place != "council" else {}
	server_cash = sync.get("cash", -1)
	var notice: Dictionary = sync.get("deferred", {})
	for item: Dictionary in receipts:
		item.erase("operation_id")
		if not item.remote and item.kind == notice.get("kind") and item.rank == notice.rank \
				and item.career == notice.career and item.effect == notice.effect:
			deferred = notice
	revision = version
	mode = place
	language = Language.current()
	equipment = kit.duplicate(true)
	var book := pilot.career
	body = Traits.body(book, equipment)
	rank = book.rank
	applied = book.applied
	stabilized = book.stabilized
	wand = pilot.course.has_wand()
	gate = book.qualification()
	for id: String in Career.Catalog.IDS:
		var field := book.profile(id)
		if field.is_empty():
			return false
		# References stay on the controller side, even for a mixed trial.
		_options[id] = field.options
		field["count"] = field.options.size()
		field["recent"] = Career.event_name(field.last.get("event", ""))
		field.erase("options")
		field.erase("last")
		field["used"] = field.stage - field.available
		if rank < 0:
			field.available = 0
		fields[id] = field
		rights += field.available
		if field.count > 0:
			paths.append(id)
	return true


func same_pilot(who: Profile, version: int) -> bool:
	return who != null and who == pilot and who.actor == actor and who.profile == _profile and version >= revision


func same_inputs(other) -> bool:
	return other.pilot == pilot and other.mode == mode and other.revision == revision \
		and other._check == _check and other._lessons == _lessons and other.equipment == equipment \
		and other.language == language and other._outfit == _outfit and (mode == "council" or cash == other.cash) \
		and other.server_cash == server_cash and other.deferred == deferred


# Recheck freshness when a player moves from browsing to confirmation.
# The report is deliberately outside current() and the payment quote.
func clinic_info() -> Dictionary:
	return pilot.link.clinic_status(actor) if pilot.link else {}


func retry_sync() -> bool:
	return not deferred.is_empty() and current() and pilot.link != null and pilot.link.retry_clinic(actor, deferred)


func current() -> bool:
	var live := _read()
	return not live.is_empty() and live.check == _check and live.lessons == _lessons \
		and live.outfit == _outfit and language == Language.current() and (mode == "council" or live.cash == cash)


func proof(id: String, index: int) -> Dictionary:
	if not _options.has(id) or index < 0 or index >= _options[id].size():
		return {}
	var row: Dictionary = _options[id][index]
	return {"name": row.name, "major": row.major, "key": row.key}


func numbered_proof(id: String, index: int) -> String:
	return "№ %d  ·  %s" % [index + 1, proof(id, index).name]


func trial(path: String, selected: Dictionary) -> Dictionary:
	var refs := []
	for id: String in selected:
		var i: int = selected[id]
		if proof(id, i).is_empty():
			return {}
		refs.append(_options[id][i].source)
	if refs.is_empty():
		return {}
	# Pass the exact refs. The default choice in trial_action is deliberately
	# never used: changing a recent record must not silently change the exam.
	return pilot.career.trial_action(path, refs)


func general() -> Dictionary:
	if gate.general.is_empty():
		return {}
	return {"owner": actor, "kind": "general", "target": rank}


func effect(id: String, key: String) -> Dictionary:
	return {"owner": actor, "kind": "effect", "id": id, "effect": key}


func procedure_cost(action: Dictionary) -> int:
	match action.kind:
		"general":
			return Rules.general_cost(applied, action.target)
		"effect":
			var slot: int = fields[action.id].used
			return Rules.SPECIAL[slot] if slot >= 0 and slot < Rules.SPECIAL.size() else 0
	return 0


func paid(id: String, effect_key: String) -> Dictionary:
	for item: Dictionary in receipts:
		if item.career == id and item.effect == effect_key:
			return item
	return {}


# Keep the same additive equipment on both sides. Only the named capacity
# can change in a professional procedure; the suit's own shields never do.
func forecast(action: Dictionary) -> Dictionary:
	var caps := body.duplicate()
	var base := {}
	if action.kind == "general":
		base = Career.Catalog.body(action.target)
	elif action.kind == "effect" and action.id == "magic" and action.effect == "reserve":
		base.max_mana = Traits.BASE_MANA * Career.Catalog.FACTORS.magic.reserve / 100.0
	for key: String in base:
		var extra: Variant = equipment.get(key, 0)
		var value := float(base[key])
		if (extra is int or extra is float) and is_finite(value + float(extra)):
			value += float(extra)
		caps[key] = maxf(0.0 if key in ["max_energy", "max_mana"] else 1.0, value)
	return caps


# Called on entering a review/bench, then again on submission. All durable
# commands have the exact shape expected by Profile.accept, with no UI keys.
func quote(action: Dictionary) -> Dictionary:
	if action.is_empty() or not current():
		return {"reason": "stale"}
	match action.kind:
		"scan":
			if mode != "clinic" or not stabilized:
				return {"reason": "action"}
			return {"action": {"kind": "scan"}, "base": "", "check": _check, "cost": 0, "fund": 0}
		"general", "effect":
			if mode != "capsules" or (action.kind == "general" and action != general()):
				return {"reason": "action"}
		"trial":
			if mode != "council":
				return {"reason": "action"}
		_:
			return {"reason": "action"}
	var proposal := pilot.career.preview(action, wand)
	if not proposal.ok:
		return {"reason": proposal.reason}
	if action.kind == "effect" and (not is_equal_approx(proposal.before, 1.0) \
			or not is_equal_approx(proposal.after, Career.Catalog.FACTORS[action.id][action.effect] / 100.0)):
		return {"reason": "stale"}
	var debit := procedure_cost(action)
	if debit > cash:
		return {"reason": "fund"}
	# This set of rules has no player charge. Do not authorize a new tariff
	# from a quote whose funding rules and confirmation have not been updated.
	if proposal.get("cost", 0) != 0 or (action.kind == "general" and proposal.procedures != gate.general):
		return {"reason": "stale"}
	return {"action": action.duplicate(true), "base": proposal.base, "check": proposal.next.check,
		"cost": proposal.get("cost", 0), "fund": debit}


func confirms(offer: Dictionary) -> bool:
	return not offer.is_empty() and offer.get("check") == _check \
		and (offer.action.kind == "scan" or offer.base.get_slice("/", 0) != _check)
