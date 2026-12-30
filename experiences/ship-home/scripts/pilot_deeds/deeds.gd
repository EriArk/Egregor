# SPDX-License-Identifier: GPL-3.0-or-later
extends RefCounted
## One synchronous action, one commit. The caller retains the game's existing
## rollback for the world. Profile owns rollback of the pilot, Keel and outbox.
const Identity = preload("identity.gd")
const Receipts = preload("receipts.gd")
const Contracts = preload("contracts.gd")
const Islands = preload("islands.gd")
const Work = preload("work.gd")
const Sortie = preload("sortie.gd")
const Rift = preload("rift.gd")
const Lifeline = preload("../lifeline/proof.gd")
const CampMeal = preload("camp_meal.gd")
const RANGE_WORK := ["blade", "firearm", "aim_hit", "reload", "close", "strike",
		"block", "evade", "parry", "switch_back"]
const MAX_PROBES := 16

var changes: Array = []
var _home
var _store
var _pilot
var _career
var _day
var _gear
var _profile: String
var _stamp := []
var _probes := []
var _used := false
var _invalid := false


static func watch(home, scope: String, subject: Variant = null):
	var deed = new()
	deed._home = home
	deed._store = home.store
	deed._pilot = Identity.pilot_of(home)
	if deed._pilot:
		deed._profile = home.profile
		deed._stamp = Identity.local(home)
		deed._career = deed._pilot.career
		deed._day = deed._pilot.course
		deed._gear = deed._pilot.gear
	deed.also(scope, subject)
	return deed


# Select a model and, where necessary, its address. No caller supplies a
# profession, score, actor, result, success flag or replay id.
func also(scope: String, subject: Variant = null) -> void:
	if _used or not _pilot or _stamp.is_empty() or not _day.graduated:
		if scope == "camp_meal":
			_invalid = true
		return
	if _probes.size() >= MAX_PROBES:
		_invalid = true
		return
	var reader
	if scope == "camp_meal":
		reader = CampMeal
	elif subject != null and not (subject is int or subject is String):
		_invalid = true
		return
	elif scope in Islands.SCOPES:
		reader = Islands
	elif scope in Contracts.SCOPES:
		reader = Contracts
	elif scope in Work.SCOPES:
		reader = Work
	elif scope == "rift":
		reader = Rift
	elif scope == "lifeline":
		reader = Lifeline
	else:
		_invalid = true
		return
	var before: Dictionary = reader.sample(_home, scope, subject)
	if not before.is_empty():
		_probes.append([reader, scope, subject, before])
	elif reader == Lifeline or reader == CampMeal:
		_invalid = true


func watching() -> bool:
	return not _used and not _probes.is_empty()


func save() -> bool:
	if _used or _invalid:
		return false
	_used = true
	if not Identity.present(_home) or _home.store != _store or Identity.pilot_of(_home) != _pilot:
		return false
	if not _pilot:
		return _store.save(_home.rows)
	if _profile != _home.profile or _stamp.is_empty() or Identity.local(_home) != _stamp \
			or _pilot.course != _day or _pilot.career != _career or _pilot.gear != _gear:
		return false
	var facts := Receipts.new()
	var arrival := false
	for probe: Array in _probes:
		if probe[0] == Lifeline or probe[0] == CampMeal:
			if not probe[0].collect(_home, probe[1], probe[2], probe[3], facts):
				return false
			continue
		probe[0].collect(_home, probe[1], probe[2], probe[3], facts)
		if probe[1] == "arrival":
			arrival = true
	var logbook = _home.flight.get("deeds") if arrival else null
	if logbook is Sortie:
		logbook.collect(_home, facts)
	# Home.saving replaces these cached snapshots before disk validation.
	# Retain the old references only. The caller owns the mutable world.
	var cache := []
	if _store.get("region_state") is Dictionary:
		cache = [_store.region_state, _store.systems, _store.suit, _store.meadows, _store.territories]
	var ok: bool
	if facts.empty():
		ok = _store.save(_home.rows)
	else:
		ok = facts.publish(_pilot, _day, _career, _gear, _pilot.anchor, {})
	if ok:
		changes = facts.changes
		if logbook is Sortie:
			logbook.clear()
	else:
		if not cache.is_empty():
			_store.region_state = cache[0]
			_store.systems = cache[1]
			_store.suit = cache[2]
			_store.meadows = cache[3]
			_store.territories = cache[4]
		if _store.error.is_empty():
			_store.error = "Could not save the pilot record. Try again."
	return ok


# Only inside Profile.witness, after Course.record and the existing checks.
# The course is still unpublished. Imported summaries carry no local proof.
static func lesson(pilot, day, registry, kit, place: String, funds: Dictionary, event: String) -> bool:
	if not pilot.active() or not day or not registry or not kit or pilot.course.completed(event) \
			or not day.completed(event) or day.witnessed(event).is_empty():
		return false
	var facts := Receipts.new()
	if event in RANGE_WORK:
		for part: String in RANGE_WORK:
			if not day.Plan.accepts(part, day.witnessed(part)):
				return pilot._publish(day, registry, kit, place, funds)
		facts.earn("range_qualification", "academy")
	elif event == "effect" and day.graduated and day.has_wand() and day.witnessed(event) == "basin_changed":
		facts.earn("wand_practice", "academy")
	else:
		return pilot._publish(day, registry, kit, place, funds)
	return facts.publish(pilot, day, registry, kit, place, funds)
