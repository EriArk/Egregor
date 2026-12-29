# SPDX-License-Identifier: GPL-3.0-or-later
extends Node3D
## A Cup Kept Warm. One local table, with no input, simulation or saved state.
const Handoff := preload("handoff.gd")
const ROOT := "res://assets/audio/cantina/"
const MUSIC := &"Music"
const AIR := &"Ambience"
const FX := &"Effects"
const DOOR := Vector3(0., 1.08, 3.60)
const PLATE := Vector3(-3.52, .885, .8)
const SHELF := Vector3(3.52, .96, .8)
const TABLE := Vector3(0., .79, -1.38)
const COOK := Vector3(.48, 1.46, -2.78)
const SEATS := [COOK, Vector3(-1.9, 1.16, -1.38), Vector3(1.9, 1.16, -1.38)]
const CONTACT := {"door": .37, "fruit": .42, "leaves": .36, "berry": .41, "turn": .36,
		"simmer": .33, "bell": .31, "serve": .41, "toast": .36, "settle": .32}
const LIFE := ["napkin", "saucer", "spoon", "pour", "breath", "thanks"]


class Source extends AudioStreamPlayer3D:
	var key := ""
	var gain := 0.

	func clear() -> void:
		if stream:
			stop()
			stream = null
		gain = 0.
		key = ""


var _mix
var _profile := ""
var _rng := RandomNumberGenerator.new()
var _fade := Handoff.new()
var _voices: Array[Source] = []
var _hands: Array[Source] = []
var _thumb: Source
var _tune: Source
var _company: Source
var _street: Source
var _iron: Source
var _vapour: Source
var _spoon: Source
var _life: Source
var _clips := {}
var _turn := false
var _toast := false
var _last := {}
var _age := 0.
var _visitor := 0.
var _previous := ""
var _reply_at := -1.
var _melody := ""
var _outside := ""
var _start := 0.
var _pitch := 1.
var _cups := 1.
var _day := 1.
var _guests := 0
var _talking := false
var _ears := DOOR
var _trim := 0.
var _leaving := false
var _tail := 1.
var _release := 0.
var _return := 0.


func _point(label: String, channel: StringName, point: Vector3, pan: float) -> Source:
	var p := Source.new()
	p.name = label
	p.position = point
	p.bus = channel
	p.attenuation_model = AudioStreamPlayer3D.ATTENUATION_DISABLED
	p.panning_strength = pan
	p.volume_db = -90.
	p.finished.connect(p.clear)
	add_child(p)
	_voices.append(p)
	return p


func build(ship, spec: Dictionary) -> void:
	if _thumb:
		return
	set_process(false)
	if not is_inside_tree() or not is_instance_valid(ship) or not is_instance_valid(ship.sound) \
			or not ship.sound.enabled:
		return
	_mix = ship.sound
	_profile = ship.profile
	process_mode = PROCESS_MODE_ALWAYS
	process_priority = 60 # after the adaptive score's own faders
	var biome: String = spec.get("biome", "")
	var style: String = spec.get("style", "")
	var craft := str(spec.get("craft", ""))
	var house := str(spec.get("key", "")) + "/" + craft + "/" + style
	_rng.seed = house.hash() ^ int(spec.get("seed", 0))
	_pitch = _rng.randf_range(.947, 1.046)
	_day = clampf(spec.get("day", 1.), 0., 1.)
	_visitor = _rng.randf_range(3.8, 7.3)
	_start = 24. * _rng.randi_range(0, 2)
	# Small fired vessels and heavy stoneware answer differently. Keep
	# their material pitch separate from the musicians' concert pitch.
	_cups = 1.119 if craft == "glass" else .905 if craft in ["mine", "lodge"] else 1.
	var flue := .84 if biome in ["reed", "fen", "steppe"] else .21 if biome in ["prism", "ember"] else .52
	if craft in ["loom", "nursery", "range"]:
		flue += .1
	elif craft in ["glass", "research", "council"]:
		flue -= .1
	_melody = "earthen" if _rng.randf() < flue else "felt"
	_outside = "canal" if style == "estuary" or craft in ["fishery", "coolant"] else "street"
	# Behind the table, each instrument has its own modest stereo bearing.
	# The shutters and stove are much easier to place with the head turned.
	var side := -1. if spec.get("layout") == "elbow" else 1.
	_thumb = _point("Frets", MUSIC, Vector3(-2.37*side, 1.17, -3.36), .56)
	_tune = _point("AirOrWire", MUSIC, Vector3(2.76*side, 1.58, -3.04), .52)
	_company = _point("Supper", MUSIC, Vector3(.18, 1.33, -3.41), .39)
	_street = _point("Shutters", AIR, DOOR + Vector3(.6*side, .85, .73), .88)
	_iron = _point("CastIron", AIR, PLATE - Vector3.UP*.16, 1.32)
	_vapour = _point("Steam", AIR, PLATE + Vector3.UP*.42, 1.45)
	_spoon = _point("Swirl", FX, PLATE, 1.46)
	_life = _point("Household", AIR, COOK, 1.25)
	for i in 3:
		_hands.append(_point("Gesture%d" % i, FX, TABLE, 1.38))


func _valid() -> bool:
	return is_inside_tree() and not is_queued_for_deletion() and not get_parent().is_queued_for_deletion() \
			and is_instance_valid(_mix) and is_instance_valid(_mix.home) \
			and not _mix.home.closing and _mix.home.profile == _profile


func _held() -> bool:
	var h = _mix.home
	return not _mix.enabled or _mix.silent or not is_visible_in_tree() or get_tree().paused \
			or h.paused or h.suspended_for_focus or h.transit_locked \
			or _mix.values.get("Game volume", 0) <= 0 or AudioServer.is_bus_mute(0)


func _audible(bus: StringName) -> bool:
	var i := AudioServer.get_bus_index(bus)
	return i > 0 and _mix.values.get(bus, 0) > 0 and not AudioServer.is_bus_mute(i)


func _alert() -> bool:
	return _mix.danger > 0. or _mix.score.program in ["alert", "rift"]


func _priority() -> float:
	if _mix.danger > 0. or _mix.duck > 0.:
		return -18.
	var h = _mix.home
	var radio = h.flight.landing.radio
	if _talking or h.companion.voice.busy() or h.flight.avionics.receiver.playing \
			or (radio and (radio.pending or radio.player.playing)) or _mix.soundings.playing():
		return -13.
	return 0.


func _clip(key: String, loop: bool) -> AudioStreamOggVorbis:
	if not _clips.has(key):
		var path := ROOT + key + ".ogg"
		_clips[key] = load(path) if ResourceLoader.exists(path) else null
	var take: AudioStreamOggVorbis = _clips[key]
	return take if take and take.loop == loop else null


func _level(p: Source) -> void:
	var d := _ears.distance_to(p.position)
	var music := p.bus == MUSIC
	var distance := 1. / (1. + d*d*(.0045 if music else .028))
	var gain := p.gain * distance * (_fade.local() if music else _tail)
	p.attenuation_filter_db = (-2. if music else -9.)*smoothstep(1.5, 9., d)
	p.volume_db = linear_to_db(maxf(.00001, gain)) + _trim


func _play(p: Source, key: String, take: AudioStreamOggVorbis, at := 0.) -> void:
	if not take:
		p.clear()
		return
	p.key = key
	p.stream = take
	_level(p)
	p.play(at)


func _ensemble(dt: float, supper: bool) -> void:
	if not _thumb.stream:
		# Load both takes before sampling the live clock. Godot starts all
		# local 3D players together at its next physics update.
		var frets := _clip("thumb", true)
		var lead := _clip(_melody, true)
		if not frets or not lead:
			return
		var start := _fade.entry(_mix.score, _start)
		_play(_thumb, "thumb", frets, start)
		_play(_tune, _melody, lead, start)
		if supper:
			_play(_company, "company", _clip("company", true), start)
	elif supper and not _company.stream:
		var gut := _clip("company", true)
		_play(_company, "company", gut, fposmod(_thumb.get_playback_position(), Handoff.PERIOD))
	_company.gain = move_toward(_company.gain, .208 if supper else 0., dt*.135)
	if not supper and _company.gain == 0.:
		_company.clear()
	# Give the answering part space at supper and leave a little more
	# room for fingering and conversation once the street gets quiet.
	_thumb.gain = .341 - .14*_company.gain
	_tune.gain = (.228 if _melody == "earthen" else .274)*(.81 + .19*_day) - .19*_company.gain


func _bed(p: Source, key: String, target: float, pitch: float, dt: float) -> void:
	if target <= 0. and not p.stream:
		return
	var slew := 17. if p == _spoon else 3.65
	p.gain = lerpf(p.gain, target, 1. - exp(-dt*slew))
	if p.gain < .001:
		p.clear()
		return
	p.pitch_scale = move_toward(p.pitch_scale, pitch, dt*.71) if p.stream else pitch
	if not p.stream:
		var take := _clip(key, true)
		var offset := _rng.randf() * take.get_length() if take and p != _spoon else 0.
		_play(p, key, take, offset)


func _house(dt: float, stage: int, ready: bool, occupied: bool) -> void:
	_visitor -= dt
	# A cup put down can draw a little closed-mouth answer from the
	# other end. Never postpone that answer until after a conversation.
	if _reply_at >= 0.:
		if not ready or _guests == 0 or _trim < -2. or _age > _reply_at + .35:
			_reply_at = -1.
		elif _age >= _reply_at and not _life.stream:
			_reply_at = -1.
			_household(4 if _previous == "thanks" else 5, stage)
	if _visitor > 0. or _life.stream:
		return
	if occupied or _trim < -2.:
		_visitor = 1.5
		return
	# Every little sound has an actor. The host can lay a saucer in an
	# empty house. Cups and wordless responses wait for real neighbours.
	var count := 6 if _guests > 0 and ready else 3
	var index := _rng.randi_range(0, count-1)
	if LIFE[index] == _previous:
		index = (index+1) % count
	_household(index, stage)


func _household(index: int, stage: int) -> void:
	var key: String = LIFE[index]
	var person := _rng.randi_range(1, _guests) if index >= 3 else 0
	var point: Vector3 = SEATS[person]
	if index < 4:
		point = point.lerp(TABLE, .45)
		point.y = TABLE.y + .065
	_life.position = point
	_life.pitch_scale = _pitch * _rng.randf_range(.94, 1.04)
	if key in ["saucer", "spoon"]:
		_life.pitch_scale *= _cups
	_life.gain = .159 if index >= 4 else .115
	_play(_life, key, _clip(key, false))
	_previous = key
	_visitor = _rng.randf_range(5.3, 10.7) + 1.31*(2-_guests) + (1.4 if stage == 0 else 0.)


func _contact_point(key: String) -> Vector3:
	match key:
		"door": return DOOR
		"fruit": return SHELF - Vector3.BACK*.7
		"leaves": return SHELF
		"berry": return SHELF + Vector3.BACK*.7
		"turn", "simmer": return PLATE + Vector3.UP*.26
		"settle": return Vector3(SEATS[maxi(1, _guests)].x, .45, TABLE.z)
		"toast": return TABLE + Vector3(.0, .38, .27)
		"bell": return TABLE + Vector3(.42, .15, -.61)
	return TABLE


func touch(key: String) -> void:
	if key not in CONTACT or _leaving or not _valid() or _held() or not _audible(FX):
		return
	if _age - float(_last.get(key, -1.)) < (.12 if key == "turn" else .25):
		return
	var hand: Source
	var progress := .0
	for p in _hands:
		if not p.stream:
			hand = p
			break
		var at := p.get_playback_position()/p.stream.get_length()
		if at > progress and at > .21:
			hand = p
			progress = at
	if not hand:
		return
	_last[key] = _age
	_visitor = maxf(2.41, _visitor)
	var take := key
	if key == "turn":
		take = "turn_back" if _turn else key
		_turn = not _turn
	elif key == "toast":
		take = "toast_back" if _toast else key
		_toast = not _toast
		if _guests > 0 and not _talking and _audible(AIR):
			_reply_at = _age + _rng.randf_range(.72, 1.06)
	hand.clear()
	hand.position = _contact_point(key)
	hand.gain = CONTACT[key]
	hand.pitch_scale = 1. if key == "bell" else _pitch * _rng.randf_range(.979, 1.024)
	if key in ["serve", "toast", "berry"]:
		hand.pitch_scale *= _cups
	_trim = minf(_trim, _priority())
	_play(hand, take, _clip(take, false))
	set_process(true)


func tick(dt: float, eye_global: Vector3, state: Dictionary) -> void:
	if not _mix or _leaving:
		return
	if not _valid():
		drop()
		return
	if _held() or not is_finite(dt) or dt < 0. or not eye_global.is_finite():
		hush()
		return
	dt = minf(.2, dt)
	_age += dt
	_ears = to_local(eye_global)
	_day = clampf(state.get("day", _day), 0., 1.)
	_guests = clampi(state.get("guests", 0), 0, 2)
	_talking = state.get("talking", -1) >= 0
	_trim = minf(_priority(), _trim + dt*19.)
	var ready: bool = state.get("ready", false)
	var tending: bool = state.get("tending", false)
	var heat := smoothstep(.05, 1., state.get("heat", 0.))
	var pressure := heat*heat
	if _audible(MUSIC) and not _alert():
		_ensemble(dt, ready and _guests > 0)
	if _audible(AIR):
		_bed(_street, _outside, .059 + .072*_day, _pitch, dt)
		_bed(_iron, "iron", .089 + .094*heat, _pitch*(.94 + .07*heat), dt)
		_bed(_vapour, "vapour", pressure*(.112 if tending else .154), _pitch*(.87 + .16*heat), dt)
		_house(dt, state.get("stage", 0), ready, tending or state.get("toast", 0.) > 0.)
	if _audible(FX):
		var angle: float = TAU*state.get("stirring", 0.)
		var weight := .93 + .054*clampi(state.get("flavour", -1), 0, 2)
		_spoon.position = PLATE + Vector3(.158*cos(angle), .278, .158*sin(angle))
		_bed(_spoon, "stir", .196 + .037*sin(angle) if tending else 0., _pitch*weight, dt)
	set_process(true)


func _process(dt: float) -> void:
	# The host can stop ticking at a curtain, pause or profile change.
	if not _valid():
		drop()
		return
	if _held():
		hush()
		return
	if _leaving:
		_tail = maxf(0., _tail - _release*dt)
		if _tail <= 0.:
			hush()
			return
	var music := _audible(MUSIC)
	var air := _audible(AIR)
	var fx := _audible(FX)
	if music and _thumb.stream:
		var alert := _alert()
		var speed := 6. if alert else _return if _leaving else .91
		if _leaving or alert or _fade.settled(_mix.score, _thumb, _tune, _company, dt):
			_fade.scale(_mix, 0. if _leaving or alert else 1., dt*speed)
		if alert and _fade.amount == 0.:
			# A warning can change the active program. Rejoin its new
			# clock after the warning, without decoding a silent trio.
			_thumb.clear()
			_tune.clear()
			_company.clear()
			_fade.release(_mix)
	elif _fade.amount > 0.:
		_fade.release(_mix)
	# Use the real listener after ShipSound has updated the walker pivot.
	if _mix.spatial.ears.is_current():
		_ears = to_local(_mix.spatial.ears.global_position)
	var live := false
	for p in _voices:
		if not p.stream:
			continue
		if not (music if p.bus == MUSIC else air if p.bus == AIR else fx):
			p.clear()
		else:
			_level(p)
			live = true
	set_process(live)


func leave(seconds := .45) -> void:
	if _leaving:
		return
	_leaving = true
	if seconds <= 0. or not is_processing():
		hush()
		return
	_release = 1. / seconds
	_return = _fade.amount * _release


func hush() -> void:
	set_process(false)
	for p in _voices:
		p.clear()
	_fade.release(_mix)
	_trim = 0.
	_reply_at = -1.
	_last.clear()


func drop() -> void:
	hush()
	_clips.clear()
	_mix = null


func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_FOCUS_OUT and _mix:
		hush()


func _exit_tree() -> void:
	drop()
