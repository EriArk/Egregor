# SPDX-License-Identifier: GPL-3.0-or-later
extends Node3D
## A disposable acoustic companion to a cavern or a surface hollow. No
## listener, bus, input, completion or persistence belongs to this node.
const ROOT := "res://assets/audio/undercurrent/"
const AIR := 1
const HANDS := 2
const COLOUR := {"orchard": -4, "autumn": 3, "steppe": 0, "ember": -2,
	"reed": 1, "fen": -4, "prism": 5}
# Open fifths actually present in the 24 bars of tools/music/suite.py,
# transposed from the F3 lamina. Both sources use the same tuning.
const FIFTH := [-4, 1, 5, 3, 0, 1, -2, 3, 5, -4, 1, -2, 0, 1, -6, 3, -4, -4, -2, 5, 5, -2, 3, -4]


# Only the selected chamber. One loader request in flight and no callbacks.
# A hand can resolve its own short take immediately on a cold arrival.
class Bank extends RefCounted:
	var paths := {}
	var groups := {}
	var ready := {}
	var pending := ""
	var flags := -1

	func add(key: String, file: String, group: int) -> void:
		paths[key] = ROOT + file + ".ogg"
		groups[key] = group

	func _store(key: String, clip: AudioStreamOggVorbis) -> void:
		ready[key] = clip if clip and clip.loop == (key in ["air", "fall"]) else null

	func _collect() -> void:
		_store(pending, ResourceLoader.load_threaded_get(paths[pending]) as AudioStreamOggVorbis)
		pending = ""
		flags = -1

	func prepare(enabled: int, hold: bool) -> void:
		if pending and ResourceLoader.load_threaded_get_status(paths[pending]) != ResourceLoader.THREAD_LOAD_IN_PROGRESS:
			_collect()
		var next := enabled + (4 if hold else 0)
		if next == flags:
			return
		flags = next
		for key: String in paths:
			if (groups[key] & enabled) == 0:
				ready.erase(key)
			elif not hold and not pending and not ready.has(key):
				var path: String = paths[key]
				if ResourceLoader.exists(path) and ResourceLoader.load_threaded_request(path, "AudioStreamOggVorbis") == OK:
					pending = key
				else:
					ready[key] = null

	func touch(key: String) -> AudioStreamOggVorbis:
		if pending == key:
			_collect()
		if not ready.has(key):
			var path: String = paths[key]
			_store(key, load(path) as AudioStreamOggVorbis if ResourceLoader.exists(path) else null)
			flags = -1
		return ready[key]

	func clear() -> void:
		if pending:
			_collect()
		ready.clear()


var air: AudioStreamPlayer
var fall: AudioStreamPlayer3D
var detail: AudioStreamPlayer3D
var vein: AudioStreamPlayer3D
var spring: AudioStreamPlayer3D
var sole: AudioStreamPlayer3D
var _bank := Bank.new()
var _players := []
var _mix
var _profile := ""
var _surface := false
var _biome := ""
var _mask := -1
var _rng := RandomNumberGenerator.new()
var _feet := Vector3.ZERO
var _source := Vector3.ZERO
var _extent := 1.
var _fade := 0.
var _trim := 0.
var _give := 0.
var _pause := 0.
var _rill := false
var _revisit := false
var _inside := false
var _lead: AudioStreamPlayer3D
var _answer := ""
var _pitch := 1.
var _natural := false
var _sole_db := -11.


func _point(label: String, bus: StringName, width: float) -> AudioStreamPlayer3D:
	var p := AudioStreamPlayer3D.new()
	p.name = label
	p.bus = bus
	p.attenuation_model = AudioStreamPlayer3D.ATTENUATION_DISABLED
	p.panning_strength = width
	p.process_mode = PROCESS_MODE_PAUSABLE
	p.volume_db = -80.
	add_child(p)
	_players.append(p)
	return p


func _bind(parent: Node3D, ship, biome: String) -> bool:
	if fall or not is_instance_valid(parent) or get_parent() != parent or biome not in COLOUR:
		return false
	if not is_instance_valid(ship) or not is_instance_valid(ship.sound):
		return false
	_mix = ship.sound
	_profile = ship.profile
	_biome = biome
	process_mode = PROCESS_MODE_ALWAYS
	_bank.add("fall", "fall_" + biome, AIR)
	fall = _point("Curtain", &"Ambience", 1.58)
	detail = _point("Beads", &"Ambience", 1.36)
	return true


func build(room: Node3D, ship) -> void:
	if not _bind(room, ship, room.biome):
		return
	var layout: String = room.layout
	_rng.seed = ("aquifer/" + str(room.key)).hash()
	_feet = room.spawn
	_source = room.fall.lerp(room.lip, .071) if room.fall.is_finite() and room.lip.is_finite() else room.pool
	# Real section length and headroom colour the diffuse air. The geometry
	# and the contact points never depend on the sound engine.
	var height := 6.
	for point: Vector3 in room.ceiling:
		height = maxf(point.y, height)
	_extent = clampf(.5 * (height / 16. + room.gate.distance_to(room.spring) / 37.), .72, 1.39)
	_bank.add("air", "air_" + layout, AIR)
	for key: String in ["vein", "spring"]:
		_bank.add(key, key + "_" + layout, AIR | HANDS)
	for key: String in ["drop", "rill"]:
		_bank.add(key, key + "_" + layout, AIR)
	for key: String in ["sole_0", "sole_1", "sole_2", "land"]:
		_bank.add(key, key, HANDS)
	air = AudioStreamPlayer.new()
	air.name = "VaultAir"
	air.bus = &"Ambience"
	air.process_mode = PROCESS_MODE_PAUSABLE
	air.pitch_scale = pow(_extent, -.26)
	air.volume_db = -80.
	add_child(air)
	_players.append(air)
	vein = _point("Lamina", &"Effects", 1.26)
	spring = _point("Meniscus", &"Effects", 1.29)
	sole = _point("WetSole", &"Effects", .46)
	vein.position = room.ore + Vector3.UP * .88
	spring.position = room.spring.lerp(room.pool, .26)
	spring.position.y = room.water_y + .12
	fall.pitch_scale = _rng.randf_range(.95, 1.045)
	_pause = _rng.randf_range(.43, 1.19)
	_rill = bool(_rng.randi() & 1)
	tick(0., _feet)


func build_mouth(portal: Node3D, ship, biome: String, mask: int) -> void:
	if not _bind(portal, ship, biome):
		return
	_surface = true
	_bank.add("memory", "memory", AIR)
	fall.attenuation_filter_db = -17.
	activate(mask, false)


func _valid() -> bool:
	return is_inside_tree() and not is_queued_for_deletion() and not get_parent().is_queued_for_deletion() \
			and is_instance_valid(_mix) and is_instance_valid(_mix.home) and not _mix.home.closing \
			and _mix.home.profile == _profile


func _held() -> bool:
	var h = _mix.home
	return _mix.silent or get_tree().paused or h.paused or h.suspended_for_focus or h.transit_locked


func _audible(bus: StringName) -> bool:
	var index := AudioServer.get_bus_index(bus)
	return _mix.enabled and _mix.values.get("Game volume", 0) > 0 and _mix.values.get(bus, 0) > 0 \
			and index >= 0 and not AudioServer.is_bus_mute(0) and not AudioServer.is_bus_mute(index)


func _priority() -> float:
	if _mix.danger > 0. or _mix.duck > 0.:
		return -15.
	var h = _mix.home
	var radio = h.flight.landing.radio
	if h.flight.avionics.receiver.playing or h.companion.voice.busy() or (radio and radio.player.playing):
		return -11.
	return 0.


func _release(p) -> void:
	if p.stream:
		p.stop()
		p.stream = null
		p.stream_paused = false


func drop() -> void:
	set_process(false)
	_answer = ""
	_lead = null
	_revisit = false
	for p in _players:
		_release(p)
	_bank.clear()
	_mix = null


func _exit_tree() -> void:
	drop()


func _tuning() -> float:
	var shift: int = COLOUR[_biome]
	var score = _mix.get(&"score")
	if score and score.current >= 0 and score.names[score.current] in score.SUITE:
		var bar := floori(score.decks[score.current].get_playback_position() / score.BAR)
		shift = FIFTH[bar % FIFTH.size()]
	return pow(2., shift / 12.)


func _level(p: AudioStreamPlayer3D, db: float) -> void:
	p.volume_db = db + _trim
	p.max_db = p.volume_db


func _ring(which: String) -> void:
	var p := vein if which == "vein" else spring
	var clip := _bank.touch(which)
	if not clip:
		return
	p.bus = &"Ambience" if _natural else &"Effects"
	p.pitch_scale = _pitch
	p.stream = clip
	_ring_level(p)
	p.play()


func _ring_level(p: AudioStreamPlayer3D) -> void:
	var remote := smoothstep(3., 24., p.position.distance_to(_feet))
	_level(p, (-11. if p.bus == &"Ambience" else -5.) - 6.3 * remote)


func _phrase(which: String, natural := false) -> void:
	if _surface or not _valid() or not is_visible_in_tree() or _held():
		return
	if not _audible(&"Ambience" if natural else &"Effects"):
		return
	_revisit = false
	_trim = minf(_trim, _priority())
	_natural = natural
	_pitch = _tuning()
	_lead = vein if which == "vein" else spring
	_answer = ("spring" if which == "vein" else "vein") if _mask == 3 else ""
	_ring(which)


func activate(mask: int, animate: bool) -> void:
	if not _mix or mask < 0 or mask > 3 or mask == _mask:
		return
	var change := mask & ~maxi(0, _mask)
	_mask = mask
	if _surface:
		# The lit seam deepens the return. Opening the second runnel
		# brings more upper spray through the lip. Only 3 has both voices.
		fall.pitch_scale = [.827, .777, .921, .878][mask]
		fall.attenuation_filter_cutoff_hz = [2630., 2050., 4140., 3640.][mask]
	if _surface or not animate:
		_revisit = mask == 3
		return
	if change == 1 or change == 2:
		_phrase("vein" if change == 1 else "spring")


func reply(which: String) -> void:
	if which not in ["vein", "spring"] or _mask <= 0 or _surface:
		return
	if (_mask & (1 if which == "vein" else 2)) == 0:
		return
	if not _natural and _lead and _lead.playing and _lead.get_playback_position() < 1.27:
		return
	_phrase(which)


# Triggered from ShipSound's stride, including crouch and the existing
# hard-landing threshold. No second gait clock or walk simulation.
func step(index: int, crouched: bool, landing := false) -> void:
	if _surface or not _valid() or _held() or not is_visible_in_tree() or not _audible(&"Effects"):
		return
	var clip := _bank.touch("land" if landing else "sole_" + str(posmod(index, 3)))
	if not clip:
		return
	_trim = minf(_trim, _priority())
	_sole_db = -7. if landing else (-15. if crouched else -10.)
	_level(sole, _sole_db)
	sole.position = _feet + Vector3.UP*.06
	sole.pitch_scale = _rng.randf_range(.945, 1.046)
	sole.stream = clip
	sole.play()


func tick(dt: float, feet_local: Vector3) -> void:
	if _surface or not _mix or not feet_local.is_finite() or not is_finite(dt) or dt < 0.:
		return
	_feet = feet_local
	# Far away, hear the curtain through the next opening along the dry
	# survey. Continuously straighten the bearing to the real impact point
	# on the final approach. This also follows the two doglegs of a rift.
	var trail: PackedVector3Array = get_parent().trail
	if trail.size() < 2:
		fall.position = _source
		return
	var progress := inverse_lerp(trail[0].z, trail[-1].z, _feet.z) * (trail.size()-1)
	var look := clampf(progress + 3.6, 0., trail.size()-1.)
	var left := mini(floori(look), trail.size()-2)
	var bend := trail[left].lerp(trail[left+1], look - left) + Vector3.UP * 1.03
	var distance := _feet.distance_to(trail[-1])
	fall.position = _source.lerp(bend, smoothstep(4., 14., distance))


func _start_loop(p, key: String) -> void:
	if not p.stream and _bank.ready.get(key):
		p.stream = _bank.ready[key]
		p.play(fposmod(_mix.time, p.stream.get_length()))


func _scatter() -> void:
	var room = get_parent()
	var key := "rill" if _rill else "drop"
	if not _bank.ready.get(key):
		return
	# The streams slide down the actual stone walls. Single drops land at
	# the shallows or on dry ledges, never above the listener's head.
	if _rill and room.walls.size():
		var wall: Transform3D = room.walls[_rng.randi_range(0, room.walls.size()-1)]
		detail.position = wall.origin + wall.basis.z*.29
	else:
		var pools: PackedVector3Array = room.shallows if _mask & 2 else room.banks
		detail.position = pools[_rng.randi_range(0, pools.size()-1)] if pools.size() else room.pool
		detail.position.y += .13
	_rill = not _rill
	detail.pitch_scale = _rng.randf_range(.79, 1.16)
	detail.stream = _bank.ready[key]
	_pause = _rng.randf_range(1.2, 4.7) * _extent
	_level(detail, -12.)
	detail.play()


func _mouth(distance: float, dt: float) -> void:
	if _bank.ready.get("fall"):
		_fade = move_toward(_fade, 1.-smoothstep(2.5, 14., distance), dt*2.3)
	var base := -7.9 if _mask & 2 else -9.6
	_level(fall, base + linear_to_db(maxf(.0001, _fade)))
	_level(detail, -9.4 + linear_to_db(maxf(.0001, _fade)))
	_start_loop(fall, "fall")
	if _revisit and distance < 6. and _fade > .56 and _bank.ready.get("memory") and _priority() == 0.:
		_revisit = false
		detail.pitch_scale = _tuning()
		detail.stream = _bank.ready.memory
		detail.play()


func _chamber(ear: Vector3, dt: float, ambient: bool) -> void:
	if _answer:
		if not _lead.playing:
			_answer = ""
		elif _lead.get_playback_position() >= .746:
			_ring(_answer)
			_answer = ""
	for p in [vein, spring]:
		if p.playing:
			_ring_level(p)
	if sole.playing:
		_level(sole, _sole_db)
	if not ambient:
		return
	if _bank.ready.get("fall") or _bank.ready.get("air"):
		_fade = move_toward(_fade, 1., dt*1.73)
	var singing := vein.playing or spring.playing
	_give = move_toward(_give, 4.3 if singing else 0., dt * (25. if singing else 5.))
	var bed := linear_to_db(maxf(.0001, _fade)) - _give
	var reach := smoothstep(4., 45., ear.distance_to(_source))
	_level(fall, bed - 8.4 - 8.6 * reach + (1.5 if _mask & 2 else 0.))
	air.volume_db = bed + _trim - 21. + 2.3 * (_extent-1.) + (1.2 if _mask & 1 else 0.)
	_start_loop(fall, "fall")
	_start_loop(air, "air")
	if _revisit and _fade > .76 and _bank.ready.get("vein") and _bank.ready.get("spring") and _priority() == 0.:
		_phrase("vein", true)
	if detail.playing:
		_level(detail, -8.3 - 8.1*smoothstep(1., 26., ear.distance_to(detail.position)) - _give)
	elif not singing and _fade > .3:
		_pause -= dt
		if _pause <= 0.:
			_scatter()


func _process(dt: float) -> void:
	if not _valid():
		drop()
		return
	var ear := to_local(_mix.spatial.ears.global_position)
	var present := is_visible_in_tree()
	var distance := 0.
	if _surface:
		var portal = get_parent()
		fall.position = portal.spot + Vector3(.67, .62, 0.)
		detail.position = fall.position
		distance = ear.distance_to(fall.position)
		present = present and portal.ready_here and distance < 14.
	else:
		present = present and ear.distance_to(_feet) < 16.
	if not present and _inside:
		_revisit = _mask == 3
	_inside = present
	var ambient := present and _audible(&"Ambience")
	var effects := present and not _surface and _audible(&"Effects")
	var hold := _held()
	_bank.prepare(int(ambient) * AIR + int(effects) * HANDS, hold)
	for p in _players:
		if not p.stream:
			continue
		if not (ambient if p.bus == &"Ambience" else effects):
			_release(p)
		elif p.stream_paused != hold:
			p.stream_paused = hold
		elif not hold and not p.playing:
			_release(p)
	if not ambient:
		_fade = 0.
	if not (ambient if _natural else effects):
		_answer = ""
	if hold or not (ambient or effects):
		return
	dt = minf(.1, dt)
	var goal := _priority()
	_trim = move_toward(_trim, goal, dt * (180. if goal < _trim else 22.))
	if _surface:
		_mouth(distance, dt)
	else:
		_chamber(ear, dt, ambient)
