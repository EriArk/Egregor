# SPDX-License-Identifier: GPL-3.0-or-later
extends RefCounted
## One real two-wave clearing. No Crown projections, range targets, command
## counters alone or rewards for simply standing near the gate.
const Identity = preload("identity.gd")
const Receipts = preload("receipts.gd")
const Orders = preload("../rift_watch/orders.gd")
const WEAPON := [&"fall", &"pulse", &"surge", &"prism", &"breaker", &"crescent"]
var _stamp := []
var _site := -1
var _serial := 0
var _room := []
var _moves := {}
var _forms := {}
var _elements := {}
var _caught := {}
var _waves := 0
var _spell_waves := 0
var _kills := 0
var _elder := false
var _last_elder := false
var _wards := 0
var _dispel := false
var _linked_elder := false
var _guard := false
var _cover := false
var _air := false
var _combined := false
var _blend := false
var _dispersed := false
var _held := false
var _first := []
var _second := []
var _confirmed := false


func clear() -> void:
	_stamp = []
	_site = -1
	_serial = 0
	_room = []
	_moves = {}
	_forms = {}
	_elements = {}
	_caught = {}
	_waves = 0
	_spell_waves = 0
	_kills = 0
	_elder = false
	_last_elder = false
	_wards = 0
	_dispel = false
	_linked_elder = false
	_guard = false
	_cover = false
	_air = false
	_combined = false
	_blend = false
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
	_serial = r.watch.serial if r.get("watch") else 0


func _same(r) -> bool:
	if _stamp.is_empty():
		return false
	if r.site != _site or (r.get("watch") and r.watch.serial != _serial) \
			or _session(r) != _room or Identity.local(r.ship) != _stamp \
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
	if cast == null:
		# A coated blade can discharge Arc. Keep its actual weapon class.
		# The legacy ability chord alone supplies neither kind of proof.
		var move: StringName = effect.get("weapon_move", effect.move)
		if move not in WEAPON:
			return
		_waves |= 1 << (r.wave - 1)
		_moves[move] = true
		_air = _air or move == &"fall" or (not r.pilot.is_on_floor() and warning)
		if killed:
			_kills += 1
			_elder = _elder or foe.elder
			_last_elder = foe.elder and r.foes.size() == 1
			if warning:
				_protected(r, foe)
		return
	var pilot = r.ship.store.pilot
	if not Orders.wand(pilot) or cast.form < 0 or cast.form >= cast.FORMS.size() \
			or foe.id not in cast.hits or cast.element < 0 or cast.element >= cast.Fields.EFFECTS.size() \
			or cast.effect().move != effect.move:
		return
	_spell_waves |= 1 << (r.wave - 1)
	_forms[cast.form] = true
	_elements[cast.element] = true
	if cast.form == cast.Form.LINK and not killed:
		_caught[foe.id] = cast.get_instance_id()
	_blend = _blend or cast.element >= cast.ELEMENTS.size()
	if _blend or (foe.state.frozen > 0 and effect.has("thaw")):
		_combined = true
	if warning and (killed or effect.has("freeze") or effect.has("interrupt")):
		_dispersed = true
		if _serial > 0 and r.watch.threatened(r, foe) != 0:
			_dispel = true


# Called by the local armory only for a paid, damaging contact that actually
# cancels the warning. A mark, a visual push or a missed strike is insufficient.
func stagger(r, foe) -> void:
	if _serial > 0 and foe.warning_left > 0 and foe in r.foes and _same(r):
		_protected(r, foe)


func _protected(r, foe) -> void:
	var at: Vector3 = foe.warning.global_position
	if _serial > 0:
		var mask: int = r.watch.threatened(r, foe)
		_wards |= mask
		_guard = _wards != 0
		if mask != 0 and r.wave == 2:
			var post: Vector3 = r.watch.post.global_position
			var feet: Vector3 = r.pilot.global_position
			if feet.distance_to(post) + r.BLAST < at.distance_to(post):
				_cover = true
		return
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
		if _caught.get(foe.id) != cast.get_instance_id() or foe.id not in cast.hits or foe.pools.health <= 0:
			continue
		# Spell.advance also sets done when the target escapes on the very
		# last tick. Recheck the same leash and obstruction at release.
		var at: Vector3 = foe.visual.position
		if cast.target:
			if cast.target != foe.id or cast.point.distance_to(at) > cast.BREAK_GAP \
					or cast.end.distance_to(at) > cast.LEASH or not r.spell_path(cast.end, at):
				continue
		else:
			var offset: Vector3 = at - cast.point
			if absf(offset.y) > 1.65 or Vector2(offset.x, offset.z).length() > cast.radius(cast.age) \
					or not r.spell_path(cast.point, at):
				continue
		_held = true
		_linked_elder = _linked_elder or foe.elder
		return


# The legacy shared frame contains per-actor totals without the type of
# damage. A follower mixing in a spell cannot claim a weapon-only result.
func untyped(r) -> void:
	if r.shared() and r.link().lead != r.link().me:
		clear()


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
		if relay.spells.has(me) or not relay.pending.is_empty():
			clear()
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


func progress() -> Array:
	var events := []
	if _waves == 3 and _kills > 0:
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
	# The original gate also honours a single decisive defensive spell.
	# A repeatable escort always requires personal contact in BOTH waves.
	if _spell_waves == 3 or (_serial == 0 and (_dispersed or _held)):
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


func objective(job: String, events: Array) -> bool:
	if job == Orders.HELP:
		return not events.is_empty()
	if job not in events:
		return false
	match job:
		"party_guarded": return _wards == 3
		"expedition_protected": return _guard and _last_elder
		"spell_combined": return _blend
		"hazard_dispersed": return _dispel
		"flow_balanced": return _blend and _dispel
		"ward_held": return _linked_elder
	return true


func _results(r) -> Array:
	if not _same(r) or r.wave != 2:
		return []
	if _confirmed:
		return ["field_combo"]
	if not r.foes.is_empty():
		return []
	var events := progress()
	if not _forms.is_empty() and not Orders.owns_wand(r.ship.store.pilot):
		return []
	if _serial > 0 and (not r.watch.confirming(r) or not objective(r.watch.job, events)):
		return []
	return events


static func sample(h, _scope: String, _subject: Variant) -> Dictionary:
	var r = h.echoes
	var events: Array = r.deeds._results(r)
	if events.is_empty() or r.site != h.visit_berth() or not h.outside:
		return {}
	var w = h.flight.avionics.world
	return {"site": r.site, "cash": w.captain_credits, "events": events, "serial": r.deeds._serial}


static func collect(h, scope: String, subject: Variant, old: Dictionary, out: Receipts) -> void:
	var now := sample(h, scope, subject)
	var v = h.echoes.pilot.vitals
	if now.is_empty() or old.is_empty() or now.events != old.events or now.site != old.site \
			or now.serial != old.serial or v.health != v.max_health \
			or v.shield != v.max_shield or v.mana != v.max_mana or v.energy != v.max_energy \
			or (not h.echoes.watch.valid_payment(h.echoes, now.cash - old.cash) if old.serial > 0 else now.cash - old.cash not in [0, h.flight.avionics.world.RIFT_FEE]):
		return
	var source := "rift/" + str(old.site)
	if old.serial > 0:
		# The one client cursor and every personal result commit together.
		out.close(Orders.CLIENT, old.serial, "completed")
		source = "watch/%d/%d" % [old.site, old.serial]
	for event: String in old.events:
		out.earn(event, source)
