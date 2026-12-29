# SPDX-License-Identifier: GPL-3.0-or-later
extends Node3D
## Child of a confirmed FieldSkids. The host calls pose after solving the
## gear. Nothing here advances flight, moves the listener or writes mix state.
const Skids := preload("frontier_skids.gd")
const ROOT := "res://assets/groundfx/"
const ROTOR := 0
const WASH := 1
const JACK := 2
const CAR := 3
const LOAD := 4


class Voice extends AudioStreamPlayer3D:
	var level := 0.

	func _init() -> void:
		process_mode = PROCESS_MODE_PAUSABLE
		bus = &"Effects"
		# The field lens tracks a 12 m hull from 26–48 m. Limit near gain
		# when the listener cuts from this view to the pilot at the lift.
		unit_size = 26.
		max_distance = 96.
		panning_strength = 2.05
		attenuation_filter_cutoff_hz = 5100.
		attenuation_filter_db = -13.

	func gain(trim: float) -> void:
		volume_db = level + trim
		max_db = volume_db

	func release() -> void:
		stop()
		stream = null


var _mix
var _gear: Skids
var _car: Node3D
var _profile := ""
var _voices: Array[Voice] = []
var _trim := 0.
var _rising := false
var _progress := 0.
var _dock := 0.
var _first := 0.
var _last := 0.
var _locked := false
var _heavy := false
# On a level site both pairs are tied. Use opposite sides of the lens.
var _high := 2
var _low := 1


func _ready() -> void:
	process_mode = PROCESS_MODE_ALWAYS
	set_process(false)
	_gear = get_parent() as Skids
	if not _gear or _gear.legs.size() != 4:
		_gear = null
		return
	_car = _gear.get_node_or_null("Car")
	# The skids solve take-up from the height of each triangle. Choose
	# contact positions once, then use the actual dampers to trigger them.
	for i in 4:
		if _gear.legs[i].take_up > _gear.legs[_high].take_up:
			_high = i
		if _gear.legs[i].take_up < _gear.legs[_low].take_up:
			_low = i


func _exit_tree() -> void:
	stop()
	_car = null
	_gear = null
	_mix = null


func stop() -> void:
	for voice in _voices:
		if voice.stream:
			voice.release()
	set_process(false)


func settle() -> void:
	# An explicit skip jumps straight to the walking pose. Never synthesize
	# intermediate events. On a normal handoff the latch may finish nearby.
	if _progress < 1.:
		stop()
	_progress = 1.
	_dock = 1.
	_first = 1.
	_last = 1.
	_locked = true


func _audible() -> bool:
	if not is_instance_valid(_mix) or not _mix.enabled or not is_instance_valid(_mix.home):
		return false
	var bus := AudioServer.get_bus_index(&"Effects")
	return _profile == _mix.home.profile and not _mix.home.closing and bus >= 0 \
			and not AudioServer.is_bus_mute(bus) and not AudioServer.is_bus_mute(0) \
			and _mix.values.get("Effects", 0) > 0 and _mix.values.get("Game volume", 0) > 0


func _held() -> bool:
	var home = _mix.home
	return get_tree().paused or _mix.silent or home.paused or home.suspended_for_focus or home.transit_locked


func _priority() -> float:
	if _mix.duck > 0. or _mix.danger > 0.:
		return -14.
	var home = _mix.home
	var radio = home.flight.landing.radio
	if home.flight.avionics.receiver.playing or home.companion.voice.busy() or (radio and radio.player.playing):
		return -10.
	return 0.


func _play(slot: int, key: String, point: Vector3, db: float, pitch := 1.) -> void:
	var path := ROOT + key + ".ogg"
	if not ResourceLoader.exists(path):
		return
	var clip := load(path) as AudioStreamOggVorbis
	if not clip or clip.loop != (slot == ROTOR):
		return
	var voice := _voices[slot]
	voice.stream = clip
	voice.position = point
	voice.level = db
	voice.gain(_trim)
	voice.pitch_scale = pitch
	voice.play()
	set_process(true)


func _process(dt: float) -> void:
	if not _audible():
		stop()
		return
	var hold := _held()
	var active := false
	if not hold:
		var goal := _priority()
		_trim = move_toward(_trim, goal, dt * (180. if goal < _trim else 22.))
	for voice in _voices:
		if not voice.stream:
			continue
		if voice.stream_paused != hold:
			voice.stream_paused = hold
		if not hold and not voice.playing:
			voice.release()
			continue
		voice.gain(_trim)
		active = true
	set_process(active)


func _drive(rise: float, climate, before: float) -> void:
	# The rings give up their load to the dampers. On departure the pumps
	# prime before the pads unload, then accelerate into free flight.
	var pressure := 0.
	if _gear.visible:
		for leg in _gear.legs:
			pressure += .25 * leg.pressure
	var throttle := 1. - _dock
	var gain := (.35 + .17 * throttle) * (1. - .95 * pressure)
	var speed := .79 + .25 * throttle
	if _rising:
		gain = (.34 + .36 * throttle) * smoothstep(.012, .17, 1. - _progress)
		gain *= smoothstep(.0, .119, _progress)
		speed = .68 + .61 * sqrt(throttle)
	else:
		gain *= smoothstep(0., .052, _progress) * (1. - smoothstep(.77, .865, _progress))
	var drive := _voices[ROTOR]
	var source := Vector3.UP * (rise + Skids.Leg.SOCKET)
	if gain > .001:
		var db := linear_to_db(gain)
		if not drive.stream:
			_play(ROTOR, "manifold" if _heavy else "crown", source, db, speed)
		drive.position = source
		drive.level = db
		drive.pitch_scale = speed
		drive.gain(_trim)
	elif drive.stream:
		drive.release()

	var air := _voices[WASH]
	var gust: Vector2 = climate.weather.wind
	var rain: float = climate.weather.rain
	var start := before < .48 and _dock >= .48
	if _rising:
		start = before > .955 and _dock <= .955
	if start:
		_play(WASH, "wash", Vector3.ZERO, -60., 1.04 if _rising else .97)
	if air.stream:
		var spread := 1. - smoothstep(.4, 12., rise)
		var force := spread * (1. - pressure) * (.30 + .10 * gust.length() - .064 * rain)
		air.position = global_basis.inverse() * Vector3(gust.x * 5., .24, gust.y * 5.)
		air.level = linear_to_db(maxf(.0001, force))
		air.gain(_trim)
		if (_rising and rise >= 12.) or (not _rising and pressure >= .999):
			air.release()


static func _surface(climate) -> String:
	if climate.id in ["fen", "reed"] or climate.weather.rain > .62:
		return "mire"
	return "shale" if climate.id in ["prism", "ember", "steppe"] else "turf"


func pose(v, progress: float) -> void:
	if not _gear or not is_finite(progress) or _gear.is_queued_for_deletion():
		stop()
		return
	if not _mix:
		if not is_instance_valid(v.ship.sound) or not is_instance_valid(v.ship.sound.home):
			return
		_mix = v.ship.sound
		_profile = _mix.home.profile
		_heavy = v.shore.hull.industrial
	var launch: bool = v.descent.rising and not _rising
	if launch:
		stop()
		_rising = true
	# Consume edges even on mute. A large discontinuity cancels old layers
	# and cannot dump several missed transients into one audio buffer.
	var step := (_progress - progress) if _rising else (progress - _progress)
	if step < 0.:
		return
	var before := _dock
	var first := _first
	var last := _last
	var locked := _locked
	_progress = progress
	_dock = smoothstep(0., 1., progress)
	_first = _gear.legs[_high].pressure if _gear.visible else 0.
	_last = _gear.legs[_low].pressure if _gear.visible else 0.
	_locked = _gear.locked
	if step > .07 or not _audible():
		stop()
		return
	if _held():
		return
	if _voices.is_empty():
		for i in 5:
			var player := Voice.new()
			if i == ROTOR:
				player.panning_strength = 1.1
			add_child(player)
			_voices.append(player)
	if not is_processing():
		_trim = _priority()
	var rise := maxf(0., v.shore.hull.position.y - v.descent.site.hull.y)
	var pitch := .942 if _heavy else 1.018
	var offset := Vector3.UP * rise
	var mount: Vector3 = _gear.legs[0].mount + offset
	var leg: Vector3 = _gear.legs[1].damper.origin
	var car: Vector3 = _car.position if is_instance_valid(_car) else _gear.lift.deck.origin + offset
	var climate = v.shore.climate
	_drive(rise, climate, before)
	_voices[CAR].position = car
	if _rising:
		if launch:
			_play(CAR, "recover", car, -3., pitch)
		var exhaust: Vector3 = _gear.legs[2].mount + offset
		if first >= .99 and _first < .99:
			_play(LOAD, "ignite", exhaust, -.5, pitch)
		_voices[LOAD].position = exhaust
		if before > .81 and _dock <= .81:
			_play(JACK, "retract", leg, -2., pitch)
		if before > .14 and _dock <= .14:
			_play(JACK, "stow", mount, -.5, pitch)
		_voices[JACK].position = leg if _dock > .14 else mount
		return
	if before < .14 and _dock >= .14:
		_play(JACK, "receiver", mount, .0, .999 if _heavy else 1.054)
	if before < .45 and _dock >= .45:
		_play(JACK, "stroke", leg, -2., pitch)
	if _dock < .81:
		_voices[JACK].position = mount if _dock < .45 else leg
	if before < .72 and _dock >= .72:
		_play(CAR, "lower", car, -4., pitch)
	if first < .04 and _first >= .04:
		_play(LOAD, "weight", _gear.legs[_high].contact, .5, pitch)
	elif last < .8 and _last >= .8:
		var foot = _gear.legs[_low]
		var tilt := 1. - clampf(foot.normal.y, .92, 1.)
		_play(JACK, _surface(climate), foot.contact, -4., pitch + .55 * tilt)
	if _locked and not locked:
		_play(CAR, "seat", car, -7., pitch)
