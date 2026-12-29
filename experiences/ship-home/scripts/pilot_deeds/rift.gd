# SPDX-License-Identifier: GPL-3.0-or-later
extends RefCounted
## One real two-wave clearing. No Crown projections, range targets, command
## counters alone or rewards for simply standing near the gate.
const Identity = preload("identity.gd")
const Receipts = preload("receipts.gd")
var _stamp := []
var _site := -1
var _room := []
var _moves := {}
var _forms := {}
var _elements := {}
var _caught := {}
var _waves := 0
var _kills := 0
var _elder := false
var _guard := false
var _cover := false
var _air := false
var _combined := false
var _dispersed := false
var _held := false
var _first := []
var _second := []
var _confirmed := false


func clear() -> void:
	_stamp = []
	_site = -1
	_room = []
	_moves = {}
	_forms = {}
	_elements = {}
	_caught = {}
	_waves = 0
	_kills = 0
	_elder = false
	_guard = false
	_cover = false
	_air = false
	_combined = false
	_dispersed = false
	_held = false
	_first = []
	_second = []
	_confirmed = false


static func _session(r) -> Array:
	return [r.link().me, r.link().lead] if r.shared() else []


func begin(r) -> void:
	clear()
	var stamp := Identity.local(r.ship)
	if stamp.is_empty() or r.site < 0 or r.on_crown() or not r.active_here() \
			or not r.ship.store.pilot.course.graduated or r.ship.store.pilot.gear.in_range():
		return
	_stamp = stamp
	_site = r.site
	_room = _session(r)


func _same(r) -> bool:
	if _stamp.is_empty():
		return false
	if r.site != _site or _session(r) != _room or Identity.local(r.ship) != _stamp \
			or r.ship.store.pilot.gear.in_range() or not r.started or r.wave not in [1, 2] \
			or not r.active_here():
		clear()
		return false
	return true


# Immediately after CharacterCombat.receive, BEFORE removing the enemy or
# cancelling its warning. Only local positive damage can reach this point.
func hit(r, foe, effect: Dictionary, lost: float, cast = null) -> void:
	if lost <= 0 or not is_finite(lost) or not _same(r) or foe not in r.foes \
			or (r.shared() and r.link().lead != r.link().me):
		return
	var killed: bool = foe.pools.health <= 0
	var warning: bool = foe.warning_left > 0
	var move: StringName = effect.move
	_waves |= 1 << (r.wave - 1)
	if killed:
		_kills += 1
		_elder = _elder or foe.elder
	if cast == null and move in [&"fall", &"pulse", &"surge", &"prism", &"breaker", &"crescent"]:
		_moves[move] = true
		_air = _air or move == &"fall" or (not r.pilot.is_on_floor() and warning)
	if warning and killed:
		_protected(r, foe)
	var pilot = r.ship.store.pilot
	if cast == null or not pilot.course.has_wand() or not pilot.gear.has_wand() \
			or foe.id not in cast.hits or cast.element < 0 or cast.element >= cast.Fields.EFFECTS.size() \
			or cast.effect().move != effect.move:
		return
	_forms[cast.form] = true
	_elements[cast.element] = true
	if cast.form == cast.Form.LINK and not killed:
		_caught[foe.id] = cast.get_instance_id()
	if cast.element >= cast.ELEMENTS.size() or (foe.state.frozen > 0 and effect.has("thaw")):
		_combined = true
	if warning and (killed or effect.has("freeze") or effect.has("interrupt")):
		_dispersed = true
		_protected(r, foe)


func _protected(r, foe) -> void:
	var at: Vector3 = foe.warning.global_position
	if r.shared():
		var session = r.link()
		for id: String in session.rift.aims:
			if id == session.me or not session.rift.pilots.has(id):
				continue
			var other: Vector3 = r.to_global(session.rift.pilots[id])
			if other.distance_to(at) <= r.BLAST:
				_guard = true
	# A blast was actually aimed here. The pilot killed or interrupted its
	# source after moving out, towards the return pad, while still in combat.
	var pos: Vector3 = r.pilot.global_position
	var home: Vector3 = r.dock_point()
	if r.wave == 2 and pos.distance_to(at) > r.BLAST and pos.distance_to(home) + r.BLAST < at.distance_to(home):
		_cover = true


# Called at completion, not every spell tick. Breaking the link, changing
# target, or losing line of sight does not constitute a sustained ward.
func released(r, cast) -> void:
	if not cast.done or cast.form != cast.Form.LINK or cast.age < cast.duration() or not _same(r):
		return
	for foe in r.foes:
		if _caught.get(foe.id) == cast.get_instance_id() and foe.id in cast.hits and foe.pools.health > 0:
			_held = true
			return


# Non-authoritative visitors have only their own acknowledged commands and
# cumulative hit/kill counts. Sample at accepted phase edges, never on ticks.
# Require a live start, a bounded increase in BOTH waves and a witnessed win.
func follow(r, frame: Array, counts: Array) -> void:
	if not r.shared() or r.link().lead == r.link().me:
		clear()
		return
	var relay = r.link().rift
	var me: String = r.link().me
	var ack: int = relay.actions.get(me, [0])[0]
	var row := [int(counts[0]), int(counts[1]), ack, relay.serial, relay.sequence]
	if not r.started and frame[0] == 1:
		begin(r)
		if not _stamp.is_empty():
			_first = row
		return
	if not _same(r) or _first.is_empty():
		return
	var prior: Array = _first if r.wave == 1 else _second
	if prior.is_empty() or row[0] <= prior[0] or row[1] <= prior[1] or row[1] - prior[1] > 1 + r.wave \
			or row[0] - prior[0] < row[1] - prior[1] or ack <= prior[4] or row[4] < ack:
		clear()
		return
	if r.wave == 1 and frame[0] == 2 and row[3] == prior[3] + 3:
		_second = row
	elif r.wave == 2 and frame[0] == 0 and frame[2] > 0 and row[3] == prior[3]:
		_confirmed = true
	else:
		clear()


func _results(r) -> Array:
	if not _same(r) or r.wave != 2:
		return []
	if _confirmed:
		return ["field_combo"]
	if not r.foes.is_empty() or _waves != 3 or _kills == 0:
		return []
	var events := []
	if _moves.size() >= 2:
		events.append("field_combo")
	if _air:
		events.append("air_defence")
	if _guard:
		events.append("party_guarded")
	if _cover:
		events.append("retreat_covered")
	if _elder and _kills >= 2:
		events.append("expedition_protected")
	if r.ship.store.pilot.course.has_wand() and not _forms.is_empty():
		events.append("form_controlled")
		if _combined:
			events.append("spell_combined")
		if _dispersed:
			events.append("hazard_dispersed")
		if _held:
			events.append("ward_held")
		if _forms.size() >= 2 and _elements.size() >= 3 and _combined:
			events.append("flow_balanced")
	return events


static func sample(h, _scope: String, _subject: Variant) -> Dictionary:
	var r = h.echoes
	var events: Array = r.deeds._results(r)
	if events.is_empty() or r.site != h.visit_berth() or not h.outside:
		return {}
	var w = h.flight.avionics.world
	return {"site": r.site, "cash": w.captain_credits, "events": events}


static func collect(h, scope: String, subject: Variant, old: Dictionary, out: Receipts) -> void:
	var now := sample(h, scope, subject)
	var v = h.echoes.pilot.vitals
	if now.is_empty() or now.events != old.events or now.site != old.site or v.health != v.max_health \
			or v.shield != v.max_shield or v.mana != v.max_mana or v.energy != v.max_energy \
			or now.cash - old.cash not in [0, h.flight.avionics.world.RIFT_FEE]:
		return
	# No wave numbers, enemy ids or timers in the permanent source.
	for event: String in old.events:
		out.earn(event, "rift/" + str(old.site))
