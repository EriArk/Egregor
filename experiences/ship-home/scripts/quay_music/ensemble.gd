# SPDX-License-Identifier: GPL-3.0-or-later
extends RefCounted
## One local presenter per ShipSound. The host supplies world-space events
## and ticks after the score. A true return means accepted for presentation,
## never evidence for the Academy, wallet, inventory or a remote peer.
const Players = preload("players.gd")
const Harbour = preload("harbour.gd")
const Articulation = preload("articulation.gd")
const Coda = preload("coda.gd")
const Bank = preload("bank.gd")
# Maximum dry send and hearing radius in metres.
const SCENE := {
	"gate": [.287, 25.], "matter": [.245, 20.], "mat": [.318, 14.],
	"post": [.201, 13.], "scan": [.195, 10.], "glass": [.181, 14.],
	"recess": [.212, 42.], "field": [.229, 19.], "stabilize": [.195, 15.],
	"cradle": [.152, 12.], "lid": [.176, 12.], "capsule": [.215, 14.], "unseal": [.162, 12.]
}
const CLINIC := {"lie":"cradle", "close":"lid", "weave":"capsule", "open":"unseal", "rise":"cradle"}
const ISLAND_ROLES := ["scene", "bed", "detail"]
const FX_ROLES := ["scene", "arm", "hit", "fitting", "pull"]
const LOAD := {"bow":"limbs", "rail":"induction", "plasma":"induction"}
const AIR_ROLES := ["bed", "detail"]
var _mix
var _players := Players.new()
var _harbour := Harbour.new()
var _city := preload("city_air.gd").new()
var _arms := Articulation.new()
var _coda := Coda.new()
var _shore_id := 0
var _profile := ""
var _phase := ""
var _pull := -1
var _trim := 1.
var _idle := true


func bind(ship_sound: Node) -> void:
	drop()
	if not is_instance_valid(ship_sound):
		return
	_mix = ship_sound
	_profile = _mix.home.profile
	_mix.tree_exiting.connect(drop, CONNECT_ONE_SHOT)
	_players.bank = _city.bank
	_players.bind(_mix, _mix.spatial.ears)
	# The game can still be loading here. Only prime the three opening
	# transients, never a full district, instrument set or score on startup.
	if _mix.enabled and (_mix.values.is_empty() or _audible(&"Effects")):
		_players.bank.entrance()


func locate(court: Dictionary, slip_points: Dictionary) -> void:
	_harbour.locate(court, slip_points)


func _audible(bus: StringName) -> bool:
	if _mix.values.get("Game volume", 0) <= 0 or _mix.values.get(bus, 0) <= 0:
		return false
	var index := AudioServer.get_bus_index(bus)
	return index > 0 and not AudioServer.is_bus_mute(0) and not AudioServer.is_bus_mute(index)


func _live() -> bool:
	if not is_instance_valid(_mix) or not _mix.enabled or _mix.silent or not _mix.is_inside_tree():
		return false
	var h = _mix.home
	if not is_instance_valid(h):
		return false
	if _profile.is_empty():
		_profile = h.profile
	return h.profile == _profile and h.cabin_ready and not h.paused and (
			not h.suspended_for_focus and not h.closing and not h.transit_locked and
			not _mix.get_tree().paused and is_instance_valid(_mix.spatial.ears) and
			_mix.spatial.ears.is_inside_tree() and _mix.values.get("Game volume", 0) > 0)


func _priority() -> bool:
	var h = _mix.home
	if _mix.duck > 0. or h.comms.visible or h.flight.avionics.receiver.playing:
		return true
	if h.speech and h.speech.is_inside_tree() and h.speech.visible:
		return true
	if h.frontier.conversation and h.frontier.conversation.active():
		return true
	if h.companion.voice.busy() or _mix.soundings.playing():
		return true
	var radio = h.flight.landing.radio
	return radio != null and (radio.pending or radio.player.playing)


func cue(id: String, at := Vector3.INF, strength := 1.) -> bool:
	if not SCENE.has(id) or not is_finite(strength) or strength <= 0.:
		return false
	if not _live() or not _audible(&"Effects"):
		return false
	_idle = false
	var level: float = SCENE[id][0] * minf(1., strength)
	return _players.submit(id, "scene", at, SCENE[id][1], level, 1.)


# Pass a non-empty Clinic.tick result each frame, or call cue directly on
# the corresponding phase edges. Skipping does not synthesize missing phases.
func treatment(kind: String, frame: Dictionary, at: Vector3) -> bool:
	if frame.is_empty() or frame.get("done", false):
		_phase = ""
		return false
	if kind not in ["scan", "stabilize", "general", "special"] or not at.is_finite():
		return false
	var phase: String = frame.get("phase", "")
	var token := kind + "/" + phase
	if token == _phase:
		return false
	_phase = token
	if kind in ["stabilize", "scan"]:
		return phase == "read" and cue(kind, at)
	return CLINIC.has(phase) and cue(CLINIC[phase], at, .77 if phase == "rise" else 1.)


func prepare(sku: String) -> void:
	if not Bank.Arms.PROFILE.has(sku) or not is_instance_valid(_mix) or not _mix.enabled:
		return
	if not _audible(&"Effects"):
		return
	var bank := _players.bank
	bank.request(sku, true)
	bank.request(Articulation.draw_key(sku))
	bank.request(Articulation.reload_key(sku))
	if LOAD.has(sku):
		bank.request(LOAD[sku])
	if sku in Articulation.MAGAZINE:
		bank.request("stopper")
	if sku in Articulation.CELLS:
		bank.request("cool")


func _release_pull() -> void:
	if _pull >= 0:
		_players.silence(["pull"], true)
		_pull = -1


# Optional, driven by the same local Action.state() already used for posing.
# One physical sound per draw even if charge is held at its cap indefinitely.
func tension(state: Dictionary, at := Vector3.INF) -> bool:
	var move: Variant = state.get("move")
	var swing: Variant = state.get("swing")
	if state.get("phase") != "charge" or not move is Dictionary or not LOAD.has(move.get("sku")) \
			or not swing is int or swing < 0:
		_release_pull()
		return false
	if swing == _pull or not _live() or not _audible(&"Effects"):
		return false
	_release_pull()
	_pull = swing
	_idle = false
	var pitch := 1.24 if move.sku == "plasma" else 1.
	return _players.submit(LOAD[move.sku], "pull", at, 12., .117, pitch)


func practice(event: Dictionary, at := Vector3.INF) -> bool:
	if _pull >= 0 and event.get("kind") in ["release", "stop", "draw"]:
		_release_pull()
	if event.get("kind", "") in ["sweep", "flight", "return", "ready", "chain", "stay", "stop"]:
		return false
	if not _live() or not _audible(&"Effects"):
		return false
	var note := _arms.read(event)
	if note.is_empty():
		return false
	_idle = false
	var radius := 52. if note.role == "hit" else (34. if note.role == "arm" else 14.)
	var ok := _players.submit(note.key, note.role, at, radius, note.gain, note.pitch)
	if ok and note.has("tail"):
		_players.submit(note.tail, "fitting", at, 11., .113, 1.)
	return ok


func first_day(moment := "graduate") -> bool:
	if not _live() or not _audible(&"Music"):
		return false
	_idle = false
	return _coda.request(_players.bank, moment)


func skip() -> void:
	_phase = ""
	_players.silence(["scene"], true)
	_coda.skip()


func _hush() -> void:
	_pull = -1
	_players.bank.forget_requests()
	_city.reset()
	_arms.clear()
	if not _idle:
		_players.silence()
		_coda.hush(_mix)
		_trim = 1.
		_idle = true


func tick(dt: float, shore: Node3D = null, working := false, yard_seconds := -1.) -> void:
	if not is_instance_valid(_mix):
		return
	_players.bank.poll()
	if not is_instance_valid(_mix.home):
		_hush()
		return
	if _mix.home.profile != _profile:
		# Keep only anonymous immutable PCM. Switching the local pilot never
		# joins an in-flight render or transfers the previous pilot's cues.
		_players.reset()
		_pull = -1
		_coda.drop(_mix)
		_arms.clear()
		_harbour.reset()
		_city.reset()
		_profile = _mix.home.profile
		_shore_id = 0
		_phase = ""
		_trim = 1.
		_idle = true
	if not is_finite(dt) or dt < 0. or not _live():
		_hush()
		return
	var on_shore := is_instance_valid(shore) and shore.is_inside_tree() and not shore.is_queued_for_deletion()
	var id := shore.get_instance_id() if on_shore else 0
	if id != _shore_id:
		if _shore_id:
			_players.bank.forget_requests()
			_players.silence(ISLAND_ROLES)
			_coda.hush(_mix)
			_phase = ""
		_harbour.reset()
		_city.reset()
		_shore_id = id
	if not on_shore and _idle and not _players.bank.waiting():
		return
	var frame := minf(dt, .1)
	var fx := _audible(&"Effects")
	var air := on_shore and _audible(&"Ambience")
	if not fx:
		_pull = -1
		_players.silence(FX_ROLES)
		_arms.clear()
	if not air:
		_players.silence(AIR_ROLES)
		_city.reset()
	if on_shore:
		_harbour.tick(_players, shore, _mix.spatial.ears.global_position, frame, fx, air,
				working, yard_seconds)
		if air:
			_city.tick(_players, _mix.home.flight.get("nearshore"), shore, _mix.spatial.ears.global_position,
					_harbour.lift, Engine.get_physics_frames())
	var danger: bool = _mix.danger > 0. or _mix.score.program in ["alert", "rift"]
	var busy := _priority()
	var goal := .127 if danger else (.246 if busy else 1.)
	_trim = minf(goal, _trim + frame * 1.87)
	_players.mix(frame, _trim)
	if not _coda.state.is_empty():
		if not on_shore or danger or not _audible(&"Music"):
			_coda.hush(_mix)
		else:
			_coda.tick(_mix, _players.bank, frame, busy)
	_players.bank.advance()
	_idle = not on_shore and _players.pending() == 0 and _players.active() == 0 and _coda.state.is_empty()


func summary() -> Dictionary:
	# Count starts separately from warm clips and background noises. This is
	# local presentation telemetry, not a ledger of hits or player activity.
	return {"starts":_players.starts.duplicate(), "ambient":_players.details.duplicate(),
			"active":_players.active(), "pending":_players.pending(), "dropped":_players.dropped,
			"clips":_players.bank.clips.size(), "bytes":_players.bank.bytes,
			"warming":_players.bank.waiting(), "music":_coda.state, "moment":_coda.moment,
			"phrases":_coda.starts}


func drop() -> void:
	if is_instance_valid(_mix) and _mix.tree_exiting.is_connected(drop):
		_mix.tree_exiting.disconnect(drop)
	_coda.drop(_mix)
	_players.drop()
	_city.reset()
	_arms.clear()
	_harbour.reset()
	_harbour.locate({}, {})
	_pull = -1
	_shore_id = 0
	_profile = ""
	_phase = ""
	_trim = 1.
	_idle = true
	_mix = null
