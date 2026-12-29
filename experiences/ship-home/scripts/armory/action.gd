# SPDX-License-Identifier: GPL-3.0-or-later
extends RefCounted
## Actor-local timeline shared by practice and field play. No input polling,
## character movement, casts, camera, raycasts, scene effects or automatic XP.
const Catalog = preload("catalog.gd")
const Loadout = preload("loadout.gd")
const Contacts = preload("contacts.gd")
const ZONES := ["range", "field", "arena", "peace"]
const COUNTERS := ["cross", "reflect", "deflect", "brace", "intercept"]
const GROUND := {"aim_sway":0.8, "recoil_time":0.8, "parry_window":1.25, "stagger_time":0.8}
var _kit: Loadout
var _contacts: Contacts = Contacts.new()
var _session := -1
var _profile_revision := -1
var _generation := -1
var _zone := ""
var _move: Dictionary = {}
var _id := ""
var _ctx: Dictionary = {}
var _ground: Dictionary = {}
var _queue := ""
var _release_pending := false
var _charging := false
var _held := false
var _hold_time := 0.0
var _elapsed := 0.0
var _round := 0
var _swing := 0
var _seen: Dictionary = {}
var _quick := false
var _committed := false
var _recoil := 0.0
var _lock := 0.0
var _stagger := 0.0
var _locked_gun := ""
var _combo := 0
var _combo_left := 0.0
var _air_chain := 0
var _response := 0.0
var _parried := false
var _coat := ""
var _coat_left := 0.0
var reason := ""


func bind(kit: Loadout) -> void:
	if _kit != null: cancel()
	_kit = kit
	_session = -1
	_ground = {}
	_sync()


func training_kit() -> Loadout:
	return _kit if _kit and _kit.in_range() else null


func _sync() -> bool:
	if _kit == null: return false
	if _profile_revision != _kit.profile_revision():
		_ground = {}
		_profile_revision = _kit.profile_revision()
	if _session != _kit.session():
		_reset_action()
		_contacts.reset()
		_zone = ""
		_ctx = {}
		_response = 0.0
		_recoil = 0.0
		_lock = 0.0
		_stagger = 0.0
		_locked_gun = ""
		_air_chain = 0
		_combo = 0
		_combo_left = 0.0
		_coat = ""
		_coat_left = 0.0
		_session = _kit.session()
		_generation = _kit.generation()
	elif _generation != _kit.generation() or (not _move.is_empty() and _kit.hand() != _id):
		cancel()
		_generation = _kit.generation()
	return _kit.hand() != ""


## Only pass applied factors from the pilot's ground career. Never multiply
## base damage, ammo capacity, movement speed or firing rate by the pilot rank.
func set_ground(factors: Dictionary) -> bool:
	if not _sync(): return false
	for key in factors:
		if not GROUND.has(key) or not Contacts._numeric(factors[key]): return false
		if factors[key] != 1.0 and not is_equal_approx(factors[key], GROUND[key]): return false
	_ground = factors.duplicate()
	return true


func _factor(key: String) -> float:
	return _ground.get(key, 1.0)


## The caller already validated and paid the wand cast. Only decorate melee
## impacts for a bounded time. The world applies its own material reaction.
func coat(element: String, seconds: float) -> bool:
	if not _sync() or not _kit.has_wand() or _kit.in_range(): return false
	if element not in ["frost", "arc", "fire", "wind", "growth"]: return false
	if not is_finite(seconds) or seconds <= 0.0 or seconds > 30.0: return false
	_coat = element
	_coat_left = seconds
	return true


## External hit reaction, in seconds. Only interrupts combat, never walking,
## jumping, recovery by the world or personal navigation.
func stagger(seconds: float) -> bool:
	if not _sync() or not is_finite(seconds) or seconds <= 0.0 or seconds > 3.0: return false
	cancel()
	_stagger = maxf(_stagger, seconds * _factor("stagger_time"))
	return true


func _refuse(why: String) -> bool:
	reason = why
	return false


func _context(context: Dictionary, fresh: bool) -> bool:
	var zone: Variant = context.get("zone", ("range" if _kit.in_range() else "peace") if fresh else _zone)
	if not zone is String or zone not in ZONES or (_kit.in_range() and zone != "range"):
		return false
	for key: String in ["energy", "motion", "steady"]:
		if context.has(key) and (not Contacts._numeric(context[key]) or context[key] < 0.0):
			return false
	for key: String in ["aiming", "airborne", "held", "dashing", "sliding"]:
		if context.has(key) and not context[key] is bool: return false
	if _zone != zone:
		if not _zone.is_empty():
			cancel()
			_contacts.reset()
			_response = 0.0
		_zone = zone
		_ctx = {}
	if fresh: _ctx = {}
	for key: String in ["energy", "motion", "steady", "aiming", "airborne", "dashing", "sliding"]:
		if context.has(key): _ctx[key] = context[key]
	_ctx.zone = zone
	return true


func _stance(m: Dictionary) -> String:
	if m.energy > _ctx.get("energy", 0.0): return "energy"
	var airborne: bool = _ctx.get("airborne", false)
	if m.command in ["plunge", "air"] and not airborne: return "grounded"
	if m.command == "air" and _air_chain >= 3: return "landing"
	if m.command == "launch" and airborne: return "airborne"
	if m.command == "dash" and not (_ctx.get("dashing", false) or _ctx.get("sliding", false)):
		return "stride"
	if m.command == "riposte" and _response <= 0.0: return "parry"
	if m.mode in ["projectile", "return"] and not _contacts.has_room(): return "limit"
	return ""


func begin(command: String, context: Dictionary = {}) -> bool:
	reason = ""
	if not _sync(): return _refuse("owner")
	if _stagger > 0.0: return _refuse("stagger")
	var drawn_from_shot := false
	if not _move.is_empty():
		if context.has("zone") and context.zone != _zone: return _refuse("zone")
		if command == "quick" and _move.family == "ranged":
			# Stop the rest of a burst, even during the interval between shots.
			if _committed:
				_lock = maxf(_lock, _move.duration - _elapsed)
				_locked_gun = _id
			drawn_from_shot = true
			_interrupt_move()
		elif command in Catalog.DEFENSE and can_cancel():
			# A rejected block must not interrupt the reload of a ranged item.
			if command != "dodge" and _move.family != "melee": return _refuse("command")
			if _quick and command != "dodge": stay()
			_interrupt_move()
		elif command == "riposte" and _response > 0.0 and _parried:
			_interrupt_move()
		elif command in ["light", "primary", "heavy", "air", "plunge", "launch", "quick"]:
			if not _queue.is_empty() or _charging or _elapsed < _move.buffer_at or _move.mode != "sweep":
				return _refuse("busy")
			if command in ["air", "plunge"] and not _ctx.get("airborne", false):
				return _refuse("grounded")
			_queue = "light" if command == "quick" else command
			return true
		else:
			return _refuse("busy")
	if _locked() and not drawn_from_shot: return _refuse("recovery")
	if not _context(context, true): return _refuse("context")
	var quick := command == "quick" and Catalog.profile(_kit.current().sku).family != "melee"
	var id := _kit.quick_id() if quick else _kit.hand()
	var item := _kit.item(id)
	var actual := "light" if command == "quick" else command
	var chain := actual in ["primary", "light", "air"] and Catalog.profile(item.sku).family == "melee"
	var next := _combo % 3 + 1 if chain and _combo_left > 0.0 else 1
	var m := Catalog.move(item.sku, actual, next, 0.0, item.mods)
	if m.is_empty(): return _refuse("command")
	var why := _stance(m)
	if why != "": return _refuse(why)
	if quick and not _kit.start_quick(): return _refuse("changed")
	why = _kit.blocked(id, m)
	if why != "":
		if quick: _kit.finish_quick()
		return _refuse(why)
	_id = id
	_move = m
	_quick = quick
	_swing += 1
	_held = context.get("held", false)
	_charging = m.hold > 0.0 and (_held or actual == "charge")
	if actual == "riposte": _response = 0.0
	if not chain:
		_combo = 0
		_combo_left = 0.0
	_wear_penalty(item)
	return true


func _wear_penalty(item: Dictionary) -> void:
	if _move.mode == "sweep" and item.condition < 200:
		_move.power *= 0.85 + 0.15 * float(item.condition) / 200.0


func release() -> void:
	_held = false
	if _charging: _release_pending = true


func stay() -> bool:
	if not _sync() or not _quick: return false
	if not _kit.finish_quick(true): return false
	_generation = _kit.generation()
	_quick = false
	return true


func can_cancel() -> bool:
	return _move.is_empty() or _charging or _move.mode == "reload" or _elapsed >= _move.cancel_at


func _reset_action() -> void:
	_move = {}
	_id = ""
	_held = false
	_charging = false
	_release_pending = false
	_hold_time = 0.0
	_elapsed = 0.0
	_round = 0
	_seen = {}
	_quick = false
	_committed = false
	_parried = false
	_queue = ""


func _interrupt_move() -> void:
	if _quick: _kit.finish_quick()
	_reset_action()
	_combo = 0
	_combo_left = 0.0


func cancel() -> void:
	# Forced interruptions (menu, boarding, loss of control) never refund a
	# release, reset overheat or bypass the committed weapon's remaining delay.
	if not _move.is_empty() and _committed and _move.mode not in Catalog.DEFENSE:
		_lock = maxf(_lock, _move.duration - _elapsed)
		_locked_gun = ""
	_interrupt_move()
	_contacts.interrupt()
	_response = 0.0


func _locked() -> bool:
	return _lock > 0.0 and (_locked_gun == "" or _kit.hand() == _locked_gun)


func _phase() -> String:
	if _stagger > 0.0: return "stagger"
	if _move.is_empty(): return "recovery" if _locked() else "idle"
	if _charging: return "charge"
	if _move.mode == "reload": return "reload"
	if _elapsed < _move.windup: return "windup"
	if _elapsed < _move.windup + _move.active or _streaming(): return "active"
	return "recovery"


func state() -> Dictionary:
	_sync()
	var ready := not _move.is_empty()
	return {
		"phase":_phase(), "id":_id, "swing":_swing, "elapsed":_elapsed,
		"charge":_hold_time / _move.hold if ready and _move.hold > 0.0 else 0.0,
		"move":_move.duplicate(true), "queued":_queue, "step":_combo,
		"quick":_quick, "riposte":_response, "recoil":_recoil, "lock":_lock, "stagger":_stagger,
		"coating":_coat, "coat_left":_coat_left,
		"can_cancel":can_cancel(), "reason":reason, "zone":_zone
	}


func _streaming() -> bool:
	return _held and _move.mode in ["auto", "beam", "block"]


func defend(angle_deg: float, power: float) -> Dictionary:
	if not _sync() or not is_finite(angle_deg) or not is_finite(power) or power <= 0.0:
		return {"ok":false, "reason":"invalid"}
	var miss := {"ok":false, "reason":"timing", "received":power}
	if _phase() != "active": return miss
	if _move.mode == "dodge": return {"ok":true, "reaction":"evade", "received":0.0}
	var counter: bool = _move.effect in COUNTERS
	if _move.mode not in ["block", "parry"] and not counter: return miss
	var arc: float = 122.0 if counter else _move.arc
	if absf(angle_deg) > arc * 0.5: return {"ok":false, "reason":"angle", "received":power}
	if (_move.mode == "parry" or counter) and _elapsed <= _move.windup + _move.parry and not _parried:
		_parried = true
		_response = 0.45 * _factor("parry_window")
		return {"ok":true, "reaction":"parry", "received":0.0, "reflect":_move.effect == "reflect"}
	if _move.mode == "parry": return miss
	return {"ok":true, "reaction":"block", "received":power * (1.0 - _move.guard)}


func contact(token: int, target: Dictionary) -> Dictionary:
	if not _sync(): return {"ok":false, "reason":"owner"}
	return _contacts.contact(token, target)


func consume_mark(id: String, effect: String) -> bool:
	return _sync() and _contacts.consume_mark(id, effect)


func _base_event(kind: String) -> Dictionary:
	return {
		"kind":kind, "id":_id, "sku":_move.sku, "swing":_swing, "zone":_zone,
		"effect":_move.effect, "step":_move.step, "mode":_move.mode,
		"aiming":_ctx.get("aiming", false), "airborne":_ctx.get("airborne", false),
		"coating":_coat if _move.family == "melee" and _move.sku != "hands" else ""
	}


func _fire(events: Array[Dictionary], after: float) -> void:
	var item := _kit.current()
	var m := _move.duplicate()
	var motion := clampf(_ctx.get("motion", 0.0), 0.0, 1.0)
	var steady := clampf(_ctx.get("steady", 0.0), 0.0, 1.0)
	var aim: bool = _ctx.get("aiming", false)
	var precise: bool = m.sku in ["sniper", "marksman", "rail"]
	var sway := (1.0 + motion * (3.0 if precise else 0.8)) * _factor("aim_sway")
	if not aim and precise: sway *= 2.8
	if aim: sway *= 0.7 - 0.43 * steady
	if _ctx.get("airborne", false): sway *= 1.85
	if item.condition < 200: sway *= 1.35
	var scatter: float = m.spread * sway + _recoil * 0.13
	# Keep the kit's aimed web and Prism selections on the actual reticle.
	if aim and m.sku in ["pulse", "prism"]: scatter = 0.0
	var impulse: float = m.recoil * (0.78 if aim else 1.0)
	_recoil = minf(12.0, _recoil + impulse)
	for pellet in int(m.pellets):
		var e := _base_event("shot")
		var phase := float(_swing * 13 + _round * 7 + pellet) * 2.39996
		var radius := 0.0 if m.pellets > 1 and pellet == 0 else scatter * (0.55 + 0.4 * absf(sin(phase * 3.0)))
		e.offset = Vector2(cos(phase), sin(phase)) * radius
		e.pellet = pellet
		e.round = _round
		e.recoil = impulse if pellet == 0 else 0.0
		e.zoom = m.zoom if aim else 1.0
		e.reach = m.reach
		e.speed = m.speed
		e.gravity = m.gravity
		e.spread = scatter
		e.last = item.ammo == 0 and m.cost > 0
		e.heat = item.heat
		e.feedback = clampf(impulse / 5.0, 0.08, 1.0) if pellet == 0 else 0.0
		_contacts.shot(m, e, after)
		events.append(e)


func _commit(events: Array[Dictionary], after: float) -> bool:
	var problem := _stance(_move)
	if problem == "parry" and _move.command == "riposte":
		# The response window was spent at the start of this counter.
		problem = ""
	if problem.is_empty(): problem = _kit._release(_id, _move)
	if not problem.is_empty():
		reason = problem
		var stop := _base_event("stop")
		stop.reason = reason
		events.append(stop)
		return false
	_committed = true
	_round += 1
	var event := _base_event("release")
	event.energy = _move.energy
	event.ammo_cost = _move.cost
	event.round = _round
	event.stride = _move.stride
	event.hand = _move.hand
	event.charge = _move.charge
	if _move.mode == "reload":
		event.kind = "reload"
		event.ammo = _kit.current().ammo
	elif _move.mode in Catalog.DEFENSE:
		event.kind = "guard"
	elif _move.family == "melee" and _move.command in ["primary", "light", "air"]:
		_combo = _move.step
		_combo_left = maxf(0.0, _move.active + _move.recovery + 0.4 - after)
		if _move.command == "air": _air_chain += 1
	events.append(event)
	if _move.mode not in Catalog.DEFENSE and _move.mode not in ["sweep", "reload"]:
		_fire(events, after)
	return true


func _finish(events: Array[Dictionary]) -> void:
	var quick := _quick
	var queued := _queue if _committed else ""
	var end := _base_event("ready")
	_reset_action()
	var continued := false
	if not queued.is_empty():
		continued = begin(queued, _ctx.duplicate())
		if not continued:
			var stopped := end.duplicate()
			stopped.kind = "stop"
			stopped.reason = reason
			events.append(stopped)
	if quick:
		_kit.finish_quick(continued)
		_generation = _kit.generation()
		end.kind = "stay" if continued else "return"
	elif continued:
		end.kind = "chain"
	end.hand = _kit.hand()
	events.append(end)


func _cool(dt: float) -> void:
	if dt <= 0.0: return
	_kit.cool(dt)
	_recoil = maxf(0.0, _recoil - dt * 9.0 / _factor("recoil_time"))


func advance(dt: float, context: Dictionary = {}) -> Array[Dictionary]:
	var events: Array[Dictionary] = []
	if not _sync() or not is_finite(dt) or dt <= 0.0: return events
	if not _context(context, _zone.is_empty()):
		cancel()
		reason = "context"
		return events
	_contacts.tick(dt)
	_lock = maxf(0.0, _lock - dt)
	_stagger = maxf(0.0, _stagger - dt)
	_response = maxf(0.0, _response - dt)
	_combo_left = maxf(0.0, _combo_left - dt)
	if _combo_left <= 0.0: _combo = 0
	_coat_left = maxf(0.0, _coat_left - dt)
	if _coat_left <= 0.0: _coat = ""
	if not _ctx.get("airborne", false): _air_chain = 0
	if _charging:
		if _release_pending:
			var item := _kit.current()
			_move = Catalog.move(item.sku, _move.command, _move.step, _hold_time / _move.hold, item.mods)
			_wear_penalty(item)
			_charging = false
		else:
			_hold_time = minf(_move.hold, _hold_time + dt)
	if _move.is_empty() or _charging:
		_cool(dt)
		_contacts.fly(events)
		return events
	var previous := _elapsed
	_elapsed += dt
	var cooled := previous
	# Resolve every crossed release in order, even on a long frame. A held
	# action ends at depletion or overheat. A fresh press is needed to resume.
	while _round < _move.rounds or _streaming():
		if _round > 0 and _move.interval <= 0.0: break
		var at: float = _move.windup + _round * _move.interval
		if at > _elapsed: break
		_cool(at - cooled)
		cooled = at
		if not _commit(events, _elapsed - at):
			_held = false
			_queue = ""
			if not _committed:
				_finish(events)
			else:
				_move.duration = minf(_move.duration, at + _move.recovery)
				_move.rounds = _round
			break
		if _move.mode in ["auto", "beam"]:
			_move.duration = at + _move.active + _move.recovery
	_cool(previous + dt - cooled)
	if not _move.is_empty():
		if _move.mode == "sweep" and _committed:
			var start := clampf((previous - _move.windup) / _move.active, 0.0, 1.0)
			var end := clampf((_elapsed - _move.windup) / _move.active, 0.0, 1.0)
			if end > start:
				var sweep := _base_event("sweep")
				_contacts.sweep(_move, sweep, start, end, _seen)
				events.append(sweep)
		if _move.mode == "block" and _held:
			_elapsed = minf(_elapsed, _move.windup + _move.active - 0.001)
		if _elapsed >= _move.duration and not _streaming():
			_finish(events)
	_contacts.fly(events)
	return events
