# SPDX-License-Identifier: GPL-3.0-or-later
extends RefCounted
## Replay the same bench speeds through the two perceptions. Only the pilot's
## cue changes. Neither a ship, a trial nor a copy of the registry is needed.
const Traits = preload("../pilot_traits/effects.gd")
const Plant = preload("../ship_plant.gd")
const RPM := Vector2(100, 80) # The reference pair in tests/pilot_traits.gd.
const FULL_RPM := 273.0 # Machinery.animate at full load, used by ShipSpatial.
const SPIN_UP := 1.0
const CHANGE := SPIN_UP + 1.8
const END := CHANGE + 2.2

var elapsed := 0.0
var reduced := false
var readings := []
var _voices: Array[AudioStreamPlayer] = []
var _mix


static func measure(book: Traits.Career, speeds: Vector2) -> Dictionary:
	var fastest := maxf(speeds.x, speeds.y)
	var marked := -1
	for i: int in 2:
		if Traits.slower_rotor(book, speeds[i], fastest, Plant.FIELD_LIMIT):
			marked = i
	return {"threshold": Traits.value(book, "engineering", "rhythm", 100.0 - Plant.FIELD_LIMIT),
		"marked": marked}


func begin(book: Traits.Career, canvas: Control, mix) -> void:
	readings = [measure(null, RPM), measure(book, RPM)]
	if not is_instance_valid(mix):
		return
	reduced = mix.values.get("Effect intensity", 100) <= 35
	# Share the original circulating pump sample, never the running ship's
	# players or the cabin's occlusion filters. The bus owns both volume sliders.
	if not mix.enabled or mix.silent or mix.values.get("Game volume", 0) <= 0 \
			or mix.values.get("Ambience", 0) <= 0 or mix.spatial.motors.is_empty():
		return
	var pump: AudioStream = mix.spatial.motors[0].stream
	if not pump:
		return
	_mix = mix
	for i: int in 2:
		var voice := AudioStreamPlayer.new()
		voice.stream = pump
		voice.bus = &"Ambience"
		voice.volume_linear = 0.0
		canvas.add_child(voice)
		_voices.append(voice)
		voice.play()


func done() -> bool:
	return elapsed >= END


func phase() -> int:
	return -1 if elapsed < SPIN_UP else (0 if elapsed < CHANGE else 1)


func marked() -> int:
	return -1 if phase() < 0 else readings[phase()].marked


func speeds() -> Vector2:
	return RPM * minf(1.0, elapsed / SPIN_UP)


func angle(i: int) -> float:
	if reduced:
		return 0.0
	# Integral of the linear start, then constant rpm in opposite directions.
	var seconds := elapsed * elapsed / (2.0 * SPIN_UP) if elapsed < SPIN_UP else elapsed - SPIN_UP * 0.5
	return seconds * RPM[i] * TAU / 60.0 * (1.0 if i == 0 else -1.0)


func pitch(i: int) -> float:
	# ShipSpatial._cabin uses the fastest drive for both voices until the
	# operator recognises the slower one. No extra warning sample or chime.
	var pair := speeds()
	var heard := pair[i] if marked() == i else maxf(pair.x, pair.y)
	return 0.88 + 0.69 * clampf(heard / FULL_RPM, 0.0, 1.0) + i * 0.011


func advance(dt: float) -> void:
	elapsed += dt
	if done():
		finish()
		return
	if _voices.is_empty():
		return
	if not is_instance_valid(_mix) or _mix.silent:
		_silence()
		return
	var fade := smoothstep(0.0, 0.16, minf(elapsed, END - elapsed))
	var gain := fade * (0.064 + 0.085 * speeds().x / FULL_RPM)
	for i: int in _voices.size():
		_voices[i].pitch_scale = pitch(i)
		_voices[i].volume_linear = gain


func finish() -> void:
	elapsed = END
	_silence()


func _silence() -> void:
	for voice: AudioStreamPlayer in _voices:
		voice.stop()
		voice.queue_free()
	_voices.clear()
	_mix = null
