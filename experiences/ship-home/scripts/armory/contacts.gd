# SPDX-License-Identifier: GPL-3.0-or-later
extends RefCounted
## Single-tick collision permits and short-lived projectiles. The world supplies
## ordered, authoritative intersections; no discovery, aiming, poses or rewards.
const Catalog = preload("catalog.gd")
const MAX_FLIGHTS := 24
const MAX_CONTACTS := 32
const MAX_MARKS := 48
const MATERIALS := ["metal", "wood", "stone", "cloth", "glass", "water", "soil", "shell", "field"]
const WORK := {
	"pulse":["web"], "surge":["web", "seal"], "prism":["node"], "trace":["node"],
	"harvest":["brush"], "gather":["brush"], "fracture":["brittle"], "cleave":["brush"],
	"latch":["handle"], "anchor":["anchor", "handle"], "thread":["anchor"], "beacon":["anchor"],
	"tag":["sample"], "pin":["node"], "bridge":["circuit"], "disrupt":["circuit"],
	"repel":["loose"], "lift":["loose"], "weld":["seam"], "track":["node"],
	"seed":["soil", "wet_wall"], "shove":["loose"], "finish":["web", "node"]
}
var _next := 0
var _windows: Dictionary = {}
var _flights: Array[Dictionary] = []
var _marks: Dictionary = {}
var _time := 0.0


func reset() -> void:
	interrupt()
	_marks.clear()
	_time = 0.0


func interrupt() -> void:
	_windows.clear()
	_flights.clear()


func tick(seconds: float) -> void:
	_windows.clear()
	_time += seconds
	for id: String in _marks.keys():
		if _marks[id] <= _time: _marks.erase(id)


func consume_mark(id: String, effect: String) -> bool:
	if effect not in ["arc", "breaker", "surge", "fall"] or not _marks.has(id): return false
	_marks.erase(id)
	return true


func _ticket(m: Dictionary, event: Dictionary, touched: Dictionary, path: Dictionary = {}) -> void:
	_next += 1
	event.token = _next
	_windows[_next] = {"m":m, "event":event.duplicate(), "touched":touched, "path":path}


func sweep(m: Dictionary, event: Dictionary, start: float, end: float, touched: Dictionary) -> void:
	event.kind = "sweep"
	event.start = start
	event.end = end
	event.from = Catalog.curve(m, start)
	event.to = Catalog.curve(m, end)
	_ticket(m, event, touched)


func has_room() -> bool:
	return _flights.size() < MAX_FLIGHTS


func shot(m: Dictionary, event: Dictionary, after: float) -> void:
	event.kind = "shot"
	if m.mode not in ["projectile", "return"]:
		_ticket(m, event, {})
		return
	# The launch event is visual only. The muzzle frame belongs to the world.
	_next += 1
	event.path = _next
	event.token = 0
	_flights.append({
		"m":m, "origin":event.duplicate(), "stopped":false, "out":{}, "back":{},
		"age":0.0, "start":_time - after
	})


func fly(events: Array[Dictionary]) -> void:
	for flight: Dictionary in _flights.duplicate():
		if flight.stopped:
			_flights.erase(flight)
			continue
		var m: Dictionary = flight.m
		var apex: float = m.reach / m.speed
		var finish := apex * (2.0 if m.mode == "return" else 1.0)
		var end := minf(finish, _time - flight.start)
		# Split at the turn even on a slow frame. Never sweep the chord between
		# adjacent legs, which would miss a wall inserted along the return path.
		while flight.age < end:
			var back: bool = flight.age >= apex
			var limit := end if back else minf(end, apex)
			if m.gravity > 0.0: limit = minf(limit, flight.age + 0.08)
			var event: Dictionary = flight.origin.duplicate()
			event.kind = "flight"
			event.back = back
			event.from = Catalog.trajectory(m, flight.age)
			event.to = Catalog.trajectory(m, limit)
			event.start = absf(event.from.z)
			event.end = absf(event.to.z)
			_ticket(m, event, flight.back if back else flight.out, flight)
			events.append(event)
			flight.age = limit
		if end >= finish: _flights.erase(flight)


static func _numeric(value: Variant) -> bool:
	return (value is int or value is float) and is_finite(value)


static func _sweep_check(m: Dictionary, e: Dictionary, distance: float, angle: float, height: float) -> String:
	var a: float = m.side * m.arc * (smoothstep(0.0, 1.0, e.start) - 0.5)
	var b: float = m.side * m.arc * (smoothstep(0.0, 1.0, e.end) - 0.5)
	if angle < minf(a, b) - 6.0 or angle > maxf(a, b) + 6.0: return "angle"
	var edge := maxf(e.from.length(), e.to.length())
	if e.start <= 0.5 and e.end >= 0.5: edge = m.reach
	if distance > edge + 0.08: return "timing"
	if height < minf(e.from.y, e.to.y) - m.height or height > maxf(e.from.y, e.to.y) + m.height:
		return "height"
	return ""


static func _permission(m: Dictionary, zone: String, target: Dictionary) -> String:
	if not target.get("clear") is bool or not target.clear: return "blocked"
	if not target.get("allowed") is bool or not target.allowed: return "denied"
	if not target.get("kind") is String: return "target"
	match target.kind:
		"dummy":
			if zone != "range": return "zone"
		"hostile":
			if zone != "field": return "zone"
		"rival":
			if zone != "arena" or not target.get("consent") is bool or not target.consent:
				return "consent"
		"object":
			if zone == "range" and (not target.get("practice") is bool or not target.practice):
				return "protected"
			if not WORK.has(m.effect) or not target.get("tag") is String or target.tag not in WORK[m.effect]:
				return "incompatible"
			if target.tag == "loose":
				if not _numeric(target.get("mass")) or target.mass <= 0 or target.mass > 24:
					return "mass"
		_: return "protected"
	if m.effect == "finish" and target.kind != "object":
		if not target.get("stunned") is bool or not target.stunned: return "stance"
	if m.effect == "pin" and target.kind not in ["dummy", "object"]:
		if not target.get("weak") is bool or not target.weak: return "weak_point"
	return ""


static func _reject(reason: String) -> Dictionary:
	return {"ok":false, "reason":reason}


func contact(token: int, target: Dictionary) -> Dictionary:
	if not _windows.has(token): return _reject("expired")
	var window: Dictionary = _windows[token]
	var m: Dictionary = window.m
	var e: Dictionary = window.event
	var flight: Dictionary = window.path
	if not flight.is_empty() and flight.stopped: return _reject("blocked")
	var denied := _permission(m, e.zone, target)
	if not denied.is_empty():
		# A stopped projectile cannot pass through a bystander to a later hit.
		if not flight.is_empty(): flight.stopped = true
		if e.kind != "sweep": _windows.erase(token)
		return _reject(denied)
	if not target.get("id") is String or target.id.is_empty() or target.id.length() > 128:
		return _reject("target")
	var id: String = target.id
	if window.touched.has(id): return _reject("duplicate")
	if window.touched.size() >= MAX_CONTACTS: return _reject("limit")
	for key: String in ["distance", "angle", "height"]:
		if not _numeric(target.get(key)): return _reject("geometry")
	var distance: float = target.distance
	var angle: float = target.angle
	var height: float = target.height
	if distance < m.near or distance > m.reach: return _reject("range")
	if e.kind == "sweep":
		var why := _sweep_check(m, e, distance, angle, height)
		if why != "": return _reject(why)
	else:
		# Angle and height here are residuals from the actual ray/path, not
		# from the pilot's horizontal look vector or the target's pivot.
		if absf(angle) > 2.0 or absf(height) > 0.35: return _reject("line")
		if e.kind == "flight" and (distance < minf(e.start, e.end) - 0.01 or distance > maxf(e.start, e.end) + 0.01):
			return _reject("timing")
	for key: String in ["shield", "armor"]:
		if not _numeric(target.get(key, 0)) or target.get(key, 0) < 0: return _reject("defense")
	var shield: float = target.get("shield", 0.0)
	var armor: float = target.get("armor", 0.0)
	var result := Catalog.impact(m, distance, shield, armor, _marks.has(id))
	if result.is_empty(): return _reject("range")
	if result.discharged: _marks.erase(id)
	if m.marks:
		if not _marks.has(id) and _marks.size() >= MAX_MARKS: _marks.erase(_marks.keys()[0])
		_marks[id] = _time + m.status_time
	if m.sku == "ion" and target.get("material", "") in ["cloth", "wood", "shell"]:
		result.health_loss *= 0.25
		result.status_time = 0.0
	if target.get("heavy") is bool and target.heavy and result.lift > 0.0:
		result.lift = 0.0
		result.stagger *= 1.3
	if target.kind == "object":
		result.health_loss = 0.0
		result.shield_loss = 0.0
	window.touched[id] = true
	if e.kind != "sweep":
		_windows.erase(token)
		if not flight.is_empty() and m.mode != "return": flight.stopped = true
	var surface := "field" if shield > 0.0 else "cloth"
	if shield <= 0.0 and target.get("material") in MATERIALS: surface = target.material
	result.merge({
		"ok":true, "reason":"", "id":id, "sku":m.sku, "instance":e.id, "zone":e.zone,
		"aiming":e.aiming, "step":m.step, "surface":surface, "coating":e.coating,
		"feedback":clampf((result.shield_loss + result.health_loss) / 48.0, 0.12, 1.0),
		"mark":m.marks, "training":e.zone == "range", "swing":e.swing
	})
	return result
