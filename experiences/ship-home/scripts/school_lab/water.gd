# SPDX-License-Identifier: GPL-3.0-or-later
extends RefCounted
## The basin is private practice even in a shared harbour. Use the pilot's
## normal combat pools, cooldown, spell flight and renderer, but never send
## this cast to a rift host or settle a damaging field among bystanders.
const Lab = preload("../shore_lab/instruments.gd")
const Action = Lab.Action
const Spell = Lab.Spell
const View = preload("../spell_view.gd")
const Combat = preload("res://addons/avatar/character_combat.gd")
const DROP := 2.
const COST = Combat.MOVES[&"channel"].mana
var flowing := false
var practice := false
var _flow_hand := ""
var _paid := {}
var _marked_by: WeakRef
var _remaining := 0.
var _release := {}
var _cast: Spell
var _view: View
var _time := 0.
var _origin := Transform3D.IDENTITY
var _issued_hand := ""
var _paying := false


func busy() -> bool:
	return _paying or not _release.is_empty() or _cast != null


func marked() -> bool:
	return _remaining > 0. and _marked_by != null and _marked_by.get_ref() != null


func _drop() -> void:
	if is_instance_valid(_view):
		_view.queue_free()
	_view = null
	_cast = null
	_issued_hand = ""
	_time = 0.


func stop(desk) -> void:
	if flowing and desk.isle and is_instance_valid(desk.isle.origin):
		desk.isle.lab.cancel()
	flowing = false
	_flow_hand = ""


func wheel(desk, dt: float) -> void:
	stop(desk)
	_release = {}
	_paid = {}
	_drop()
	_remaining = maxf(0., _remaining - dt)


func cancel(desk) -> void:
	stop(desk)
	practice = false
	_drop()
	_release = {}
	_paid = {}
	_marked_by = null
	_remaining = 0.


func _refund(h, p, pools, after: float, amount: float) -> void:
	# Only the synchronous, rejected local write may be rolled back. Never
	# restore a previous suit over another pilot or refund a released spell.
	if h.day.pilot == p and h.store.pilot == p and h.walker.vitals == pools and pools.mana == after:
		pools.restore(&"mana", amount)
		h.store.suit = h.walker.suit_state()


func start(desk, hit: Dictionary) -> void:
	if flowing or busy() or not desk.active("magic"):
		return
	var h = desk.h
	var p = h.day.pilot
	var v = h.walker.vitals
	var lab: Lab = desk.isle.lab
	if (p.course.completed("release") and not practice) or not lab.can_flow(hit).ok:
		return
	var before: float = v.mana
	if not is_finite(before) or before <= DROP:
		desk.tell("Let mana recover. Leave a little in reserve.")
		return
	_paying = true
	if not v.try_spend(&"mana", DROP):
		_paying = false
		return
	var after: float = v.mana
	var result := lab.flow(hit, before, after)
	var ok: bool = result.ok and is_equal_approx(before - after, DROP) and desk.active("magic")
	if ok:
		# A previously interrupted flow needs another live drop, never a
		# second course receipt. Persist the cost in both paths.
		if result.repeat:
			ok = p.course.completed("channel") and p.commit.is_valid() and p.commit.call()
			if not ok:
				desk.tell("Couldn’t save. Try again here.")
		else:
			ok = desk.publish(result, ["channel"])
	_paying = false
	if not ok:
		lab.cancel()
		_refund(h, p, v, after, DROP)
		return
	flowing = true
	_flow_hand = p.gear.hand()
	desk.cue("field", hit.point)


func finish(desk, hit: Dictionary) -> void:
	if not flowing or busy() or not desk.active("magic"):
		return
	var p = desk.h.day.pilot
	if _flow_hand != p.gear.hand() or not p.course.completed("channel") or (p.course.completed("release") and not practice):
		stop(desk)
		return
	flowing = false
	_flow_hand = ""
	var result: Dictionary = desk.isle.lab.settle(hit, desk.h.walker.vitals.mana)
	if result.ok and practice and result.get("repeat", false):
		practice = false
		desk.cue("glass", hit.point)
		desk.tell("The ripples have died away.")
	elif result.ok and desk.publish(result, ["release"]):
		desk.cue("glass", hit.point)
		desk.tell("The ripples have died away. Talk to Nevi.")
	elif not result.ok:
		desk.tell("Start a new flow at the water’s edge.")


func _prism(desk, action: Action) -> bool:
	if not desk.can_prism() or not desk.active("magic") or not action:
		return false
	var gear = desk.h.day.pilot.gear
	var item: Dictionary = gear.current()
	return action._kit == gear and item.get("sku") == "prism" and not item.on_wall \
			and item.source != "loan" and item.ammo_source == "suit"


# Called by the local fighter immediately after Hand.settle succeeds.
# No energy is spent here. The ticket is good for this exact release only.
func paid(desk, action: Action, e: Dictionary, before: float) -> bool:
	if e.get("kind") != "release" or e.get("sku") != "prism" or not _prism(desk, action) \
			or not e.has_all(["id", "zone", "energy", "effect", "swing", "round"]):
		return false
	var p = desk.h.day.pilot
	var cost: float = Action.Catalog.move("prism", "primary").energy
	var now: float = desk.h.walker.vitals.energy
	if e.id != p.gear.hand() or e.zone != "peace" or e.energy != cost or cost <= 0. \
			or e.effect not in ["prism", "trace"] or e.swing != action.state().swing \
			or not is_finite(before) or not is_finite(now) or now < 0. or not is_equal_approx(before - now, cost):
		return false
	if not _paid.is_empty() and _paid.by.get_ref() == action and _paid.swing == e.swing and _paid.round == e.round:
		return false
	_paid = {"by": weakref(action), "swing": e.swing, "round": e.round, "id": e.id, "used": false,
		"effect": e.effect, "frame": Engine.get_physics_frames()}
	return true


func strike(desk, action: Action, e: Dictionary, a: Vector3, b: Vector3) -> Dictionary:
	if _paid.is_empty() or _paid.used or e.get("kind") != "shot" or e.get("sku") != "prism" \
			or not e.has_all(["id", "zone", "token", "effect", "swing", "round", "reach"]) \
			or not _prism(desk, action) or _paid.by.get_ref() != action or _paid.swing != e.swing \
			or _paid.frame != Engine.get_physics_frames() or e.round != _paid.round or e.zone != "peace" \
			or e.id != _paid.id or e.effect != _paid.effect or e.token <= 0:
		return {}
	_paid.used = true
	if not a.is_finite() or not b.is_finite() or not is_finite(e.reach) or e.reach <= 0. \
			or absf(a.distance_to(b) - float(e.reach)) > .03 \
			or desk.h.walker.global_position.distance_to(a) > 2.6:
		return {}
	var shore: Node3D = desk.isle.origin
	var lab: Lab = desk.isle.lab
	var muzzle := shore.to_local(a)
	var hit := lab.aim(muzzle, shore.to_local(b) - muzzle, muzzle, e.reach, desk.line_clear)
	if not hit.ok or hit.id != "node":
		return {}
	var result := lab.strike(hit, action, e.token)
	if not result.ok:
		return {"position": shore.to_global(hit.point), "impact": result}
	_remaining = result.impact.status_time
	_marked_by = weakref(action)
	return {"position": shore.to_global(result.point), "impact": result.impact}


func arc_ready(k) -> bool:
	var kind: int = k.affinity()
	return k.form in [Spell.Form.FLOW, Spell.Form.LINK] and kind >= 0 \
			and kind < Spell.Fields.EFFECTS.size() and Spell.Fields.EFFECTS[kind].move == &"arc"


# Capture the held form before FieldKit.cancel_cast clears its mix.
# Recheck sight in physics before spending anything.
func request(desk, id: String) -> bool:
	var k = desk.h.kit
	if id not in ["basin", "node"] or not k.charging or k.slot != k.WAND:
		return false
	if not desk.active("magic") or not desk.held("wand", k.WAND) or busy():
		return true
	var form: int = k.form
	var kind: int = k.affinity()
	if form < 0 or form >= Spell.FORMS.size() or kind < 0 or kind >= Spell.Fields.COLORS.size() \
			or not is_finite(k.windup) or k.windup < 0.:
		return true
	if id == "node":
		if not desk.can_prism():
			desk.tell("Aim at the water")
			return true
		if not marked():
			desk.tell("Mark the plate with Prism")
			return true
		if not arc_ready(k):
			desk.tell("Choose Arc with Flow or Link.")
			return true
	var gear = desk.h.day.pilot.gear
	_release = {"form": form, "kind": kind, "id": id, "hand": gear.hand(),
		"gear": gear.get_instance_id(), "session": gear.session(), "generation": gear.generation(),
		"charge": clampi(roundi(k.windup * 100. / Spell.MAX_HOLD), 0, 100)}
	return true


func _debit(desk) -> bool:
	var h = desk.h
	var p = h.day.pilot
	var v = h.walker.vitals
	var moves: Combat = h.echoes.moves
	if not moves or moves.vitals != v or not p.active() or not p.commit.is_valid() or not is_finite(v.mana):
		return false
	if v.mana < COST:
		desk.tell("Let mana recover before casting.")
		return false
	var before: float = v.mana
	var cooldowns := moves.cooldowns.duplicate()
	var recovery := moves.recovery
	var chain := moves.chain
	if h.echoes.action(&"channel").is_empty():
		return false
	var after: float = v.mana
	if is_finite(after) and after >= 0. and is_equal_approx(before - after, COST) and desk.active("magic") and p.commit.call():
		return true
	_refund(h, p, v, after, COST)
	if h.echoes.moves == moves and h.day.pilot == p:
		moves.cooldowns = cooldowns
		moves.recovery = recovery
		moves.chain = chain
	desk.tell("Couldn’t save. Try again here.")
	return false


func _launch(desk, shot: Dictionary) -> void:
	var h = desk.h
	var gear = h.day.pilot.gear
	if not desk.held("wand", h.kit.WAND) or shot.hand != gear.hand() \
			or gear.get_instance_id() != shot.gear or gear.session() != shot.session or gear.generation() != shot.generation \
			or (shot.id == "node" and (not desk.can_prism() or not marked())):
		return
	var hit: Dictionary = desk.aim(Spell.reach(shot.form, shot.charge))
	if hit.get("id") != shot.id or hit.distance < .25:
		desk.tell("Keep the target in sight.")
		return
	var shore: Node3D = desk.isle.origin
	var scene: Node3D = h.echoes
	var frame := scene.global_transform.affine_inverse() * shore.global_transform
	var start: Vector3 = frame * hit.hand
	var point: Vector3 = frame * hit.point
	var spell := Spell.new(shot.form, shot.kind, shot.charge, start, point - start)
	if not spell.end.is_equal_approx(point) or not h.echoes.spell_path(start, point):
		desk.tell("Keep the target in sight.")
		return
	_paying = true
	var paid_ok := _debit(desk)
	_paying = false
	if not paid_ok:
		return
	_issued_hand = shot.hand
	_origin = frame.affine_inverse()
	_cast = spell
	_time = 0.
	_view = View.new()
	scene.add_child(_view)
	_view.setup(spell)
	_view.update(spell, 0., start)
	h.walker.sight.kick = .6
	var wand: Node3D = h.walker.equipment.equipped_model()
	if is_instance_valid(wand) and wand.has_method("resonate"):
		wand.resonate()
		wand.tint(Spell.Fields.COLORS[spell.element])
	if h.sound.enabled:
		h.sound.cast(spell, true, scene.to_global(start), false)


func _land(desk) -> void:
	var h = desk.h
	var action: Action = _marked_by.get_ref() if marked() else null
	var result: Dictionary = desk.isle.lab.landing(_cast, _origin, action)
	if h.sound.enabled:
		h.sound.cast(_cast, true, h.echoes.to_global(_cast.point), true)
	if not result.ok:
		if result.reason == "mark":
			desk.tell("The mark faded. Fire Prism again.")
		elif result.reason == "arc":
			desk.tell("Choose Arc with Flow or Link.")
		else:
			desk.tell("Keep the target in sight.")
		return
	if result.id == "node":
		_marked_by = null
		_remaining = 0.
	if desk.publish(result, ["effect", "weave"]):
		desk.tell("Prism discharged." if result.id == "node" else "The basin opened.")


func step(desk, dt: float) -> void:
	var h = desk.h
	if flowing and (_flow_hand != h.day.pilot.gear.hand() or h.walker.vitals.mana <= 0.):
		stop(desk)
	_remaining = maxf(0., _remaining - dt)
	if not _release.is_empty():
		var intent := _release
		_release = {}
		_launch(desk, intent)
		return
	if not _cast:
		return
	var scene: Node3D = h.echoes
	var frame: Transform3D = desk.isle.origin.global_transform.affine_inverse() * scene.global_transform
	if not is_instance_valid(_view) or not frame.basis.is_equal_approx(_origin.basis) \
			or frame.origin.distance_to(_origin.origin) > .025 \
			or not desk.wand_available() \
			or (_cast.form == Spell.Form.LINK and _issued_hand != h.day.pilot.gear.hand()):
		_drop()
		return
	_time += minf(dt, .25)
	var at: Vector3 = scene.to_local(h.walker.global_position + h.walker.up_direction)
	while _time >= Spell.STEP:
		_time -= Spell.STEP
		if not _cast.maintains(at, h.echoes.spell_path):
			_drop()
			return
		_cast.advance({}, h.echoes.spell_path)
		if _cast.landed:
			_land(desk)
		if _cast.done:
			_drop()
			return
	_view.update(_cast, dt, at if _cast.form == Spell.Form.LINK else _cast.start)
