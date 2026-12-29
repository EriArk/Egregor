# SPDX-License-Identifier: GPL-3.0-or-later
extends Node3D
## Sound only, attached at FieldLanding's origin. The coast, the player's
## contacts, the weather and the transport all have owners elsewhere.
const Banks := preload("banks.gd")
const ROOT := "res://assets/audio/brine/"
const AIR := &"Ambience"
const FX := &"Effects"
const COLOUR := {"orchard":1., "autumn":.95, "fen":.85, "reed":1.09,
	"prism":1.13, "steppe":.97, "ember":.81}
const GESTURES := ["wade", "observe", "gather", "resonate", "release"]
# Each pitch belongs to BOTH this bar and its successor in Paper Suns
# (tools/music/suite.py). The quiet underside of the rock crosses the bar.
const COMMON := [49,49,46,51,53,54,51,48, 49,53,54,51,53,49,54,51, 49,53,51,53,49,54,51,49]
const ROOT_NOTE := 51


class Voice extends AudioStreamPlayer3D:
	var key := ""
	var level := 0.
	var reach := 0.

	func clear() -> void:
		if stream:
			stop()
			stream = null
		level = 0.
		key = ""

	func mix(ears: Vector3, trim: float) -> void:
		var d := ears.distance_to(position)
		var fade := 1. - smoothstep(reach*.46, reach, d)
		if fade <= 0.:
			clear()
			return
		attenuation_filter_db = -8.*smoothstep(1.6, reach, d)
		volume_db = linear_to_db(maxf(.0001, level*fade/(1.+.014*d*d))) + trim


var _mix
var _profile := ""
var _banks: Banks
var _weather
var _biome := ""
var _colour := 1.
var _rng := RandomNumberGenerator.new()
var _clips: Dictionary[String, AudioStreamOggVorbis] = {}
var _voices: Array[Voice] = []
var _hollow: Voice
var _crest: Voice
var _pool: Voice
var _animal: Voice
var _trail: Voice
var _hands: Voice
var _stone: Voice

var _ears := Vector3.INF
var _feet := Vector3.INF
var _sampled := Vector3.INF
var _scan_in := 0.
var _trim := 0.
var _crest_in := 0.
var _pool_in := 0.
var _call_in := 0.
var _last_dive := -INF
var _next := {}
var _wait := {}
var _space := 0.


func _voice(label: String, bus: StringName, reach: float, spread: float) -> Voice:
	var p := Voice.new()
	p.name = label
	p.bus = bus
	p.reach = reach
	p.process_mode = PROCESS_MODE_PAUSABLE
	p.attenuation_model = AudioStreamPlayer3D.ATTENUATION_DISABLED
	p.panning_strength = spread
	p.finished.connect(p.clear)
	_voices.append(p)
	add_child(p)
	return p


func build(ship, field) -> void:
	if _mix:
		return
	set_process(false)
	if not is_inside_tree() or not is_instance_valid(ship) or not is_instance_valid(ship.sound) \
			or not ship.sound.enabled or not field.climate or not is_instance_valid(field.littoral) \
			or field.littoral._edge.points.is_empty() or not COLOUR.has(field.climate.id):
		return
	process_mode = PROCESS_MODE_ALWAYS
	_mix = ship.sound
	_profile = ship.profile
	_banks = Banks.new(field)
	_weather = field.climate.weather
	_biome = field.climate.id
	_rng.seed = ("Brine/" + str(field.entry.key)).hash()
	_colour = COLOUR[_biome]*_rng.randf_range(.974,1.026)
	if _voices.is_empty():
		_hollow = _voice("Waterline", AIR, Banks.REACH, .67)
		_crest = _voice("Breaker", AIR, 18., 1.31)
		_pool = _voice("Runnel", AIR, Banks.POCKET, 1.53)
		_animal = _voice("Colony", AIR, Banks.POCKET, 1.47)
		_trail = _voice("Veil", FX, 6., .71)
		_hands = _voice("Palm", FX, 8., 1.19)
		_stone = _voice("Stone", FX, 10., 1.19)
	_next.clear()
	_last_dive = -INF
	hush()


func set_pools(points: PackedVector3Array) -> void:
	if _banks:
		_banks.set_pools(points)
		_scan_in = 0.


func _valid() -> bool:
	return is_inside_tree() and not is_queued_for_deletion() and not get_parent().is_queued_for_deletion() \
			and is_instance_valid(_mix) and is_instance_valid(_mix.home) and not _mix.home.closing \
			and _mix.home.profile == _profile and is_instance_valid(_banks.shore)


func _held() -> bool:
	var h = _mix.home
	var visit = h.frontier
	# Spoken replies share the choice list. Keep a quiet waterline behind
	# them, but never let a menu selection become a fresh world contact.
	var hold_menu: bool = not visit.menu.is_empty() and not visit.conversation.active() \
			and visit.get(&"contact") != "tide_pool"
	return not is_visible_in_tree() or not _mix.enabled or _mix.silent or get_tree().paused \
			or h.paused or h.suspended_for_focus or h.transit_locked or h.comms.visible \
			or not visit.active or visit.shore != get_parent() or visit.shop or visit.under.room \
			or visit.ride or visit.waterfront.busy() or hold_menu


func _audible(channel: StringName) -> bool:
	var index := AudioServer.get_bus_index(channel)
	return _mix.values.get("Game volume", 0) > 0 and _mix.values.get(channel, 0) > 0 \
			and index >= 0 and not AudioServer.is_bus_mute(0) and not AudioServer.is_bus_mute(index)


func _priority() -> float:
	if _mix.duck > 0. or _mix.danger > 0.:
		return -18.
	var h = _mix.home
	var radio = h.flight.landing.radio
	if h.frontier.conversation.active() or h.flight.avionics.receiver.playing \
			or h.companion.voice.busy() or (radio and (radio.pending or radio.player.playing)) \
			or _mix.soundings.playing():
		return -13.
	return -5. if h.frontier.waterfront.on_deck() else 0.


func _play(p: Voice, key: String, at: Vector3, gain: float, pitch: float) -> void:
	if gain <= .0001 or not at.is_finite() or _ears.distance_squared_to(at) >= p.reach*p.reach:
		return
	if not _clips.has(key):
		_clips[key] = load(ROOT + key + ".ogg") as AudioStreamOggVorbis
	var clip := _clips[key]
	if not clip or clip.loop != (p == _hollow):
		return
	p.clear()
	p.stream = clip
	p.key = key
	p.level = gain
	p.position = at
	p.pitch_scale = pitch
	p.mix(_ears, _trim)
	if p.stream:
		p.play(_rng.randf_range(0., clip.get_length()*.93) if p == _hollow else 0.)
		set_process(true)


func _pitch() -> float:
	var score = _mix.score
	if score and score.current >= 0 and _audible(&"Music") and score.names[score.current] in score.SUITE:
		var deck: AudioStreamPlayer = score.decks[score.current]
		if deck.playing and not deck.stream_paused:
			var bar := floori(deck.get_playback_position()/score.BAR) % COMMON.size()
			return pow(2., (COMMON[bar]-ROOT_NOTE)/12.)
	return _colour


# A tide pool is a physical instrument. Keep one tuning through the
# complete question and answer, even as the ambient score changes bar.
var _voice_root := 1.
func whistle(index: int, point: Vector3, first: bool) -> void:
	if index < 0 or index > 2 or not point.is_finite() or not _mix or not _valid() or _held() \
			or not _audible(FX) or not _feet.is_finite() or _feet.distance_squared_to(point)>49. \
			or _mix.home.frontier.get(&"contact") != "tide_pool":
		return
	if first:
		_voice_root = _pitch()
	_space = .88
	_trim = minf(_trim, _priority())
	_play(_stone, "stone0", point, .42, _voice_root*pow(2., [0., 4., 7.][index]/12.))


func touch(kind: String, point: Vector3, amount: float) -> void:
	if kind not in GESTURES or not point.is_finite() or not is_finite(amount) or amount <= 0. \
			or not _mix or not _valid() or _held() or not _audible(FX) or not _feet.is_finite() \
			or (not _mix.home.frontier.menu.is_empty() and not (kind in ["gather","release"] \
			and _mix.home.frontier.get(&"contact") == "tide_pool")) \
			or _feet.distance_squared_to(point) > 49. or _wait.get(kind, 0.) > 0.:
		return
	var count := 3 if kind == "wade" else 2
	var pick: int = _next.get(kind, -1)
	pick = _rng.randi_range(0, count-1) if pick < 0 else (pick+_rng.randi_range(1,count-1))%count
	_next[kind] = pick
	_trim = minf(_trim, _priority())
	var power := clampf(amount, 0., 1.)
	var pitch := _rng.randf_range(.945, 1.056)*(.64 + .36*_colour)
	var key := ("stone" if kind == "resonate" else kind) + str(pick)
	_wait[kind] = .15 if kind == "wade" else .26
	if kind == "wade":
		# No heel strike. Soles already carries mass, material and gait.
		_play(_trail, key, point, .061+.121*power, pitch+.07*power)
		return
	_space = .94 if kind == "resonate" else .52
	if kind == "resonate":
		_play(_stone, key, point, .205+.276*power, _pitch())
	else:
		var weight := .79 if kind == "observe" else 1.
		_play(_hands, key, point, (.214+.256*power)*weight, pitch)


func _pressure(dt: float, tide: float, push: float, rain: float) -> void:
	var point := _banks.water
	var switch_bank := point.is_finite() and _hollow.stream and _hollow.position.distance_squared_to(point)>25.
	var target := .069 + .036*tide + .024*push + .014*rain
	if not point.is_finite() or switch_bank:
		target = 0.
	if not _hollow.stream and target > 0.:
		_play(_hollow, "hollow_"+_biome, point, .003, .98+.04*push)
	if _hollow.stream:
		var slew := 11. if target == 0. else 3.2
		_hollow.level = lerpf(_hollow.level, target, 1.-exp(-dt*slew))
		if _hollow.level < .001:
			_hollow.clear()
		elif target > 0.:
			_hollow.position = _hollow.position.lerp(point, 1.-exp(-dt*13.))
			_hollow.pitch_scale = move_toward(_hollow.pitch_scale, .927+.076*push+.052*tide, dt*.034)


func _break(front: Vector3, push: float, tide: float) -> void:
	var stems := _banks.growth.is_finite() and _biome in ["orchard","autumn","reed","fen"]
	var caught := stems and _rng.randf() < .63
	var span := _rng.randf_range(2.7,6.4)*(-1. if _rng.randf()<.5 else 1.)
	var point := _banks.growth if caught else _banks.breaking(front, span)
	var key := "rush" if caught else ("wrack" if tide < .42 else ("shelf" if push > .58 else "fold"))
	_play(_crest, key, point, .126+.074*push+.023*tide, _rng.randf_range(.93,1.07))
	_crest_in = _rng.randf_range(5.3,10.7) * (1.16-.25*push-.12*tide)


func _voices_at_water(dt: float, day: float, tide: float, front: Vector3) -> void:
	var wind: Vector2 = _weather.wind
	var rain := clampf(_weather.rain, 0., 1.)
	var push := clampf(wind.length()*.51 - wind.dot(_banks.normal)*.49, 0., 1.)
	_pressure(dt, tide, push, rain)
	if not _banks.water.is_finite():
		return
	_crest_in -= dt
	_pool_in -= dt
	_call_in -= dt
	# Let a genuine escape replace a decorative drip, even mid-swell.
	if _trim <= -10.:
		return
	if _feet.is_finite() and is_instance_valid(_banks.shoals) and _last_dive != _banks.shoals._clock:
		var at := _banks.dive()
		if at.is_finite():
			_last_dive = _banks.shoals._clock
			_play(_pool, "dive", at, .239, _colour)
			_pool_in = _rng.randf_range(2.7,4.2)
			_space = .57
			return
	if _space > 0.:
		return
	if _pool_in <= 0. and _banks.pool.is_finite() and not _pool.stream:
		var key := "sip" if tide > .64 else ("beads" if tide < .33 or rain > .56 else "seep")
		_play(_pool, key, _banks.pool, .223-.056*rain, _colour*_rng.randf_range(.94,1.07))
		_pool_in = _rng.randf_range(3.2,7.1)*(1.+.33*tide-.24*rain)
		_space = .48
	elif _crest_in <= 0. and not _crest.stream:
		_break(front, push, tide)
		_space = .83
	elif _call_in <= 0. and rain < .77 and _banks.colony.is_finite() and not _animal.stream:
		var dusk := 1.-day if _biome in ["fen","prism","ember"] else day
		_play(_animal, "call_"+_biome, _banks.colony, (.17+.069*dusk)*(1.-.55*rain), _rng.randf_range(.91,1.08))
		_call_in = _rng.randf_range(10.,17.)*(1.3-.42*dusk)
		_space = 1.06


func _levels(air: bool, fx: bool) -> void:
	var live := false
	for p in _voices:
		if not p.stream:
			continue
		if not (air if p.bus == AIR else fx):
			p.clear()
			continue
		p.mix(_ears, _trim - (4. if _space > 0. and _stone.stream and p.bus == AIR else 0.))
		live = live or p.stream != null
	set_process(live)


func tick(dt: float, eye_global: Vector3, day: float, tide: float, feet: Vector3) -> void:
	if _mix == null:
		return
	if not _valid():
		drop()
		return
	if _held() or not is_finite(dt) or dt < 0. or dt > .75 or not eye_global.is_finite() \
			or not is_finite(day) or not is_finite(tide):
		hush()
		return
	var air := _audible(AIR)
	var fx := _audible(FX)
	if not air and not fx:
		hush()
		return
	if dt == 0.:
		_levels(air, fx)
		return
	var listener: AudioListener3D = _mix.spatial.ears
	var front := Vector3.ZERO
	var here := eye_global - global_position
	# In third person ShipSpatial puts the ears at the walker's pivot.
	if is_instance_valid(listener) and listener.is_inside_tree() and listener.is_current():
		here = listener.global_position - global_position
		front = -listener.global_basis.z
	if _ears.is_finite() and _ears.distance_squared_to(here) > 144.:
		hush()
	_ears = here
	_feet = feet
	_trim = minf(_priority(), _trim+dt*22.)
	_space = maxf(0., _space-dt)
	for kind in _wait:
		_wait[kind] = maxf(0., _wait[kind]-dt)
	if air:
		_scan_in -= dt
		if _scan_in <= 0. or _sampled.distance_squared_to(here) > 2.25:
			_banks.scan(here)
			_sampled = here
			_scan_in = .21 if _banks.water.is_finite() else .52
		_voices_at_water(dt, clampf(day, 0., 1.), clampf(tide, 0., 1.), front)
	else:
		_scan_in = 0.
	_levels(air, fx)


func _process(_dt: float) -> void:
	# The host may stop ticking during a hold. No event or clock lives here.
	if not _valid():
		drop()
	elif _held():
		hush()
	else:
		var priority := _priority()
		if priority < _trim:
			_trim = priority
			_levels(_audible(AIR), _audible(FX))


func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_FOCUS_OUT and _mix:
		hush()


func hush() -> void:
	set_process(false)
	for p in _voices:
		p.clear()
	_wait.clear()
	if _banks and is_instance_valid(_banks.shoals):
		_last_dive = _banks.shoals._clock
	_ears = Vector3.INF
	_feet = Vector3.INF
	_sampled = Vector3.INF
	_scan_in = 0.
	_trim = 0.
	_space = 0.
	_crest_in = 1.61
	_pool_in = .71
	_call_in = 4.31


func drop() -> void:
	hush()
	_clips.clear()
	_banks = null
	_weather = null
	_mix = null


func _exit_tree() -> void:
	drop()
