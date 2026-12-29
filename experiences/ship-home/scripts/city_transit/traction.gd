# SPDX-License-Identifier: GPL-3.0-or-later
extends RefCounted
## Two spatial emitters for the entire line. Reuse immutable streams already
## held by ShipSound, never its playback state or its networked sound hooks.
const Line = preload("line.gd")
const Passage = preload("passage.gd")
const RANGE := 33.
var _root: Node3D
var _motor: AudioStreamPlayer3D
var _cab: AudioStreamPlayer3D
var _last := -1
var _stop := -1
var _phase := Passage.FREE
var _moving := false
var _paused := false
var _gain := -52.

func mount(parent: Node3D) -> void:
	_root = parent

func _voice(bus: StringName) -> AudioStreamPlayer3D:
	var voice := AudioStreamPlayer3D.new()
	voice.process_mode = Node.PROCESS_MODE_PAUSABLE
	voice.bus = bus
	voice.unit_size = 5.
	voice.max_distance = RANGE
	voice.max_db = -10.
	voice.panning_strength = .76
	voice.attenuation_filter_cutoff_hz = 7600.
	_root.add_child(voice)
	return voice

func _play(mix, key: String, at: Vector3, db: float, rate: float) -> void:
	if mix.values.get("Effects",0) <= 0 or not mix.samples.has(key):
		return
	if not _cab:
		_cab = _voice(&"Effects")
	_cab.position = at
	_cab.volume_db = db
	_cab.pitch_scale = rate
	_cab.stream = mix.samples[key]
	_cab.play()

func pause() -> void:
	if _paused:
		return
	_paused = true
	for voice in [_motor,_cab]:
		if is_instance_valid(voice):
			voice.stream_paused = true

func stop() -> void:
	for voice in [_motor,_cab]:
		if is_instance_valid(voice):
			voice.stop()
			voice.stream = null
			voice.stream_paused = false
	_last = -1
	_stop = -1
	_phase = Passage.FREE
	_paused = false
	_gain = -52.

func update(mix, walker, line: Line, ride: Passage, dt: float) -> void:
	if not is_instance_valid(mix) or not mix.enabled or not is_instance_valid(walker) \
			or not walker.is_inside_tree() or mix.values.get("Game volume",0) <= 0:
		if _last >= 0:
			stop()
		return
	if mix.silent:
		pause()
		return
	if _paused:
		for voice in [_motor,_cab]:
			if is_instance_valid(voice):
				voice.stream_paused = false
		_paused = false
	var ear := _root.to_local(walker.global_position)
	var nearest := ride.car
	if nearest < 0:
		var best := RANGE*RANGE
		for run in line.cars:
			var d := run.frame.origin.distance_squared_to(ear)
			if d < best:
				best = d
				nearest = run.car
	if nearest < 0:
		if _last >= 0:
			stop()
		return
	var run := line.cars[nearest]
	var demand := run.speed/Line.LIMIT
	var cabin := ride.car >= 0
	var trim := -7. if mix.duck > 0. or mix.danger > 0. else 0.
	var hub := run.frame*Vector3(0,-.42,1.77)
	if mix.values.get("Ambience",0) > 0 and mix.beds.has("field"):
		if not _motor:
			_motor = _voice(&"Ambience")
		_motor.position = hub
		_motor.pitch_scale = move_toward(_motor.pitch_scale,.74+demand*.49,dt*.9)
		var goal := (-24. if cabin else -20.)+demand*6.+trim
		_gain = move_toward(_gain,goal,dt*48.)
		_motor.volume_db = _gain
		if not _motor.playing:
			_motor.stream = mix.beds["field"].stream
			_motor.play()
	elif _motor and _motor.playing:
		_motor.stop()
	if _phase != ride.mode and ride.mode in [Passage.ASCEND,Passage.DESCEND]:
		_play(mix,"lift",ride.carrier.origin,-15.+trim,1.09 if ride.mode == Passage.ASCEND else .91)
	elif _phase == Passage.ASCEND and ride.mode == Passage.ABOARD:
		_play(mix,"latch",hub,-16.+trim,1.14)
	elif _last == nearest and _stop != run.stop:
		_play(mix,"relay",hub,-13.+trim,1.24)
	elif _last == nearest and run.moving and not _moving:
		_play(mix,"pressure",hub,-20.+trim,1.15)
	_phase = ride.mode
	_last = nearest
	_stop = run.stop
	_moving = run.moving
