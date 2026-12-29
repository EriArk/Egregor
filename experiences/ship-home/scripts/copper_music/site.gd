# SPDX-License-Identifier: GPL-3.0-or-later
extends Node3D
## One active area at a time. The host owns the water, drive, evidence,
## relief deadline and choice of music. No progress is advanced here.
const ROOT := "res://assets/audio/copper_music/"
const AIR := &"Ambience"
const FX := &"Effects"
const MOTION := {"port": "axles", "garden": "wheel", "dam": "wheel", "drive": "rings", "mine": "guides"}
const DEPTH := {"port": .79, "garden": .91, "dam": 1.05, "drive": .62, "mine": .92}
const RATE := {"port": .96, "garden": 1.06, "dam": .88, "drive": 1., "mine": .91}


class Source extends AudioStreamPlayer3D:
	var key := ""
	var gain := 0.

	func clear() -> void:
		if stream:
			stop()
			stream = null
		key = ""
		gain = 0.


var _mix
var _profile := ""
var _role := ""
var _pitch := 1.
var _fixed := false
var _relief := false
var _contact := false
var _clue := Vector3.ZERO
var _height := 1.
var _touch_at := Vector3.ZERO
var _touch_pitch := 1.
var _last := -1.
var _effort := 0.
var _trim := .0
var _ears := Vector3.ZERO
var _water := Vector3.ZERO
var _outlet := Vector3.ZERO
var _town := Vector3.ZERO
var _start := Vector3.ZERO
var _end := Vector3.ZERO
var _air: Source
var _column: Source
var _tile: Source
var _pump: Source
var _moving: Source
var _hand: Source
var _voices: Array[Source] = []
var _clips := {}


func _point(label: String, channel: StringName, pan: float) -> Source:
	var p := Source.new()
	p.name = label
	p.bus = channel
	p.panning_strength = pan
	p.attenuation_model = AudioStreamPlayer3D.ATTENUATION_DISABLED
	p.finished.connect(p.clear)
	add_child(p)
	_voices.append(p)
	return p


func _anchor(spec: Dictionary, key: String, fallback: Vector3) -> Vector3:
	var point = spec.get(key)
	return point if point is Vector3 and point.is_finite() else fallback


func build(ship, spec: Dictionary, points: Dictionary = {}) -> void:
	if _air:
		return
	set_process(false)
	if not is_inside_tree() or not is_instance_valid(ship) or not is_instance_valid(ship.sound) \
			or not ship.sound.enabled or spec.get("role") not in MOTION:
		return
	process_mode = PROCESS_MODE_ALWAYS
	_mix = ship.sound
	_profile = ship.profile
	_role = spec.role
	_pitch = .969 + .001*posmod(str(spec.get("key", "")).hash() >> 6, 63)
	set_state(spec.get("fixed", false), spec.get("relief", false))
	# The scene exposes feet, not sound origins. Keep clues near the
	# hand and water near the floor, even on a raised gallery.
	var platform := _anchor(points, "station", Vector3.ZERO)
	var vista := _anchor(points, "vista", Vector3(2.85, 0., -1.86))
	_start = _anchor(spec, "machine_at", platform + Vector3.UP*.85)
	_end = _anchor(spec, "travel_to", _start)
	_clue = _anchor(points, "clue", _start - Vector3.UP) + Vector3.UP
	_town = _anchor(spec, "town_at", vista + Vector3.UP*1.4)
	var intake := "station" if _role == "garden" else "clue"
	var origin := _anchor(points, intake, Vector3(-2.1, 0., -1.5))
	_water = _anchor(spec, "water_at", origin + Vector3.UP*.02)
	var discharge := "vista" if _role == "garden" else "station" if _role == "dam" else ""
	var mouth := _anchor(points, discharge, _water - Vector3.UP*.02)
	_outlet = _anchor(spec, "outlet_at", mouth + Vector3.UP*.02)
	# Local gauge orientation changes the bearing and the material pitch
	# of a handled clue. Never read the answer or sound an unseen clue.
	var notch := int(spec.get("notch", -1))
	if notch >= 0 and notch < 8:
		var angle := TAU*notch/8.
		_clue += Vector3(.61*sin(angle), .29*cos(angle), 0.)
		_height = pow(2., 1.45*cos(angle)/12.)
	_air = _point("Surroundings", AIR, .84)
	_column = _point("Siphon", AIR, 1.52)
	_tile = _point("Spill", AIR, 1.48)
	_pump = _point("Bypass", AIR, 1.36)
	_moving = _point("Mechanism", FX, 1.4)
	_hand = _point("Contact", FX, 1.17)


func set_state(fixed: bool, relief: bool) -> void:
	_fixed = fixed
	_relief = relief and not fixed


func _valid() -> bool:
	return is_inside_tree() and not is_queued_for_deletion() and not get_parent().is_queued_for_deletion() \
			and is_instance_valid(_mix) and is_instance_valid(_mix.home) \
			and not _mix.home.closing and _mix.home.profile == _profile


func _held() -> bool:
	var h = _mix.home
	return _mix.silent or not is_visible_in_tree() or get_tree().paused or h.paused \
			or h.suspended_for_focus or h.transit_locked


func _audible(bus: StringName) -> bool:
	var i := AudioServer.get_bus_index(bus)
	return _mix.enabled and _mix.values.get("Game volume", 0) > 0 and _mix.values.get(bus, 0) > 0 \
			and i >= 0 and not AudioServer.is_bus_mute(i) and not AudioServer.is_bus_mute(0)


func _priority(talking: bool) -> float:
	if _mix.danger > 0. or _mix.duck > 0.:
		return -16.
	var h = _mix.home
	var radio = h.flight.landing.radio
	if talking or h.companion.voice.busy() or h.flight.avionics.receiver.playing \
			or (radio and (radio.pending or radio.player.playing)) or _mix.soundings.replaying():
		return -12.
	return 0.


func _near(point: Vector3) -> float:
	var d := point.distance_to(_ears)
	return (1. - smoothstep(6., 24., d)) / (1. + .01*d*d)


func _start_take(p: Source, key: String, loop: bool) -> void:
	if not _clips.has(key):
		_clips[key] = load(ROOT + key + ".ogg")
	var clip: AudioStreamOggVorbis = _clips[key]
	if not clip or clip.loop != loop:
		p.clear()
		return
	p.key = key
	p.stream = clip
	p.volume_db = linear_to_db(p.gain) + _trim
	p.play()


func _bed(p: Source, key: String, point: Vector3, gain: float, pitch: float, dt: float) -> void:
	var goal := gain * _near(point)
	if goal < .001 and not p.stream:
		return
	var slew := 14. if p.bus == FX else 3.76
	p.gain = lerpf(p.gain, goal, 1. - exp(-dt*slew))
	if p.gain < .001:
		p.clear()
		return
	p.position = point
	p.pitch_scale = move_toward(p.pitch_scale, pitch, dt*2.31) if p.stream else pitch
	if not p.stream:
		_start_take(p, key, true)


func _site(water: float, dt: float) -> void:
	# Trapped air dominates under load. A bypass takes only part of the
	# head off the pipe. An empty channel never sounds full after repair.
	var depth := smoothstep(.03, .93, water)
	var wet := smoothstep(0., .31, water) * float(DEPTH[_role])
	var through := .91 if _fixed else .5 if _relief else .12
	var pressure := wet * (.087 + .126*depth) * (1. - through)
	var flow := wet * (.06 + .133*through) * (1. - .21*depth)
	var speed := _pitch * float(RATE[_role])
	_bed(_air, "air_" + _role, _town, .127, _pitch, dt)
	_bed(_column, "siphon", _water, pressure, speed*(1.03 - .147*depth), dt)
	_bed(_tile, "flume", _outlet, flow, speed*(.91 + .145*depth), dt)
	_bed(_pump, "bypass", _start, .172 if _relief else .0, _pitch*(.94 + .11*depth), dt)


func touch(which := "clue") -> void:
	# At most one physical gesture per tick, only on a host interaction.
	if _valid() and not _held() and _audible(FX):
		_touch_at = _start if which == "station" else _clue
		_touch_pitch = _pitch * (1. if which == "station" else _height)
		_contact = true


func _mechanism(progress: float, water: float, effort: float, dt: float) -> void:
	var at := _start.lerp(_end, progress)
	var burden := 1. - .085*water if _role in ["mine", "dam"] else 1.
	var pitch := (.73 + .46*effort) * _pitch * burden
	var strength := smoothstep(0., .23, effort) * (.149 + .156*effort)
	_bed(_moving, MOTION[_role], at, strength, pitch, dt)
	# Seat a moving load entering an end stop from the interior. A snap
	# between endpoints, first pose or stationary control cannot fire it.
	var seated := _last > .004 and _last < .996 and (progress <= .004 or progress >= .996)
	var landed := seated and maxf(_effort, effort) > .04
	if not _contact and not landed:
		return
	# The pilot can take hold immediately after a moving endpoint seats.
	# A passive stop never replaces the hand that is already on the part.
	if _hand.stream and (not _contact or (_hand.key != "hand_stop" and _hand.get_playback_position() < .29)):
		return
	var point := _touch_at if _contact else at
	var gain := _near(point) * (.321 if _contact else .263)
	if gain < .002:
		return
	_hand.clear()
	_hand.position = point
	_hand.gain = gain
	_hand.pitch_scale = _touch_pitch if _contact else _pitch*float(RATE[_role])
	_start_take(_hand, "hand_" + (_role if _contact else "stop"), false)


func tick(dt: float, active: bool, progress: float, water: float, effort: float, talking := false) -> void:
	if not _mix:
		return
	if not _valid():
		drop()
		return
	if not active or _held() or not is_finite(dt) or dt < 0. or not is_finite(progress) \
			or not is_finite(water) or not is_finite(effort):
		if _last >= 0. or _contact:
			hush()
		return
	progress = clampf(progress, 0., 1.)
	effort = clampf(effort, 0., 1.)
	water = clampf(water, 0., 1.)
	_ears = to_local(_mix.spatial.ears.global_position)
	_trim = minf(_priority(talking), _trim + minf(dt, .1)*21.)
	var air := _audible(AIR)
	var fx := _audible(FX)
	if air:
		_site(water, dt)
	if fx:
		_mechanism(progress, water, effort, dt)
	_last = progress
	_effort = effort if fx else 0.
	_contact = false
	var live := false
	for p in _voices:
		if not p.stream:
			continue
		if not (air if p.bus == AIR else fx):
			p.clear()
		else:
			p.volume_db = linear_to_db(p.gain) + _trim
			live = true
	set_process(live)


func _process(_dt: float) -> void:
	# The host may stop ticking on Start or during a handoff. Only the
	# safety check runs here, never the mechanism or an evidence timer.
	if not _valid():
		drop()
	elif _held():
		hush()


func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_FOCUS_OUT and _mix:
		hush()


func hush() -> void:
	set_process(false)
	for p in _voices:
		p.clear()
	_last = -1.
	_effort = 0.
	_contact = false


func drop() -> void:
	hush()
	_clips.clear()
	_mix = null


func _exit_tree() -> void:
	drop()
