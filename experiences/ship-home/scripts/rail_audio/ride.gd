# SPDX-License-Identifier: GPL-3.0-or-later
extends Node
## Observation car only. All timings come from the existing shot and lane.
## The owner calls tick after step and drop before the handoff or a skip.
const Lane := preload("res://scripts/tram/lane.gd")
const Ports := preload("res://scripts/anchorages/port.gd")
const ROOT := "res://assets/audio/rail_audio/"
const MAST := "res://assets/tram/tram_mast.res"
const CREST := .38
const AIR := 1
const HANDS := 2
const PROFILES := {"cinder":"iron", "sounding":"water", "prism":"glass",
	"orchard":"wood", "autumn":"wood", "steppe":"iron", "ember":"iron",
	"reed":"water", "fen":"water"}


# Short, non-looping takes. A channel is shared by consecutive events.
# No callback, timer or decoder is allowed to outlive a ride.
class Take extends RefCounted:
	var voice
	var key: String
	var start: float
	var stop: float
	var db: float
	var rate := 1.
	var point := Vector3.ZERO
	var back := Vector3.ZERO
	var carried := .0
	var stream: AudioStreamOggVorbis
	var tried := false
	var live := false

	func path() -> String:
		return ROOT + key + ".ogg"

	func read(clip: AudioStreamOggVorbis) -> void:
		stream = clip if clip and not clip.loop else null
		tried = true

	func release() -> void:
		if live:
			voice.stop()
			voice.stream = null
			voice.stream_paused = false
			live = false
		stream = null
		tried = false


var _mix
var _ride
var _profile := ""
var _events: Array[Take] = []
var _pending: Take
var _last := -1.
var _trim := 0.
var _held := false
var _mask := 0
var _axle: AudioStreamPlayer
var _room: AudioStreamPlayer
var _panes: AudioStreamPlayer3D
var _tender: AudioStreamPlayer3D


func _speaker(label: String, bus: StringName, spread := .0):
	var p
	if spread > 0.:
		p = AudioStreamPlayer3D.new()
		p.attenuation_model = AudioStreamPlayer3D.ATTENUATION_DISABLED
		p.panning_strength = spread
	else:
		p = AudioStreamPlayer.new()
	p.name = label
	p.bus = bus
	p.volume_db = -80.
	# Inherit this node's ALWAYS mode. A pausable player automatically
	# resumes when the tree does, even if Start or ShipSound is still held.
	add_child(p)
	return p


func _cue(player, file: String, at: float, end: float, db: float) -> Take:
	var sound := Take.new()
	sound.voice = player
	sound.key = file
	sound.start = at
	sound.stop = end
	sound.db = db
	_events.append(sound)
	return sound


static func _family(entry: Dictionary) -> String:
	var key := ""
	if entry.get("kind") == "station" and entry.has("key"):
		key = Ports.distant_style(entry)
	else:
		key = entry.get("habitat", {}).get("biome", "")
	return PROFILES.get(key, "wood")


func build(ship, ride, from_entry: Dictionary, to_entry: Dictionary) -> void:
	if _axle or not is_inside_tree() or get_parent() != ride or not is_instance_valid(ship):
		return
	if not is_instance_valid(ship.sound) or not ship.sound.enabled or ride.duration <= 0.:
		set_process(false)
		return
	_mix = ship.sound
	_ride = ride
	_profile = ship.profile
	process_mode = PROCESS_MODE_ALWAYS
	set_process(true)
	var first := _family(from_entry)
	var last := _family(to_entry)
	var route := str(from_entry.get("key", "")) + ">" + str(to_entry.get("key", ""))
	# The low bit alone repeats on every A ↔ B link.
	var variant := route.hash() >> 7
	var door = _speaker("Terminal", &"Effects")
	_room = _speaker("Saloon", &"Ambience")
	_axle = _speaker("Inductors", &"Ambience")
	_panes = _speaker("Mast", &"Effects", 1.58)
	var seats = _speaker("Passengers", &"Ambience")
	_cue(door, "leave_" + first, 0., 2.32, -8.7)
	_cue(_room, "saloon", 0., Lane.DURATION, -13.7)
	_cue(_axle, "inductor", 0., Lane.DURATION, -14.3)
	_cue(seats, "seat_" + str(posmod(variant, 3)), 4.10, 7.76, -11.3)
	_cue(door, "berth_" + last, Lane.BRAKE, Lane.DURATION, -8.5)
	if ride.car and is_instance_valid(ride.car.escort):
		_tender = _speaker("Escort", &"Ambience", 1.51)
		_cue(_tender, "escort", 3.84, 11.80, -14.1)
	_markers(first, last, variant)
	_events.sort_custom(func(a: Take, b: Take): return a.start < b.start)
	tick(0.)


# The mesh is placed in the lane's transverse plane. Invert its actual
# crossing, including the two quadratic ends and the curved detour. This
# also works if the markers are reordered or moved along the guideway.
static func _crossing(lane: Lane, mast: Transform3D) -> float:
	var a := 0.
	var b := Lane.DURATION
	var back := mast.basis.z.normalized()
	for i in 19:
		var t := (a+b)*.5
		if (lane.at(lane.progress(t))-mast.origin).dot(back) > 0.:
			a = t
		else:
			b = t
	return (a+b)*.5


func _markers(first: String, last: String, variant: int) -> void:
	var lane: Lane = _ride.lane
	var index := 0
	for child in _ride.get_children():
		if not child is MeshInstance3D or not child.mesh or child.mesh.resource_path != MAST:
			continue
		var t := _crossing(lane, child.transform)
		var u := lane.progress(t)
		var family := first if u < .5 else last
		var at := lane.at(u)
		var ahead := lane.at(lane.progress(t+.0125))
		var behind := lane.at(lane.progress(t-.0125))
		var speed := ahead.distance_to(behind)/.025
		var size: float = child.scale.x
		var rate := clampf(.94+.152*log(maxf(20., speed)/100.)-.095*(size-1.6), .86, 1.39)
		var level := -10.2+.82*(size-1.6)+.13*(26.-at.distance_to(child.position))
		var name := "mast_%s_%d" % [family, (variant+index) & 1]
		var sound := _cue(_panes, name, t-CREST/rate, t+(.984-CREST)/rate, level)
		sound.point = child.position
		sound.back = child.transform.basis.z.normalized()
		sound.carried = 1.-minf(1., 148./maxf(1., speed))
		sound.rate = rate
		index += 1


# Integral of smoothstep. The winding speed is a function of coil load
# and the speed along this lane. Its integral supplies the exact seek
# position on a long frame or when the Ambience slider comes back up.
static func _area(t: float, a: float, b: float) -> float:
	var x := clampf((t-a)/(b-a), 0., 1.)
	return (b-a)*x*x*x*(1.-.5*x) + maxf(t-b, 0.)


static func _spool(lane: Lane, t: float) -> float:
	var load := _area(t, .18, 4.87) - _area(t, 10.13, Lane.DURATION)
	return .68*t + .215*load + 2.37*lane.progress(t)


func _priority() -> float:
	if _mix.danger > 0. or _mix.duck > 0.:
		return -15.
	var h = _mix.home
	var radio = h.flight.landing.radio
	if h.flight.avionics.receiver.playing or h.companion.voice.busy() or (radio and radio.player.playing):
		return -11.
	return 0.


func _enabled(bus: StringName) -> bool:
	var index := AudioServer.get_bus_index(bus)
	return index >= 0 and _mix.values.get(bus, 0) > 0 and not AudioServer.is_bus_mute(index)


func _channels() -> int:
	if not _mix.enabled or _mix.values.get("Game volume", 0) <= 0 or AudioServer.is_bus_mute(0):
		return 0
	return (AIR if _enabled(&"Ambience") else 0) | (HANDS if _enabled(&"Effects") else 0)


func _collect() -> void:
	_pending.read(ResourceLoader.load_threaded_get(_pending.path()) as AudioStreamOggVorbis)
	_pending = null


# One local read at a time. Only the short, immediate boarding gesture
# is synchronous. A late clip will join in progress or expire silently.
func _prepare(sound: Take) -> void:
	if sound.tried or _pending == sound:
		return
	var immediate := sound.key.begins_with("leave_")
	if _pending and not immediate:
		return
	var path := sound.path()
	if not ResourceLoader.exists(path):
		sound.read(null)
	elif immediate:
		sound.read(load(path) as AudioStreamOggVorbis)
	elif ResourceLoader.load_threaded_request(path, "AudioStreamOggVorbis") == OK:
		_pending = sound
	else:
		sound.read(null)


func _play(sound: Take, t: float, jump: bool) -> void:
	var player = sound.voice
	var cursor := (t-sound.start)*sound.rate
	var rate := sound.rate
	var gain := sound.db + _trim
	if player == _panes:
		# The cabin carries part of the wake along with it. On the fast
		# arc this spreads a pan which would cross the entire window in
		# one mix block. Keep the transverse offset and the exact crossing.
		var lane: Lane = _ride.lane
		var depth := sound.back.dot(lane.at(lane.progress(t))-sound.point)
		player.global_position = _ride.to_global(sound.point+sound.back*(sound.carried*depth))
	elif player == _tender:
		if not is_instance_valid(_ride.car.escort):
			sound.release()
			sound.tried = true
			return
		player.global_position = _ride.car.escort.global_position
	elif player == _axle:
		var lane: Lane = _ride.lane
		cursor = _spool(lane, t)
		var a := maxf(0., t-.0125)
		var b := minf(Lane.DURATION, t+.0125)
		rate = (_spool(lane, b)-_spool(lane, a))/(b-a)
		# Hear the shoes before the coast. Behind the near pane the axle
		# recedes, leaving the cuff and the paper in the foreground.
		var window := smoothstep(3.97, 4.25, t)*(1.-smoothstep(6.12, 7.91, t))
		gain -= 4.8*window + 6.*(1.-smoothstep(.71, 1.14, rate))
		gain += linear_to_db(maxf(.0001, smoothstep(.14, 1.06, t)*(1.-smoothstep(13.62, 15.34, t))))
	elif player == _room:
		gain += linear_to_db(maxf(.0001, smoothstep(0., .42, t)*(1.-smoothstep(14.81, 15.49, t))))
	player.volume_db = gain
	player.pitch_scale = rate
	if not sound.live:
		if cursor < sound.stream.get_length():
			player.stream = sound.stream
			player.play(cursor)
			sound.live = true
	elif jump and absf(player.get_playback_position()-cursor) > .077:
		# Do not replay earlier events when several milestones were crossed.
		player.seek(cursor)


func _valid() -> bool:
	return is_inside_tree() and not is_queued_for_deletion() and is_instance_valid(_ride) \
			and not _ride.is_queued_for_deletion() and is_instance_valid(_mix) \
			and is_instance_valid(_mix.home) and _mix.home.profile == _profile and not _mix.home.closing


func _update(dt: float) -> void:
	if not _valid():
		drop()
		return
	var t: float = _ride.elapsed
	if not is_finite(t) or t < 0. or t >= minf(_ride.duration, Lane.DURATION):
		drop()
		return
	var h = _mix.home
	var hold: bool = get_tree().paused or _mix.silent or h.paused or h.suspended_for_focus or h.transit_locked
	var mask := _channels()
	var gain := _trim if hold or mask == 0 else _priority()
	var previous := _trim
	_trim = minf(gain, _trim+minf(dt, .1)*20.)
	if not hold and not _pending and _mask == mask and not _held and _last == t and previous == _trim:
		return
	if _pending and ResourceLoader.load_threaded_get_status(_pending.path()) != ResourceLoader.THREAD_LOAD_IN_PROGRESS:
		_collect()
	var jump := absf(t-_last) > .09
	_held = hold
	_mask = mask
	for sound in _events:
		var bus := HANDS if sound.voice.bus == &"Effects" else AIR
		if t >= sound.stop or t < sound.start-1.36 or (mask & bus) == 0:
			if sound.tried:
				sound.release()
			continue
		if sound.live and sound.voice.stream_paused != hold:
			sound.voice.stream_paused = hold
		if hold:
			continue
		_prepare(sound)
		if t >= sound.start and sound.stream:
			_play(sound, t, jump)
	if not hold:
		_last = t


func tick(dt: float) -> void:
	if _mix and is_finite(dt) and dt >= 0.:
		_update(0.)


func _process(dt: float) -> void:
	# Host physics stops for Start and focus. Still hold loaded voices,
	# honour mute and finish any outstanding read. Never advance elapsed.
	_update(dt)


func drop() -> void:
	set_process(false)
	if _pending:
		_collect()
	for sound in _events:
		sound.release()
	_events.clear()
	_mix = null
	_ride = null


func _notification(what: int) -> void:
	# Home also reduces the frame rate on focus loss. Silence the playing
	# streams before waiting for the next process frame.
	if what == NOTIFICATION_APPLICATION_FOCUS_OUT and _mix:
		_held = true
		for sound in _events:
			if sound.live:
				sound.voice.stream_paused = true


func _exit_tree() -> void:
	drop()
