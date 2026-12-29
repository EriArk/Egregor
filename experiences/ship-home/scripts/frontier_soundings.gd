# SPDX-License-Identifier: GPL-3.0-or-later
extends Node
## Add once under ShipSound. Trigger field() only on an accepted observation,
## replay() on an explicit listen, stop() on Back/abort/departure. The host
## owns discovery and timing. Finishing or losing a voice never earns a record.

const BIOMES := ["orchard", "autumn", "fen", "reed", "prism", "steppe", "ember"]
const ROOT := "res://assets/soundings/"
const DURATION := 7.2
# At five metres Godot applies another ~5 dB of roll-off and centre pan.
const FIELD_DB := -2.5
const REPLAY_DB := -6.5
const CONTACT_DB := -10.

var current := ""
var _field := AudioStreamPlayer3D.new()
var _journal := AudioStreamPlayer.new()
var _lever := AudioStreamPlayer.new()
var _mix
var _voice
var _parked := ""
var _profile := ""
var _trim := 0.


func _init() -> void:
	# Watch for mute / profile changes even while the game is paused.
	process_mode = PROCESS_MODE_ALWAYS
	for player in [_field, _journal, _lever]:
		player.process_mode = PROCESS_MODE_PAUSABLE
		player.bus = &"Effects"
		add_child(player)
	# The journal runs in Start, where the game tree is paused.
	_journal.process_mode = PROCESS_MODE_ALWAYS
	# A bank of trees is broader than a point source. One gentle distance
	# roll-off, without a near-field boost or a change of pitch at camera cuts.
	_field.attenuation_model = AudioStreamPlayer3D.ATTENUATION_DISABLED
	_field.panning_strength = .75
	_field.max_distance = 24.


func _ready() -> void:
	set_process(false)


func _enter_tree() -> void:
	_mix = get_parent()


func _exit_tree() -> void:
	stop()
	_mix = null


func field(biome: String, world_point: Vector3) -> bool:
	if not world_point.is_finite():
		return false
	return _begin(biome, _field, world_point)


func replay(biome: String) -> bool:
	return _begin(biome, _journal, Vector3.ZERO)


func playing() -> bool:
	return _voice != null and (_voice.playing or _voice.stream_paused)


func replaying() -> bool:
	return _voice == _journal and playing()


# Recording and History share the bank. A paused field visit still owns
# its position in the take, even when listening to the same biome in Start.
func stop_replay() -> void:
	if _voice != _journal:
		return
	_journal.stop()
	_journal.stream = null
	current = _parked
	_parked = ""
	if current != "" and _field.stream:
		_voice = _field
		_field.stream_paused = _held(_field)
	else:
		_voice = null
		current = ""
		if not _lever.stream:
			set_process(false)


func contact() -> bool:
	if not _ready_to_play() or _lever.playing:
		return false
	var clip := _load_take("contact")
	if not clip:
		return false
	if not _voice:
		_trim = _priority()
	_lever.stream = clip
	_lever.volume_db = CONTACT_DB + _trim
	_lever.play()
	set_process(true)
	return true


func stop() -> void:
	for player in [_field, _journal, _lever]:
		player.stop()
		player.stream = null
	current = ""
	_parked = ""
	_voice = null
	set_process(false)


func _begin(biome: String, player, point: Vector3) -> bool:
	if biome not in BIOMES or not _ready_to_play(player):
		return false
	if _voice == player and playing() and (player == _field or current == biome):
		return false
	var clip := _load_take(biome)
	if not clip:
		return false
	if player == _journal and _voice == _field and _held(_field) and playing():
		_parked = current
		_field.stream_paused = true
	elif _voice:
		_voice.stop()
		_voice.stream = null
	if player == _field:
		_parked = ""
	current = biome
	_voice = player
	if player == _field:
		_field.global_position = point
	_trim = _priority()
	player.stream = clip
	player.volume_db = (FIELD_DB if player == _field else REPLAY_DB) + _trim
	player.play()
	set_process(true)
	return true


static func _load_take(key: String) -> AudioStreamOggVorbis:
	var path := ROOT + key + ".ogg"
	if not ResourceLoader.exists(path):
		return null
	var clip := load(path) as AudioStreamOggVorbis
	return clip if clip and not clip.loop else null


func _audible() -> bool:
	if not is_inside_tree() or is_queued_for_deletion() or not _mix.enabled:
		return false
	if not is_instance_valid(_mix.home) or _mix.home.closing:
		return false
	var effects := AudioServer.get_bus_index(&"Effects")
	return effects >= 0 and not AudioServer.is_bus_mute(effects) and not AudioServer.is_bus_mute(0) \
		and _mix.values.get("Effects", 0) > 0 and _mix.values.get("Game volume", 0) > 0


func _held(player = null) -> bool:
	var home = _mix.home
	if _mix.silent or home.suspended_for_focus or home.transit_locked:
		return true
	if player == _journal and home.paused and get_tree().paused:
		var menu = home.get("menu")
		return not menu or not menu.visible or menu.page != "journal"
	return get_tree().paused or home.paused


func _ready_to_play(player = null) -> bool:
	if not _audible() or _held(player):
		return false
	if _profile != _mix.home.profile:
		stop()
		_profile = _mix.home.profile
	return true


func _priority() -> float:
	if _mix.duck > 0. or _mix.danger > 0.:
		return -14.
	var ship = _mix.home
	var radio = ship.flight.landing.radio
	if ship.flight.avionics.receiver.playing or ship.companion.voice.busy() or (radio and radio.player.playing):
		return -10.
	return 0.


func _process(dt: float) -> void:
	if not _audible() or _profile != _mix.home.profile:
		stop()
		return
	for player in [_voice, _lever]:
		if player and player.stream:
			var hold := _held(player)
			if player.stream_paused != hold:
				player.stream_paused = hold
	if _held(_voice):
		return
	if _voice == _journal and not playing():
		stop_replay()
		return
	if _voice and not playing():
		_voice.stream = null
		_voice = null
		current = ""
	if _lever.stream and not _lever.playing:
		_lever.stream = null
	if not _voice and not _lever.playing:
		set_process(false)
		return
	# Never write the mixer's own duck, music, radio or global bus levels.
	var goal := _priority()
	_trim = move_toward(_trim, goal, dt * (180. if goal < _trim else 22.))
	if _voice:
		_voice.volume_db = (FIELD_DB if _voice == _field else REPLAY_DB) + _trim
	if _lever.playing:
		_lever.volume_db = CONTACT_DB + _trim
