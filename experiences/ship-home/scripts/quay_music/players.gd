# SPDX-License-Identifier: GPL-3.0-or-later
extends RefCounted
## ShipSound is the parent of every player, so Home and focus suspension
## reach them synchronously. No second listener and no edits to the buses.
const Bank = preload("bank.gd")
const FX_LIMIT := 5
const AIR_LIMIT := 4
const FX_BUDGET := .94
const AIR_BUDGET := .33
const MAX_PENDING := 10
const DETUNE := [1., .982, 1.027, .991, 1.012, .976, 1.018]


class Point extends AudioStreamPlayer3D:
	var key := ""
	var role := ""
	var source := Vector3.INF
	var radius := 0.
	var gain := 0.
	var goal := 0.
	var level := 0.
	var until := 0.
	var retiring := false

	func _init() -> void:
		process_mode = PROCESS_MODE_PAUSABLE
		attenuation_model = ATTENUATION_DISABLED
		max_db = 0.
		finished.connect(clear)

	func _notification(what: int) -> void:
		if what in [NOTIFICATION_APPLICATION_FOCUS_OUT, NOTIFICATION_WM_WINDOW_FOCUS_OUT,
				NOTIFICATION_PAUSED, NOTIFICATION_EXIT_TREE]:
			clear()

	func clear() -> void:
		if stream:
			stop()
			stream = null
		key = ""
		role = ""
		gain = 0.
		goal = 0.
		level = 0.
		retiring = false


var bank := Bank.new()
var starts: Dictionary = {}
var details: Dictionary = {}
var dropped := 0
var _parent: Node
var _points: Array[Point] = []
var _waiting: Array[Dictionary] = []
var _last := {}
var _clock := 0.
var _ears: Node3D


func bind(mix: Node, ears: Node3D) -> void:
	_parent = mix
	_ears = ears


static func attenuation(distance: float, radius: float) -> float:
	if not is_finite(distance) or distance >= radius or radius <= 0.:
		return 0.
	var d := maxf(0., distance - 1.8) / (radius * .204)
	return (1. - smoothstep(.55 * radius, radius, distance)) / sqrt(1. + d * d)


func _near(at: Vector3, radius: float) -> bool:
	return at == Vector3.INF or (at.is_finite() and is_instance_valid(_ears) and
			_ears.global_position.distance_squared_to(at) < radius * radius)


func _find(key: String) -> Point:
	for p in _points:
		if p.key == key:
			return p
	return null


func _free(bus: StringName) -> Point:
	var live := 0
	var slot: Point
	for p in _points:
		if not p.stream:
			slot = p
		elif p.bus == bus:
			live += 1
	if live >= (FX_LIMIT if bus == &"Effects" else AIR_LIMIT):
		return null
	if not slot:
		if _points.size() == FX_LIMIT + AIR_LIMIT:
			return null
		slot = Point.new()
		_parent.add_child(slot)
		_points.append(slot)
	slot.bus = bus
	return slot


func _start(key: String, role: String, at: Vector3, radius: float, gain: float,
		pitch: float, bus: StringName) -> void:
	var p := _free(bus)
	if not p:
		dropped += 1
		return
	var tally := details if bus == &"Ambience" else starts
	var n: int = tally.get(key, 0)
	var fixed := role in ["bed", "pull"] or key in ["beam", "capsule", "stabilize", "lid", "cradle", "unseal"]
	p.key = key
	p.role = role
	p.source = at
	p.radius = radius
	p.goal = gain
	p.gain = 0. if role == "bed" or key == "beam" else gain
	p.until = _clock + .14
	p.pitch_scale = clampf(pitch * (1. if fixed else float(DETUNE[n % DETUNE.size()])), .72, 1.28)
	p.global_position = _ears.global_position if at == Vector3.INF else at
	p.volume_db = -96.
	p.stream = bank.clips[key]
	p.play()
	tally[key] = n + 1


# A fixed physical event may wait briefly for a cold render. Never replay a
# backlog of impacts after an interruption. Ignore the pellets of a volley
# arriving together, but leave room for each 85 ms round of a real burst.
func submit(key: String, role: String, at: Vector3, radius: float, gain: float, pitch: float) -> bool:
	if not _near(at, radius) or not is_finite(gain) or gain <= 0. or not is_finite(pitch):
		return false
	var tag := "surface" if key.begins_with("hit_") else key
	var gap := .064 if tag == "surface" else (.048 if role == "arm" else .078)
	if _clock - float(_last.get(tag, -1.)) < gap:
		dropped += 1
		return false
	_last[tag] = _clock
	if key == "beam":
		var held := _find(key)
		if held and not held.retiring:
			held.until = _clock + .14
			held.source = at
			held.goal = gain
			held.pitch_scale = lerpf(held.pitch_scale, pitch, .27)
			return true
	if key in ["capsule", "stabilize"] and _find(key):
		return false
	# Coalesce cold repeats too. Only the newest round can still match the
	# visible motion when its clip arrives.
	for i in range(_waiting.size() - 1, -1, -1):
		if _waiting[i].tag == tag:
			_waiting.remove_at(i)
			dropped += 1
	if _waiting.size() >= MAX_PENDING:
		dropped += 1
		return false
	bank.request(key, true)
	bank.advance()
	_waiting.append({"tag":tag, "key":key, "role":role, "at":at, "radius":radius,
			"gain":gain, "pitch":pitch, "expires":_clock + (.24 if role == "scene" else .124)})
	return true


func _dispatch() -> void:
	var i := 0
	var pending_strike := false
	while i < _waiting.size():
		var e := _waiting[i]
		if _clock > e.expires or not _near(e.at, e.radius):
			dropped += 1
		elif not bank.clips.has(e.key) or (pending_strike and e.role in ["hit", "fitting"]):
			if e.role == "arm":
				pending_strike = true
			i += 1
			continue
		elif e.key == "beam" and _find("beam"):
			_find("beam").until = _clock + .14
		else:
			var bus := &"Ambience" if e.role == "detail" else &"Effects"
			_start(e.key, e.role, e.at, e.radius, e.gain, e.pitch, bus)
		_waiting.remove_at(i)


func bed(key: String, at: Vector3, radius: float, gain: float, pitch: float) -> void:
	if gain <= 0. or not _near(at, radius):
		return
	if not bank.clips.has(key):
		bank.request(key)
		return
	var p := _find(key)
	if p:
		p.source = at
		p.goal = gain
		p.pitch_scale = pitch
	else:
		_start(key, "bed", at, radius, gain, pitch, &"Ambience")


func _level(p: Point, dt: float) -> void:
	var bed_voice := p.role == "bed"
	var beam := p.key == "beam"
	if p.retiring or (beam and _clock > p.until):
		p.goal = 0.
	if bed_voice or beam or p.retiring:
		var rate := 38. if p.retiring or beam else 5.4
		p.gain = lerpf(p.gain, p.goal, 1. - exp(-dt * rate))
		if p.goal <= 0. and p.gain < .001:
			p.clear()
			return
	if bed_voice:
		p.goal = 0. # Only a fresh location sample can renew this bed.
	var hand := p.source == Vector3.INF
	var ear := _ears.global_transform
	p.global_position = ear.origin - ear.basis.z * .35 if hand else p.source
	var distance := ear.origin.distance_to(p.global_position)
	var far := smoothstep(1.5, p.radius, distance)
	p.attenuation_filter_cutoff_hz = lerpf(4580., 1750., far)
	p.attenuation_filter_db = -15. * far
	p.panning_strength = .18 if hand else .68 + .77 * smoothstep(.8, 5., distance)
	p.level = p.gain * attenuation(distance, p.radius)


func mix(dt: float, trim: float) -> void:
	_dispatch()
	var air := 0.
	var fx := 0.
	for p in _points:
		if p.stream:
			_level(p, dt)
			if p.bus == &"Ambience":
				air += p.level
			else:
				fx += p.level
	# Bound the *sum* of gains, even for coherent equal-phase impacts.
	var ambience := trim * AIR_BUDGET / maxf(AIR_BUDGET, air)
	var effects := trim * FX_BUDGET / maxf(FX_BUDGET, fx)
	for p in _points:
		if p.stream:
			var amount := ambience if p.bus == &"Ambience" else effects
			p.volume_db = linear_to_db(maxf(.00001, p.level * amount))
	_clock += dt


func silence(roles: Array = [], fade := false) -> void:
	for i in range(_waiting.size() - 1, -1, -1):
		if roles.is_empty() or _waiting[i].role in roles:
			_waiting.remove_at(i)
	for p in _points:
		if is_instance_valid(p) and p.stream and (roles.is_empty() or p.role in roles):
			if fade:
				p.retiring = true
			else:
				p.clear()
	if roles.is_empty():
		_last.clear()


func pending() -> int:
	return _waiting.size()


func active() -> int:
	var count := 0
	for p in _points:
		if is_instance_valid(p) and p.stream:
			count += 1
	return count


func reset() -> void:
	silence()
	_clock = 0.
	dropped = 0
	starts.clear()
	details.clear()
	bank.forget_requests()


func drop() -> void:
	reset()
	for p in _points:
		if is_instance_valid(p):
			p.queue_free()
	_points.clear()
	bank.drop()
	_parent = null
	_ears = null
