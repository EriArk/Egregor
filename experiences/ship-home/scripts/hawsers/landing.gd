# SPDX-License-Identifier: GPL-3.0-or-later
extends Node3D
## Sound only. Mount at the deck origin. Boat centres and the derrick pose
## come from the host. Never infer a delivery, arrival or departure from time.
const ROOT := "res://assets/audio/hawsers/"
const AIR := &"Ambience"
const FX := &"Effects"
const TRADES := ["sieve", "chuck", "press", "sieve", "press", "chuck"]
const TIMBRE := {"reed": .96, "fen": .89, "ember": .93, "prism": 1.07,
		"orchard": 1., "autumn": .98, "steppe": 1.04}
const DRUM := Vector3(4.65, 1.14, -4.35)
const WHEEL := Vector3(1.35, 1., -2.8)
const SKID := Vector3(2.8, .16, -1.15)
const TABLE := Vector3(-4.54, .9, -.3)
const WATER := Vector3(-1.34, -.67, .73)


class Voice extends AudioStreamPlayer3D:
	var key := ""
	var gain := 0.

	func clear() -> void:
		if stream:
			stop()
			stream = null
		key = ""
		gain = 0.

	func level(trim: float) -> void:
		volume_db = linear_to_db(maxf(.0001, gain)) + trim


var _mix
var _profile := ""
var _open := false
var _trade := ""
var _colour := 1.
var _pitch := 1.
var _ears := Vector3.ZERO
var _trim := 0.
var _last := -1.
var _mark := -1.
var _speed := 0.
var _ferry_cue := ""
var _first := false
var _clips := {}
var _voices: Array[Voice] = []
var _wash: Voice
var _hull: Voice
var _bench: Voice
var _screw: Voice
var _motor: Voice
var _line: Voice
var _metal: Voice
var _load: Voice


func _voice(label: String, channel: StringName, spread: float) -> Voice:
	var p := Voice.new()
	p.name = label
	p.bus = channel
	p.attenuation_model = AudioStreamPlayer3D.ATTENUATION_DISABLED
	p.panning_strength = spread
	p.finished.connect(p.clear)
	_voices.append(p)
	add_child(p)
	return p


func build(ship, spec: Dictionary) -> void:
	if _wash:
		return
	set_process(false)
	if not is_inside_tree() or not is_instance_valid(ship) \
			or not is_instance_valid(ship.sound) or not ship.sound.enabled:
		return
	process_mode = PROCESS_MODE_ALWAYS
	_mix = ship.sound
	_profile = ship.profile
	_open = spec.get("open", false)
	_trade = TRADES[clampi(int(spec.get("role", 0)), 0, TRADES.size()-1)]
	_colour = TIMBRE.get(spec.get("biome", ""), 1.)
	_pitch = .96 + .001 * posmod(str(spec.get("key", "")).hash() >> 5, 81)
	_wash = _voice("Floats", AIR, .54)
	_hull = _voice("LadenHull", AIR, 1.43)
	_bench = _voice("Bench", AIR, 1.56)
	_screw = _voice("Lighter", FX, .85)
	_motor = _voice("Reduction", FX, 1.06)
	_line = _voice("Cable", FX, 1.48)
	_metal = _voice("Pawl", FX, 1.37)
	_load = _voice("Load", FX, 1.46)


func _valid() -> bool:
	return is_inside_tree() and not is_queued_for_deletion() and not get_parent().is_queued_for_deletion() \
			and is_instance_valid(_mix) and is_instance_valid(_mix.home) and not _mix.home.closing \
			and _mix.home.profile == _profile


func _held() -> bool:
	var h = _mix.home
	return not is_visible_in_tree() or get_tree().paused or _mix.silent or h.paused \
			or h.transit_locked or h.suspended_for_focus


func _audible(channel: StringName) -> bool:
	var index := AudioServer.get_bus_index(channel)
	return _mix.enabled and _mix.values.get("Game volume", 0) > 0 and _mix.values.get(channel, 0) > 0 \
			and index >= 0 and not AudioServer.is_bus_mute(0) and not AudioServer.is_bus_mute(index)


func _priority(talking: bool) -> float:
	if _mix.duck > 0. or _mix.danger > 0.:
		return -16.
	var h = _mix.home
	var radio = h.flight.landing.radio
	if talking or h.flight.avionics.receiver.playing or h.companion.voice.busy() \
			or (radio and radio.player.playing) or _mix.soundings.replaying():
		return -12.
	return 0.


func depart() -> void:
	if _valid() and not _held() and _audible(FX):
		_ferry_cue = "cast"


func dock() -> void:
	if _valid() and not _held() and _audible(FX):
		_ferry_cue = "dock"


func set_open(value: bool) -> void:
	if _open == value:
		return
	_open = value
	_first = value and _valid() and not _held() and _audible(FX)
	if not value and _bench:
		_bench.clear()


func _distance(at: Vector3) -> float:
	var d := at.distance_to(_ears)
	return (1. - smoothstep(6., 23., d)) / (1. + .007*d*d)


func _play(p: Voice, key: String, loop: bool) -> void:
	# Only touch nearby, audible takes. Unused trades stay on disk.
	if not _clips.has(key):
		_clips[key] = load(ROOT + key + ".ogg")
	var clip: AudioStreamOggVorbis = _clips[key]
	if not clip or clip.loop != loop:
		p.clear()
		return
	p.stream = clip
	p.key = key
	p.level(_trim)
	p.play()


func _hit(p: Voice, key: String, at: Vector3, volume: float, pitch: float) -> void:
	var gain := volume * _distance(at)
	if gain < .002 or not _audible(FX):
		return
	p.clear()
	p.bus = FX
	p.position = at
	p.gain = gain
	p.pitch_scale = pitch
	_play(p, key, false)


func _loop(p: Voice, key: String, at: Vector3, dt: float, level: float, pitch: float) -> void:
	var goal := level * _distance(at)
	if goal <= .001 and not p.stream:
		return
	var slew := 15. if p.bus == FX else 4.
	p.gain = lerpf(p.gain, goal, 1. - exp(-dt*slew))
	if p.gain <= .001:
		p.clear()
		return
	if goal <= .001 and p.key != key:
		return
	p.position = at
	p.pitch_scale = move_toward(p.pitch_scale, pitch, dt*2.65) if p.stream else pitch
	if p.key != key:
		_play(p, key, true)


func _edge(progress: float, cargo: Vector3) -> void:
	# Only the latest physical stop survives a long step. Keep a little
	# hysteresis at each detent so resting on the edge never chatters.
	if progress <= _mark:
		return
	if progress >= 1. and _mark < 1.:
		_hit(_metal, "release", WHEEL, .33, 1.02*_pitch)
	elif progress >= .90 and _mark < .90:
		_hit(_load, "skid", SKID, .42, _pitch)
	elif progress >= .66 and _mark < .66:
		_hit(_metal, "pin", DRUM, .38, .94*_pitch)
	elif progress >= .30 and _mark < .30:
		_hit(_load, "taut", cargo + Vector3(0., 3.14, .91), .47, _pitch)
	elif _mark <= 0.:
		_hit(_metal, "clutch", WHEEL, .33, _pitch)
	_mark = progress


func _winch(dt: float, progress: float, cargo: Vector3) -> void:
	# A stowed crane can receive its final pose a frame after the site
	# loads. Only a live stroke can release the lever with a new opening.
	if _open and not (_first and _last >= .90 and progress == 1.):
		_mark = progress
	elif progress < _mark - .025 or (progress == 0. and _mark > 0.):
		# Rewind cancels this stroke, never a boat at the other berth.
		_mark = progress
		_speed = 0.
		_motor.clear()
		_line.clear()
		_load.clear()
		if _metal.key not in ["dock", "cast"]:
			_metal.clear()
		return
	else:
		_edge(progress, cargo)
	var step := progress - _last
	var moving := step > 0. and not _open and (_motor.stream != null or step > dt*.004)
	if not moving and not _motor.stream and not _line.stream:
		_speed = 0.
		return
	var rate := clampf(step / maxf(.001, dt) * 4.2, 0., 1.) if moving else 0.
	_speed = lerpf(_speed, rate, 1. - exp(-dt*14.))
	var pull := .62 + .38*_speed if moving else 0.
	# The housing stays at the base as the loaded fairlead sweeps outboard
	# through +X. Each run has its own drag, gearing and close texture.
	var swing := smoothstep(.30, .66, progress)
	var end := cargo.lerp(SKID, swing) + Vector3(3.59*sin(PI*swing), 2.97, 0.)
	var gear := .91 - .16*smoothstep(.01, .24, progress) + .14*_speed
	var burden := .32
	var key := "hoist"
	if progress > .90:
		gear = 1.18 + .14*_speed
		burden = .16
	elif progress > .66:
		key = "lower"
		gear = .78 + .13*_speed
		burden = .19
	elif progress > .30:
		key = "turn"
		gear = .96 + .21*_speed
		burden = .25
		end = DRUM + Vector3(0., 1.45, 0.)
	_loop(_motor, "motor", DRUM, dt, pull*burden, gear*_pitch)
	_loop(_line, key, end, dt, pull*.29, (.81 + .31*_speed)*_pitch)


func tick(dt: float, progress: float, cargo: Vector3, ferry: Vector3, speed: float,
		wind := 0., rain := 0., talking := false) -> void:
	if not _mix:
		return
	if not _valid():
		drop()
		return
	if _held() or not is_finite(dt) or dt < 0. or not is_finite(progress) \
			or not cargo.is_finite() or not ferry.is_finite() or not is_finite(speed) \
			or not is_finite(wind) or not is_finite(rain):
		hush()
		return
	_ears = to_local(_mix.spatial.ears.global_position)
	_trim = minf(_priority(talking), _trim + minf(dt, .1)*21.)
	progress = clampf(progress, 0., 1.)
	var air := _audible(AIR)
	var fx := _audible(FX)
	if _last < 0. or not fx:
		_last = progress
		_mark = progress
		_speed = 0.
	if fx:
		if _ferry_cue:
			_hit(_metal, _ferry_cue, ferry, .37, _pitch)
		if _first:
			_hit(_bench, "open", TABLE, .44, _colour)
		var cruise := smoothstep(.03, 10.7, speed)
		var wake := smoothstep(.03, 1.56, speed) * (.16 + .17*cruise)
		_loop(_screw, "screw", ferry, dt, wake, (.7 + .42*cruise)*_pitch)
		_winch(dt, progress, cargo)
	_ferry_cue = ""
	_first = false
	_last = progress
	if air:
		var chop := smoothstep(.27, .95, wind)
		var wet := smoothstep(.03, .88, rain)
		var heave := smoothstep(.018, .13, absf(cargo.y))
		_loop(_wash, "wash", WATER, dt, .116 + .053*chop + .022*wet, (.96 + .09*chop)*_colour)
		_loop(_hull, "fenders", cargo, dt, .169 + .048*chop + .041*heave, _colour + .027*heave)
		if _open and _bench.key != "open":
			_bench.bus = AIR
			_loop(_bench, _trade, TABLE, dt, .232, _pitch)
	var live := false
	for p in _voices:
		if not p.stream:
			continue
		if not (air if p.bus == AIR else fx):
			p.clear()
		else:
			p.level(_trim)
			live = true
	set_process(live)


func _process(_dt: float) -> void:
	# No independent animation or event clock. The host may cease ticking
	# completely on Start, focus loss or a transition to another site.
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
	_ferry_cue = ""
	_first = false
	_last = -1.
	_mark = -1.
	_speed = 0.


func drop() -> void:
	hush()
	_clips.clear()
	_mix = null


func _exit_tree() -> void:
	drop()
