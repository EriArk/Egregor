# SPDX-License-Identifier: GPL-3.0-or-later
extends RefCounted
## Local pilot only. ShipSound owns stride, landing, surface and presentation time.
const ROOT := "res://assets/audio/soles/"
const MATERIALS := ["grass", "leaves", "sand", "basalt", "water",
		"timber", "copper", "ship", "stone", "glass"]
const RATE := 24000
const BYTES_PER_MS := 48
# Six heel rolls, three soft placements, three two-foot landings.
const GROUND_MS := [272, 272, 272, 272, 272, 272, 312, 312, 312, 448, 448, 448]
# Sleeve and strap, weighted buckle, water leaving the tread, grains breaking free.
const DETAIL_MS := [196, 196, 196, 196, 196, 196, 328, 328, 328, 212, 212, 212, 212, 212, 212]


class Voice extends AudioStreamPlayer3D:
	func _init() -> void:
		process_mode = PROCESS_MODE_PAUSABLE
		bus = &"Effects"
		attenuation_model = ATTENUATION_DISABLED
		attenuation_filter_cutoff_hz = 3620.
		finished.connect(clear)

	func clear() -> void:
		if stream:
			stop()
			stream = null

	func _notification(what: int) -> void:
		if what in [NOTIFICATION_PAUSED, NOTIFICATION_APPLICATION_FOCUS_OUT,
				NOTIFICATION_WM_WINDOW_FOCUS_OUT, NOTIFICATION_EXIT_TREE]:
			clear()

	func hit(clip: AudioStreamWAV, at: Vector3, channel: StringName, distance: float,
			db: float, pitch: float) -> void:
		clear()
		var far := smoothstep(1.7, 9., distance)
		attenuation_filter_db = -17.*far
		panning_strength = .56 + .59*far
		global_position = at
		bus = channel
		volume_db = db
		pitch_scale = pitch
		stream = clip
		play()


var _mix
var _home
var _rng := RandomNumberGenerator.new()
var _contacts: Array[Voice] = []
var _detail: Voice
var _cursor := 0
var _bank := {}
var _recent := ""
var _wear: Array[AudioStreamWAV] = []
var _history := {}
var _side := 0
var _last := -INF
var _next := -INF
var _rustle := -INF
var _residue := ["", ""]
var _when := [-INF, -INF]
var _where := [Vector3.ZERO, Vector3.ZERO]


func bind(ship_sound, host) -> void:
	drop()
	_mix = ship_sound
	_home = host
	_rng.seed = 0x51d35


func _open() -> void:
	# Direct children participate in ShipSound.suspend(). No physics or frame loop.
	for i in 3:
		var p := Voice.new()
		p.name = "Contact%d" % i
		_mix.add_child(p)
		_contacts.append(p)
	_detail = Voice.new()
	_detail.name = "BootDetail"
	_mix.add_child(_detail)


func _read(key: String, lengths: Array) -> Array[AudioStreamWAV]:
	var clips: Array[AudioStreamWAV] = []
	var path := ROOT + key + ".wav"
	if not ResourceLoader.exists(path):
		return clips
	var source := load(path) as AudioStreamWAV
	if not source or source.stereo or source.mix_rate != RATE or source.format != AudioStreamWAV.FORMAT_16_BITS:
		return clips
	var raw := source.data
	var offset := 0
	for ms: int in lengths:
		var end := offset + ms*BYTES_PER_MS
		if end > raw.size():
			return []
		var clip := AudioStreamWAV.new()
		clip.format = AudioStreamWAV.FORMAT_16_BITS
		clip.mix_rate = RATE
		clip.data = raw.slice(offset, end)
		clips.append(clip)
		offset = end
	if offset != raw.size():
		clips.clear()
	return clips


func _ground(key: String) -> Array[AudioStreamWAV]:
	# Keep both sides of a boundary. An already playing tail owns its own clip.
	if not _bank.has(key):
		if _bank.size() == 2:
			var keys := _bank.keys()
			_bank.erase(keys[1] if keys[0] == _recent else keys[0])
		_bank[key] = _read(key, GROUND_MS)
	_recent = key
	return _bank[key]


func _choose(key: String, first: int, count: int) -> int:
	# Exclude the preceding placement of either foot, also on terrain re-entry.
	var group := key + str(first)
	var previous: Array = _history.get(group, [])
	var pick := _rng.randi_range(0, count-1)
	while pick in previous:
		pick = (pick+1) % count
	previous.append(pick)
	if previous.size() > (2 if count == 6 else 1):
		previous.pop_front()
	_history[group] = previous
	return first + pick


func _allowed() -> bool:
	if not is_instance_valid(_mix) or not is_instance_valid(_home):
		return false
	if not _mix.enabled or _mix.silent or not _mix.is_inside_tree() or _mix.is_queued_for_deletion():
		return false
	if _home.paused or _home.suspended_for_focus or _home.closing or _home.transit_locked \
			or _home.is_queued_for_deletion() or _mix.get_tree().paused:
		return false
	if _mix.values.get("Effects", 0) <= 0 or _mix.values.get("Game volume", 0) <= 0:
		return false
	var bus := AudioServer.get_bus_index(&"Effects")
	return bus > 0 and not AudioServer.is_bus_mute(bus) and not AudioServer.is_bus_mute(0)


func _priority() -> float:
	if _mix.duck > 0. or _mix.danger > 0.:
		return -10.
	var radio = _home.flight.landing.radio
	if _home.flight.avionics.receiver.playing or _home.companion.voice.busy() \
			or (radio and (radio.pending or radio.player.playing)) or _mix.soundings.replaying() \
			or (_home.frontier.active and _home.frontier.conversation.active()):
		return -7.
	return 0.


func _carry(key: String, at: Vector3, now: float, land: bool) -> String:
	# A wet sole can print once on the next dry floor. Each foot remembers
	# its own last support, never across a long stop, transfer or large jump.
	var old := ""
	if now - _when[_side] < 1.8 and at.distance_squared_to(_where[_side]) < 25.:
		old = _residue[_side]
	var deposit := "wet" if key == "water" else ("grit" if key in ["sand", "basalt"] else "")
	_residue[_side] = deposit
	_when[_side] = now
	_where[_side] = at
	if land:
		_residue[1-_side] = deposit
		_when[1-_side] = now
		_where[1-_side] = at
	return old if not land and old != deposit and deposit != "wet" else ""


func _accent(mark: String, at: Vector3, distance: float, db: float, pitch: float,
		now: float, land: bool, crouch: bool) -> void:
	if distance >= 5.6:
		return
	var first := 6 if land else 0
	var trim := -11. if land else -13.
	if not mark.is_empty():
		first = 9 if mark == "wet" else 12
		trim = -8. if first == 9 else -11.
	elif not land and (crouch or now < _rustle or _rng.randf() > .65):
		return
	if _wear.is_empty():
		_wear = _read("detail", DETAIL_MS)
	if _wear.is_empty():
		return
	var pick := _choose("detail", first, 6 if first == 0 else 3)
	_rustle = now + _rng.randf_range(.36, .79)
	var pos: Vector3 = at + _home.walker.global_basis.y.normalized()*.68 if first < 9 else at
	var level := db + trim + _rng.randf_range(-1.4, .74) - 9.*smoothstep(1.7, 5.6, distance)
	_detail.hit(_wear[pick], pos, &"Effects", distance, level, pitch*_rng.randf_range(.94, 1.06))


func play(material: String, land: bool, crouch: bool, speed: float) -> void:
	if not _allowed():
		hush()
		return
	var now: float = _mix.time
	if not is_finite(now) or not is_finite(speed) or speed < 0.:
		return
	if now < _last:
		hush()
	if now < _next:
		return
	var w = _home.walker
	var ears = _mix.spatial.ears
	if not is_instance_valid(w) or not w.is_inside_tree() or not is_instance_valid(ears) or not ears.is_inside_tree():
		hush()
		return
	# The pilot's visible model faces +Z. Keep offset and height in the
	# pilot's frame even on a rotated world. Never move the game's listener.
	var right: Vector3 = -w.visual.global_basis.x if is_instance_valid(w.visual) else w.global_basis.x
	var offset := (.036 if land else .102) * (1. if _side else -1.)
	var at: Vector3 = w.global_position + w.global_basis.y.normalized()*.045 + right.normalized()*offset
	var d := at.distance_to(ears.global_position)
	if not is_finite(d) or d >= 14.:
		hush()
		return
	var key := material if material in MATERIALS else "stone"
	var clips := _ground(key)
	if clips.is_empty():
		return
	if _contacts.is_empty():
		_open()
	var pace := smoothstep(.6, 7.4, speed)
	var db := lerpf(-11.4, -9.1, pace)
	var pitch := lerpf(.964, 1.041, pace)
	if land:
		var force := smoothstep(4., 11., speed)
		db = lerpf(-8., -5.6, force) - (2.7 if crouch else 0.)
		pitch = lerpf(.995, .902, force)
	elif crouch:
		db = -15.4
		pitch = .946
	db += _rng.randf_range(-.77, .77) + (.21 if _side else -.21)
	pitch *= _rng.randf_range(.971, 1.029) * (1.012 if _side else .988)
	var excess := maxf(0., d-1.6)
	db += linear_to_db(maxf(.0001, (1. - smoothstep(5., 14., d))/(1. + .092*excess*excess)))
	var trim := _priority()
	var bus := &"Engineering" if key == "ship" and _mix.spatial.room.engineering(_home) else &"Effects"
	var first := 9 if land else (6 if crouch else 0)
	var clip := clips[_choose(key, first, 6 if first == 0 else 3)]
	_contacts[_cursor].hit(clip, at, bus, d, db+trim, pitch)
	_cursor = (_cursor + 1) % _contacts.size()
	var mark := _carry(key, at, now, land)
	if trim == 0.:
		_accent(mark, at, d, db, pitch, now, land, crouch)
	_side = 1 - _side
	_last = now
	_next = now + (.174 if land else .137)


func hush() -> void:
	for p in _contacts:
		if is_instance_valid(p):
			p.clear()
	if is_instance_valid(_detail):
		_detail.clear()
	_last = -INF
	_next = -INF
	_rustle = -INF
	_residue.fill("")
	_when.fill(-INF)


func drop() -> void:
	hush()
	for p in _contacts:
		if is_instance_valid(p):
			p.queue_free()
	if is_instance_valid(_detail):
		_detail.queue_free()
	_contacts.clear()
	_detail = null
	_cursor = 0
	_side = 0
	_bank.clear()
	_wear.clear()
	_recent = ""
	_history.clear()
	_mix = null
	_home = null
