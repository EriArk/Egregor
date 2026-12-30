# SPDX-License-Identifier: GPL-3.0-or-later
extends Node3D
## Mount at the case. Only the host knows when a mechanical edge was observed.
const Take := preload("../quay_music/resonator.gd")
const BUS := &"Effects"
const LEVEL_DB := -10.
static var _clips: Dictionary[String, AudioStreamWAV] = {}
var _voice: AudioStreamPlayer3D


func _ready() -> void:
	# Match ShipSound's silent simulation / offline movie distinction.
	if AudioServer.get_driver_name() == "Dummy" and not OS.get_cmdline_args().has("--write-movie"):
		return
	if _clips.is_empty():
		_clips["clutch"] = _wind()
		_clips["in"] = _engage()
		_clips["out"] = _seat()
	process_mode = PROCESS_MODE_PAUSABLE
	_voice = AudioStreamPlayer3D.new()
	_voice.bus = BUS
	_voice.max_polyphony = 1
	_voice.volume_db = LEVEL_DB
	_voice.max_db = LEVEL_DB
	_voice.unit_size = 2.6
	_voice.max_distance = 6.6
	_voice.panning_strength = .86
	_voice.attenuation_filter_cutoff_hz = 4200.
	_voice.attenuation_filter_db = -7.
	_voice.finished.connect(_release)
	add_child(_voice)


func sound(part: String) -> void:
	# A stream also reserves the voice between play() and the first 3D mix.
	if not _voice or _voice.stream or not _clips.has(part):
		return
	if not is_inside_tree() or is_queued_for_deletion() or not can_process():
		return
	var bus := AudioServer.get_bus_index(BUS)
	if bus <= 0 or AudioServer.is_bus_mute(bus) or AudioServer.is_bus_mute(0):
		return
	_voice.stream = _clips[part]
	_voice.play()


func _release() -> void:
	if _voice and _voice.stream:
		_voice.stop()
		_voice.stream = null


func _notification(what: int) -> void:
	if what in [NOTIFICATION_PAUSED, NOTIFICATION_APPLICATION_FOCUS_OUT,
			NOTIFICATION_WM_WINDOW_FOCUS_OUT, NOTIFICATION_EXIT_TREE]:
		_release()


# A short scrape across the tooth, then the flex of the pawl. The thin
# edge dies first. The pitch settles in the first few milliseconds.
static func _pawl(s: Take, at: float, hz: float, force: float) -> void:
	s.air(at, .023, 2410., 780., .98*force, .0014, .007, 1.04)
	s.mode(at, .034, hz, .26*force, .008, .0013, 48., .003)
	s.mode(at+.0008, .021, 2.17*hz, .095*force, .0047, .001)


# All three contacts excite the same dull back plate and shorter brass lip.
static func _case(s: Take, at: float, force: float) -> void:
	s.mode(at, .100, 317., .23*force, .024, .0026, 12., .006)
	s.mode(at+.0017, .073, 689., .15*force, .016, .0016, -9., .004)
	s.air(at+.003, .058, 512., 243., .42*force, .003, .018, .76)


static func _wind() -> AudioStreamWAV:
	var s := Take.new(256, 407)
	# A quarter turn of the sixteen-tooth wheel. Load builds under the thumb.
	s.air(0., .164, 404., 1140., .31, .015, .16, 1.07)
	_pawl(s, .012, 874., .62)
	_pawl(s, .066, 899., .69)
	_pawl(s, .109, 882., .75)
	_pawl(s, .151, 861., .94)
	_case(s, .154, .81)
	return _clip(s, .083)


static func _engage() -> AudioStreamWAV:
	var s := Take.new(128, 409)
	# The light hand takes up the play in its fork.
	s.air(0., .029, 1120., 580., .38, .003, .013)
	_pawl(s, .009, 1031., .83)
	s.mode(.011, .050, 1447., .088, .011, .0015, 32., .004)
	_case(s, .013, .64)
	return _clip(s, .088)


static func _seat() -> AudioStreamWAV:
	var s := Take.new(192, 419)
	# The rim brushes its guide before the weight of the disc meets the stop.
	s.air(0., .046, 1530., 476., .52, .006, .031, .98)
	_pawl(s, .034, 804., .58)
	s.air(.036, .060, 918., 224., 1.16, .002, .017, .92)
	s.mode(.037, .141, 209., .31, .033, .003, 21., .008)
	_case(s, .039, 1.)
	return _clip(s, .085)


static func _clip(s: Take, rms: float) -> AudioStreamWAV:
	var clip := AudioStreamWAV.new()
	clip.mix_rate = Take.RATE
	clip.format = AudioStreamWAV.FORMAT_16_BITS
	clip.stereo = false
	clip.loop_mode = AudioStreamWAV.LOOP_DISABLED
	clip.data = s.pcm(rms)
	return clip
