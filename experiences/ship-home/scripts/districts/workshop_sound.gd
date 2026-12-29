# SPDX-License-Identifier: GPL-3.0-or-later
extends RefCounted
## The visit owns the workshop. The workshop owns all three players.
## Only the host knows that a commission succeeded. No audio completion
## calls back into the visit, rolls world RNG or changes a mixer bus.

const ROOT := "res://assets/workshop_sound/"
const ROOMS := {
	"mine": "hearth", "fishery": "hearth", "homes": "hearth", "glass": "hearth",
	"nursery": "cistern", "research": "cistern", "coolant": "cistern",
	"council": "rafters", "exchange": "rafters", "range": "rafters", "lodge": "rafters", "loom": "rafters",
}
const TASKS := ["work", "turn", "detail"]
const CHILD := ^"WorkshopSound"


static func enter(v, shop) -> void:
	if not is_instance_valid(shop) or not shop.is_inside_tree() or shop.is_queued_for_deletion():
		return
	if shop.has_node(CHILD) or shop.craft not in ROOMS or not shop.desk.is_finite():
		return
	var mix = v.ship.sound
	if not is_instance_valid(mix) or not mix.enabled or not is_instance_valid(mix.home):
		return
	var sound := Interior.new()
	sound.name = "WorkshopSound"
	sound.mount(mix, shop)
	shop.add_child(sound)


static func desk(shop, commissioned := false) -> void:
	if is_instance_valid(shop) and not shop.is_queued_for_deletion():
		var sound := shop.get_node_or_null(CHILD) as Interior
		if sound:
			sound.respond(commissioned)


static func leave(shop) -> void:
	if not is_instance_valid(shop):
		return
	var sound := shop.get_node_or_null(CHILD) as Interior
	if sound:
		sound.stop()
		sound.queue_free()


# Called by the island mixer in place of open-air beds and the cargo hoist.
# Leave weather on the other side of the wall. ShipSound handles the fade.
static func interior(wanted: Dictionary) -> void:
	for key in ["port", "birds", "marsh", "tide"]:
		wanted.erase(key)
	if wanted.has("windscape"):
		wanted.windscape *= .085


# Read only this room's six compressed clips. One request at a time on
# Godot's own pool, polled only by the room. No completion callback can
# outlive the visit or play an interaction after a mute or profile change.
class Takes extends RefCounted:
	const HAND := ["desk", "order"]
	var paths := {}
	var clips := {}
	var _pending := ""
	var _state := -1

	func _init(craft: String) -> void:
		paths.air = ROOT + ROOMS[craft] + ".ogg"
		for key in ["work", "desk", "order", "turn", "detail"]:
			paths[key] = ROOT + craft + "_" + key + ".ogg"

	func _store(key: String, clip: AudioStreamOggVorbis) -> void:
		var valid := clip and clip.loop == (key == "air") and clip.get_length() > 0.
		clips[key] = clip if valid else null

	func _collect() -> void:
		_store(_pending, ResourceLoader.load_threaded_get(paths[_pending]) as AudioStreamOggVorbis)
		_pending = ""
		_state = -1

	func prepare(room: bool, effects: bool, hold: bool) -> void:
		var state := int(room) + 2 * int(effects) + 4 * int(hold)
		if _pending != "":
			var status := ResourceLoader.load_threaded_get_status(paths[_pending])
			if status != ResourceLoader.THREAD_LOAD_IN_PROGRESS:
				_collect()
		if state == _state:
			return
		_state = state
		for key: String in paths:
			if not (effects if key in HAND else room):
				clips.erase(key)
			elif not hold and _pending == "" and key not in clips:
				var path: String = paths[key]
				if ResourceLoader.exists(path) and ResourceLoader.load_threaded_request(path, "AudioStreamOggVorbis") == OK:
					_pending = key
				else:
					clips[key] = null

	func response(key: String) -> AudioStreamOggVorbis:
		# A fast walker can reach the desk before the first reads finish.
		# Resolve just the requested hand motion now. Never queue the event.
		if _pending == key:
			_collect()
		if key not in clips:
			var path: String = paths[key]
			_store(key, load(path) as AudioStreamOggVorbis if ResourceLoader.exists(path) else null)
			_state = -1
		return clips[key]

	func release() -> void:
		# A very early exit can have one outstanding read. Balance each
		# successful request exactly once, then drop its result here.
		if _pending != "":
			_collect()
		clips.clear()


class Interior extends Node3D:
	const AIR_DB := -19.
	const WORK_DB := -8.
	const DESK_DB := -6.
	const ORDER_DB := -4.
	var air := AudioStreamPlayer.new()
	var tool := AudioStreamPlayer3D.new()
	var hand := AudioStreamPlayer3D.new()
	var _mix
	var _profile := ""
	var _craft := ""
	var _desk: Vector3
	var _drive: MeshInstance3D
	var _sample: Node3D
	var _pivot: Vector3
	var _last_gap := 0.
	var _rng := RandomNumberGenerator.new()
	var _rest := 0.
	var _task := -1
	var _remaining: Array[int] = []
	var _trim := 0.
	var _withdraw := 0.
	var _fade := 0.
	var _ordered := false
	var _takes: Takes

	func mount(mix, shop) -> void:
		_mix = mix
		_profile = mix.home.profile
		_craft = shop.craft
		_takes = Takes.new(_craft)
		_desk = shop.desk
		# Use the moving equipment and the worker's tray when fitted.
		# Workshop names its children after their baked mesh paths.
		_drive = shop.get_node_or_null(NodePath(("drive_" + _craft).to_pascal_case())) as MeshInstance3D
		_sample = shop.get_node_or_null(NodePath(("sample_" + _craft).to_pascal_case())) as Node3D
		if _drive and _drive.mesh:
			_pivot = _drive.mesh.get_meta("pivot", _drive.position)
		# A private pattern per arrival, independent of the district seed.
		_rng.seed = _craft.hash() ^ roundi(mix.time * 1000.)
		_rest = .12 if _drive else _rng.randf_range(.38, .83)
		process_mode = PROCESS_MODE_ALWAYS
		for player in [air, tool, hand]:
			player.bus = &"Effects" if player == hand else &"Ambience"
			player.process_mode = PROCESS_MODE_PAUSABLE
			add_child(player)
		for point in [tool, hand]:
			# Cap near gain and use just the native roll-off and listener.
			point.unit_size = 1.75
			point.max_distance = 14.
			point.panning_strength = 1.24
			point.attenuation_filter_cutoff_hz = 4800.
			point.attenuation_filter_db = -10.
		hand.position = _desk
		_trim = _priority()

	func _valid() -> bool:
		return is_inside_tree() and not is_queued_for_deletion() and not get_parent().is_queued_for_deletion() \
				and is_visible_in_tree() and is_instance_valid(_mix) and is_instance_valid(_mix.home) \
				and not _mix.home.closing and _profile == _mix.home.profile

	func _enabled(bus: StringName) -> bool:
		var index := AudioServer.get_bus_index(bus)
		return _mix.enabled and _mix.values.get("Game volume", 0) > 0 and _mix.values.get(bus, 0) > 0 \
				and index >= 0 and not AudioServer.is_bus_mute(0) and not AudioServer.is_bus_mute(index)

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

	func _release(player) -> void:
		if player.stream:
			player.stop()
			player.stream = null

	func stop() -> void:
		set_process(false)
		for player in [air, tool, hand]:
			_release(player)
		_takes.release()
		_mix = null

	func _exit_tree() -> void:
		stop()

	func _level(point: AudioStreamPlayer3D, db: float) -> void:
		point.volume_db = db + _trim
		point.max_db = point.volume_db

	func respond(commissioned: bool) -> void:
		if not _valid() or _held() or not _enabled(&"Effects"):
			return
		# One pair of hands. A completed order can interrupt the greeting.
		if hand.playing and (_ordered or not commissioned):
			return
		var clip := _takes.response("order" if commissioned else "desk")
		if not clip:
			return
		_ordered = commissioned
		_trim = minf(_trim, _priority())
		_level(hand, ORDER_DB if commissioned else DESK_DB)
		hand.position = _desk
		hand.stream = clip
		hand.pitch_scale = _rng.randf_range(.974, 1.024)
		hand.play()
		_rest = maxf(_rest, 1.4)

	# Listen for the actual downstroke, shuttle reversal or indexed rack
	# advance. An idle tool can skip many contacts. Never run a second clock.
	func _contact() -> bool:
		if not is_instance_valid(_drive):
			return true
		var gap: float
		match _craft:
			"mine": gap = _drive.position.y - _pivot.y - .039
			"loom": gap = .51 - absf(_drive.position.x - _pivot.x)
			"research": gap = cos(6. * _drive.rotation.y) - .958
			_: return true
		var hit := _last_gap > 0. and gap <= 0.
		_last_gap = gap
		return hit

	func _work(contact: bool) -> void:
		# Play all three phrases before reusing one. Start a visit at the
		# machine and avoid repeats at the boundary between two sets.
		if _remaining.is_empty():
			for index in TASKS.size():
				_remaining.insert(_rng.randi_range(0, _remaining.size()), index)
			if _task < 0 and is_instance_valid(_drive):
				_remaining.erase(0)
				_remaining.append(0)
			elif _remaining.back() == _task:
				_remaining.reverse()
		if TASKS[_remaining.back()] not in _takes.clips or (_remaining.back() == 0 and not contact):
			return
		_task = _remaining.pop_back()
		_rest = _rng.randf_range(1.65, 4.4)
		var clip: AudioStreamOggVorbis = _takes.clips[TASKS[_task]]
		if not clip:
			return
		tool.unit_size = 2.65 if _task == 0 and is_instance_valid(_drive) else 1.75
		tool.position = _source()
		_level(tool, WORK_DB - _withdraw)
		tool.stream = clip
		tool.pitch_scale = _rng.randf_range(.958, 1.036)
		tool.play()

	func _source() -> Vector3:
		if _task == 0 and is_instance_valid(_drive):
			return _drive.position
		if _task == 2 and is_instance_valid(_sample):
			return _sample.position + Vector3.UP * .08
		var worker = get_parent().worker
		if not is_instance_valid(worker) or not worker.is_inside_tree():
			return _desk
		var reach := to_local(worker.global_position) + Vector3.UP * 1.12
		return _desk.lerp(reach, .88 if _task == 1 else .26)

	func _process(dt: float) -> void:
		if not _valid():
			stop()
			return
		var room := _enabled(&"Ambience")
		if not room:
			_release(air)
			_release(tool)
			_fade = 0.
		var effects := _enabled(&"Effects")
		if not effects:
			_release(hand)
		var hold := _held()
		var ear := to_local(_mix.spatial.ears.global_position)
		var extent := minf(ear.distance_to(_desk), ear.distance_to(get_parent().gate))
		var inside := 1. - smoothstep(6., 11., extent)
		_takes.prepare(room and inside > 0., effects and extent < hand.max_distance, hold)
		for player in [air, tool, hand]:
			if not player.stream:
				continue
			if player.stream_paused != hold:
				player.stream_paused = hold
			if not hold and not player.playing:
				_release(player)
		if hold:
			_last_gap = 0.
			return
		dt = minf(dt, .1)
		var goal := _priority()
		_trim = move_toward(_trim, goal, dt * (180. if goal < _trim else 22.))
		if hand.playing:
			if _ordered and is_instance_valid(_sample):
				# The hand leaves the bell as the real sample slides forward.
				var u := smoothstep(.074, .56, hand.get_playback_position())
				hand.position = _desk.lerp(_sample.position + Vector3.UP * .08, u)
			_level(hand, ORDER_DB if _ordered else DESK_DB)
		if not room:
			_last_gap = 0.
			return
		# Diffuse stereo air stays inside. No pan or pitch jumps when the
		# camera switches between the walker's shoulder and first person.
		# Begin the ramp with the decoded sound even on slow storage.
		if air.stream or "air" in _takes.clips or inside == 0.:
			_fade = move_toward(_fade, inside, dt * 1.7)
		air.volume_db = AIR_DB + _trim + linear_to_db(maxf(.0001, _fade))
		if _fade == 0.:
			_release(air)
			_release(tool)
		elif not air.stream and _takes.clips.get("air"):
			air.stream = _takes.clips.air
			air.play(fposmod(_mix.time, air.stream.get_length()))
		_withdraw = move_toward(_withdraw, 12. if hand.playing else 0., dt * (140. if hand.playing else 14.))
		var contact := _contact()
		if tool.playing:
			if _task == 1 or is_instance_valid(_drive) or is_instance_valid(_sample):
				tool.position = _source()
			_level(tool, WORK_DB - _withdraw)
		elif not hand.playing and inside > .05:
			_rest -= dt
			if _rest <= 0.:
				_work(contact)
