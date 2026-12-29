# SPDX-License-Identifier: GPL-3.0-or-later
extends Node3D
## Skyharbour. An observer of the shared berth, never an authority on it.
const Span := preload("span.gd")
const ROOT := "res://assets/frontier/siren/"
const AIR := &"Ambience"
const FX := &"Effects"
const MUSIC := &"Music"
const IDLE := Vector3(-1., -1., -1.)
const DOOR := Vector3(0., 1.44, 6.70)
const LOG := Vector3(3.8, 1.16, 3.2)
const HANDLE := Vector3(0., 1., .84)
const KEYS := [Vector3(-.515, 1.124, .9388), Vector3(0., 1.141, .9048), Vector3(.515, 1.124, .9388)]
const LANES := ["port", "upper", "starboard"]
const RATIOS := [1., 1.4983, 1.2492]
const CONTACT := [ .76, .84, .80 ]
const SOCKETS := [Vector3(-3.60, 0., .70), Vector3(0., 2., 0.), Vector3(3.60, 0., .70)]
const TOUCH := {"open": .36, "begin": .33, "select": .267, "light": .379, "hold": .32,
		"release": .32, "clamp": .351, "moor": .445, "unseal": .364,
		"welcome": .261, "chart": .32, "close": .41}
const WORK := {"gallery_gardens": "breather", "gallery_orchard": "breather",
		"gallery_freight": "winder", "gallery_parcels": "winder",
		"gallery_timetable": "scroll", "gallery_watch": "scroll"}
# A major triad drawn from each bar of the shared chart for the last strike.
const RESOLVE := [0,5,0,-5,-5,5,5,-5, 0,0,5,5,-5,5,-2,-5, 0,-5,5,0,5,5,-5,0]


class Voice extends AudioStreamPlayer3D:
	var key := ""
	var gain := 0.
	var exterior := false
	var reply := false

	func clear() -> void:
		if stream:
			stop()
			stream = null
		key = ""
		gain = 0.
		reply = false


var _mix
var _profile := ""
var _family := ""
var _job := ""
var _gear := 1.
var _fan := 1.
var _air_rate := 1.
var _hand := 1.
var _axes := Basis.IDENTITY
var _hinge := Vector3.ZERO
var _music := Span.new()
var _rng := RandomNumberGenerator.new()
var _bank := {}
var _voices: Array[Voice] = []
var _hall: Voice
var _station: Voice
var _mass: Voice
var _drive: Voice
var _motor: Voice
var _shoes: Array[Voice] = []
var _hands: Array[Voice] = []
var _ears := Vector3(0., 1.6, 6.)
var _dock := Vector3.INF
var _ferry := Vector3.INF
var _range := -1.
var _rate := 0.
var _time := 0.
var _clock := -1.
var _lock := -1.
var _door := -1.
var _seen := 0
var _next_job := 0.
var _trim := 0.
var _touches := {}
var _after := IDLE
var _lamps := Vector3.ZERO
var _selected := -1
var _talking := false
var _hold := false
var _leaving := false
var _tail := 1.
var _release := 0.
var _return := 0.


func _speaker(label: String, lane: StringName, at: Vector3, pan: float, outside := false) -> Voice:
	var p := Voice.new()
	p.name = label
	p.bus = lane
	p.attenuation_model = AudioStreamPlayer3D.ATTENUATION_DISABLED
	p.panning_strength = pan
	p.position = at
	p.exterior = outside
	p.volume_db = -100.
	p.finished.connect(p.clear)
	add_child(p)
	_voices.append(p)
	return p


func build(spec: Dictionary) -> void:
	if _hall:
		return
	set_process(false)
	if not is_inside_tree() or spec.get("family") not in Span.CALL:
		return
	var ship = spec.get("ship", get_tree().current_scene)
	if not is_instance_valid(ship) or "sound" not in ship or not is_instance_valid(ship.sound) \
			or not ship.sound.enabled:
		return
	_mix = ship.sound
	_profile = ship.profile
	_family = spec.family
	_hand = -1. if spec.get("hand", 1.) < 0. else 1.
	# Watch -Z sees the centre of a crosswise dock. Transform hull-space
	# pads into the gallery, keeping port and starboard on the ship.
	_axes = Basis(Vector3(-7.2, 0., _hand*25.6).normalized(), Vector3.UP,
			Vector3(-_hand*25.6, 0., -7.2).normalized())
	_hinge = _axes*Vector3(2.50*_hand, -.18, -2.35)
	_job = WORK.get(spec.get("gallery", ""), "scroll")
	var key := str(spec.get("key", "")) + "/" + str(spec.get("work", ""))
	var variant := key.hash() ^ int(spec.get("seed", 0))
	_rng.seed = variant
	_gear = _rng.randf_range(.925, 1.071)
	_fan = {"cinder": .91, "prism": 1.19, "sounding": .79}[_family]
	_air_rate = .927 + .001*posmod(str(spec.get("biome", "")).hash(), 141)
	_next_job = _rng.randf_range(2.9, 6.4)
	process_mode = PROCESS_MODE_ALWAYS
	process_priority = 60
	_music.build(self, _family, _hand, variant)
	_hall = _speaker("Gallery", AIR, Vector3(-_hand*3.31, 2.77, 2.65), .82)
	_station = _speaker("Shift", AIR, LOG if _job == "scroll" else Vector3(3.82, 2.38, 5.58), 1.18)
	_mass = _speaker("Keel", AIR, Vector3.ZERO, 1.17, true)
	_drive = _speaker("Thrusters", AIR, Vector3.ZERO, 1.45, true)
	_motor = _speaker("Windlass", FX, Vector3.ZERO, 1.43, true)
	for i in 3:
		_shoes.append(_speaker("Shoe%d" % i, FX, Vector3.ZERO, 1.66, true))
	for i in 2:
		_hands.append(_speaker("Hand%d" % i, FX, HANDLE, 1.85))


func _valid() -> bool:
	return is_inside_tree() and not is_queued_for_deletion() and not get_parent().is_queued_for_deletion() \
			and is_instance_valid(_mix) and is_instance_valid(_mix.home) \
			and not _mix.home.closing and _mix.home.profile == _profile


func _held() -> bool:
	var h = _mix.home
	return not _mix.enabled or _mix.silent or not is_visible_in_tree() or get_tree().paused \
			or h.paused or h.suspended_for_focus or h.transit_locked or h.comms.visible \
			or _mix.values.get("Game volume", 0) <= 0 or AudioServer.is_bus_mute(0)


func _audible(bus: StringName) -> bool:
	var i := AudioServer.get_bus_index(bus)
	return i > 0 and _mix.values.get(bus, 0) > 0 and not AudioServer.is_bus_mute(i)


func _alert() -> bool:
	return _mix.danger > 0. or _mix.score.program in ["alert", "rift"]


func _priority() -> float:
	if _mix.duck > 0. or _alert():
		return -18.
	var h = _mix.home
	var radio = h.flight.landing.radio
	if _talking or h.frontier.conversation.active() or h.flight.avionics.receiver.playing \
			or h.companion.voice.busy() or (radio and (radio.pending or radio.player.playing)) \
			or _mix.soundings.playing():
		return -13.
	return 0.


func _clip(key: String, loop: bool) -> AudioStreamOggVorbis:
	if not _bank.has(key):
		var path := ROOT + key + ".ogg"
		_bank[key] = load(path) if ResourceLoader.exists(path) else null
	var clip: AudioStreamOggVorbis = _bank[key]
	return clip if clip and clip.loop == loop else null


## Solid walls mask a pickup more than the sight glass. Project the
## direction from the actual ears onto the 7.20 m by 3.02 m front pane.
static func exposure(ears: Vector3, at: Vector3) -> float:
	if at.z >= -.01 or ears.z <= 0. or not at.is_finite() or not ears.is_finite():
		return 0.
	var hit := ears.lerp(at, ears.z/(ears.z-at.z))
	return (1.-smoothstep(3.22, 3.94, absf(hit.x))) * smoothstep(.48, .91, hit.y) \
			* (1.-smoothstep(3.51, 3.97, hit.y))


func _level(p: Voice) -> void:
	var distance := _ears.distance_to(p.position)
	var energy := p.gain*_tail
	if p.exterior:
		# The ship is in vacuum. The listener hears pressure-frame
		# vibration and the berth receiver, not an open-air flyby.
		var pane := exposure(_ears, p.position)
		var far := maxf(0., distance - 26.)
		var reach := 1./(1.+far*far*.00053)
		if p.reply:
			reach = .49+.51*reach
		energy *= reach*(.46+.5*pane)*(1.-smoothstep(143., 173., distance))
		p.attenuation_filter_cutoff_hz = lerpf(596., 1975., pane)
		p.attenuation_filter_db = lerpf(-23., -8.7, pane)
	else:
		energy /= 1.+(.017 if p.bus == AIR else .035)*distance*distance
		p.attenuation_filter_db = -7.*smoothstep(1.1, 8., distance)
	p.volume_db = linear_to_db(maxf(.00001, energy)) + _trim


func _play(p: Voice, key: String, at: Vector3, level: float, pitch: float, reply := false) -> void:
	if not at.is_finite() or level <= .001:
		return
	var clip := _clip(key, false)
	if not clip:
		return
	p.clear()
	p.position = at
	p.key = key
	p.gain = level
	p.reply = reply
	p.stream = clip
	p.pitch_scale = pitch
	_level(p)
	p.play()


func _bed(p: Voice, key: String, point: Vector3, level: float, pitch: float, dt: float) -> void:
	if not point.is_finite():
		p.clear()
		return
	if level <= 0. and not p.stream:
		return
	if p.stream and p.key != key:
		p.clear()
	var slew := 15. if p == _motor else 4.8 if p == _hall else 8.6
	p.gain = lerpf(p.gain, level, 1.-exp(-dt*slew))
	if p.gain < .001:
		p.clear()
		return
	p.position = point
	p.pitch_scale = move_toward(p.pitch_scale, pitch, dt*1.27) if p.stream else pitch
	if not p.stream:
		var clip := _clip(key, true)
		if not clip:
			p.clear()
			return
		p.key = key
		p.stream = clip
		_level(p)
		p.play(0. if p == _motor else _rng.randf()*clip.get_length()*.88)


func _machinery(dt: float, work: int, run: float, thrust: float, lock: float) -> void:
	var active := work == 1 and not _hold
	var station := .138 if active else .16
	_bed(_hall, _family, _hall.position, station, _air_rate*_gear, dt)
	_next_job -= dt
	if _next_job <= 0. and not _station.stream:
		if _trim < -2. or active:
			_next_job = 1.36
		else:
			_play(_station, _job, _station.position, .152, _gear*_rng.randf_range(.94,1.04))
			_next_job = _rng.randf_range(6.81, 11.93)
	if not _ferry.is_finite():
		_mass.clear()
		_drive.clear()
		return
	var depth := .092 + .085*smoothstep(.24, .99, run)
	var load := (.43 if _hold else 1.) * (1.-.84*smoothstep(.04, .89, lock))
	var mass := depth*load if work > 0 else 0.
	var flame := (.064+.165*thrust)*smoothstep(0., .29, thrust) if active else 0.
	var bend := 1. + .0027*_rate
	# Share one pickup between aft thrust and braking on the near bow.
	var brake := smoothstep(.62, .95, run)
	var at := Vector3(0., 0., 5.).lerp(Vector3(1.35*_hand, -.65, -4.1), brake)
	var drag := (.68+.32*_fan)*_gear*bend
	_bed(_mass, "bearing", _ferry, mass, drag*(.89+.122*thrust), dt)
	_bed(_drive, "drive", _ferry + _axes*at, flame, _fan*_air_rate*bend*(.78+.39*thrust), dt)


func _contacts(dt: float, lock: float, door: float, continuous: bool) -> void:
	if not _dock.is_finite():
		_motor.clear()
		return
	var panel := _dock + _hinge
	var sweep := lock - _lock
	var travel := door - _door
	var stroke := continuous and not _hold and dt > 0.
	if stroke and absf(travel) > .00001:
		var speed := minf(1.35, absf(travel)*1.8/dt)
		_bed(_motor, "hatch", panel, .208*minf(1.,speed), _gear*(.74+.25*speed), dt)
	elif stroke and absf(sweep) > .00001:
		var speed := minf(1.4, absf(sweep)*3./dt)
		var boom := _dock + _axes*Vector3(-_hand*(5.88-lock), 3.8-lock, .7)
		_bed(_motor, "linkage", boom, .243*minf(1.,speed), _gear*(.68+.31*speed), dt)
	elif _motor.stream:
		_bed(_motor, _motor.key, _motor.position, 0., _motor.pitch_scale, dt)
	if not stroke:
		return
	# Compression starts before the linkage takes full weight. Follow
	# the three actual shoe fractions, including an interrupted stroke.
	if sweep > 0.:
		for i in [0, 2, 1]:
			if (_seen & (1<<i)) != 0 or _lock >= CONTACT[i] or lock < CONTACT[i]:
				continue
			_seen |= 1<<i
			_play(_shoes[i], "shoe_"+LANES[i], _dock + _axes*SOCKETS[i], .37, _gear)
	if _door < .995 and door >= .995 and travel > 0.:
		_play(_shoes[2], "catch", panel, .295, _gear)
	elif _door > .005 and door <= .005 and travel < 0.:
		_play(_shoes[2], "catch", panel, .203, _gear*.86)


func _reply() -> void:
	for i in 3:
		if _shoes[i].reply:
			if _hold or not _ferry.is_finite():
				_shoes[i].clear()
			else:
				_shoes[i].position = _ferry + _axes*SOCKETS[i]
		# Each line keeps its own response slot on a quick sequence.
		if _after[i] < 0.:
			continue
		if _hold or _time > _after[i]+.35 or not _ferry.is_finite():
			_after[i] = -1.
		elif _time >= _after[i]:
			_after[i] = -1.
			var level := .294 + .086*clampf(_lamps[i], 0., 1.)
			_play(_shoes[i], "answer_"+_family, _ferry + _axes*SOCKETS[i], level, RATIOS[i], true)


func _ring() -> float:
	if _music.playing():
		var bar := floori(_music.parts[0].get_playback_position()/3.) % RESOLVE.size()
		return pow(2., float(RESOLVE[bar])/12.)
	return 1.


func touch(action: String, lane := -1) -> void:
	if action not in TOUCH or _leaving or not _valid() or _held():
		return
	if not _audible(FX):
		if action == "close":
			leave()
		return
	var is_switch := action == "light" or action == "select"
	if is_switch:
		if lane == -1:
			lane = _selected
		if lane < 0 or lane > 2 or _hold:
			return
	var id := action+str(lane) if is_switch else action
	if _time - float(_touches.get(id, -2.)) < (.089 if is_switch else .21):
		return
	_touches[id] = _time
	_next_job = maxf(_next_job, 1.68)
	_trim = minf(_trim, _priority())
	var level: float = TOUCH[action]
	var pitch := _gear*_rng.randf_range(.98,1.019)
	var at := HANDLE
	match action:
		"clamp", "moor", "unseal":
			_after = IDLE
			if not _dock.is_finite():
				return
			at = _dock + _hinge if action == "unseal" else _dock
			_play(_shoes[2 if action == "unseal" else 0], action, at, level, pitch)
			set_process(true)
			return
		"select", "light":
			at = KEYS[lane]
			if action == "light":
				_after[lane] = _time + .204 + .0011*clampf(_range, 0., 135.)
		"hold": _after = IDLE
		"welcome": pitch = _ring()
		"chart": at = LOG
		"open", "close":
			at = DOOR
			if action == "close":
				for p in _hands:
					p.clear()
				for p in _shoes:
					p.clear()
				_station.clear()
	var hand := _hands[0]
	if hand.stream and (not _hands[1].stream or _hands[1].get_playback_position() > hand.get_playback_position()):
		hand = _hands[1]
	_play(hand, action+"_"+LANES[lane] if is_switch else action, at, level, pitch)
	set_process(true)
	if action == "close":
		leave()


func _local(state: Dictionary, key: String) -> Vector3:
	var p = state.get(key)
	return to_local(p) if p is Vector3 and p.is_finite() else Vector3.INF


func tick(dt: float, eye_global: Vector3, state: Dictionary) -> void:
	if not _mix or _leaving:
		return
	if not _valid():
		drop()
		return
	if _held() or not eye_global.is_finite() or not is_finite(dt) or dt < 0.:
		hush()
		return
	dt = minf(.25, dt)
	_time += dt
	_ears = to_local(eye_global)
	_dock = _local(state, "dock")
	_ferry = _local(state, "ferry")
	var stage := clampi(state.get("stage", 0), 0, 2)
	var run := clampf(state.get("run", 0.), 0., 1.)
	var thrust := clampf(state.get("thrust", 0.), 0., 1.)
	var lock := clampf(state.get("lock", 0.), 0., 1.)
	var door := clampf(state.get("door", 0.), 0., 1.)
	var pulse := clampf(state.get("pulse", 0.), 0., 1.)
	var clock: float = state.get("clock", _time)
	var speaking = state.get("talking", false)
	_talking = speaking if speaking is bool else int(speaking) >= 0
	_hold = state.get("hold", false)
	_selected = state.get("selected", -1)
	_lamps = state.get("lamps", Vector3.ZERO)
	if not is_finite(clock) or not Vector3(run, thrust, pulse).is_finite() \
			or not is_finite(lock) or not is_finite(door) or not _lamps.is_finite():
		hush()
		return
	_trim = minf(_priority(), _trim+dt*21.)
	var continuous := _clock >= 0. and clock >= _clock and clock-_clock < .75 \
			and absf(lock-_lock) < .39 and absf(door-_door) < .55
	var distance := _ferry.distance_to(_ears) if _ferry.is_finite() else -1.
	var speed := .0
	if continuous and not _hold and dt > 0. and _range > 0. and distance > 0.:
		var change := (_range-distance)/dt
		if absf(change) < 38.:
			speed = clampf(change, -26., 26.)
	_rate = lerpf(_rate, speed, 1.-exp(-dt*6.)) if continuous and not _hold else 0.
	_range = distance
	if lock < .08:
		_seen = 0
	if _audible(AIR):
		_machinery(dt, stage, run, thrust, lock)
	if _audible(FX):
		_reply()
		_contacts(dt, lock, door, continuous)
	else:
		_after = IDLE
	_clock = clock
	_lock = lock
	_door = door
	if _audible(MUSIC) and not _alert():
		if not _music.playing():
			_music.start(_mix.score, _clip("beams", true), _clip(_music.lead, true), _clip("travel", true))
		_music.arrange(dt, stage, run, thrust, lock, _hold, pulse, _hand)
	set_process(true)


func _process(dt: float) -> void:
	if not _valid():
		drop()
		return
	if _held():
		hush()
		return
	if _leaving:
		_tail = maxf(0., _tail-dt*_release)
		if _tail == 0.:
			hush()
			return
	_trim = minf(_trim, _priority())
	if _mix.spatial.ears.is_current():
		_ears = to_local(_mix.spatial.ears.global_position)
	if _music.playing():
		if _audible(MUSIC):
			_music.finish_frame(_mix, dt, _ears, _trim, _leaving, _return, _alert())
		else:
			_music.stop(_mix)
	var air := _audible(AIR)
	var fx := _audible(FX)
	if not fx:
		_after = IDLE
	var live := _music.playing()
	for p in _voices:
		if not p.stream:
			continue
		if not (air if p.bus == AIR else fx):
			p.clear()
		else:
			_level(p)
			live = true
	set_process(live)


func leave(seconds := .45) -> void:
	if not _leaving and _valid():
		_music.check_return(_mix.score)
	_leaving = true
	_after = IDLE
	if seconds <= 0. or not is_processing():
		hush()
		return
	_release = _tail/seconds
	_return = _music.amount/seconds


func hush() -> void:
	set_process(false)
	_music.stop(_mix)
	for p in _voices:
		p.clear()
	_after = IDLE
	_touches.clear()
	_trim = 0.
	_clock = -1.
	_range = -1.
	_rate = 0.
	_dock = Vector3.INF
	_ferry = Vector3.INF


func drop() -> void:
	hush()
	_bank.clear()
	_mix = null


func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_FOCUS_OUT and _mix:
		hush()


func _exit_tree() -> void:
	drop()
