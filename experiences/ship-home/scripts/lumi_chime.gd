# SPDX-License-Identifier: GPL-3.0-or-later
extends AudioStreamPlayer
## One child of ShipSound. Call tick(mix) even on frames where the mix
## returns early. The lamps own both clocks and the entire exchange.
const Optical := preload("lumi_contact.gd")
const LAMPS := Optical.LAMPS
const Take := preload("quay_music/resonator.gd")
const BUS := &"Effects"
const CALL_PERIOD := 4.8 # Same orbit-time wrap as LumiContact.light().
const ONSET := .085
const REPLY_EVENT := -2
static var _clips: Dictionary[int, AudioStreamWAV] = {}
var _pilot := ""
var _optics := 0
var _event := -1
var _focused := true


func _ready() -> void:
	process_mode = PROCESS_MODE_PAUSABLE
	bus = BUS
	max_polyphony = 1
	if AudioServer.get_driver_name() != "Dummy" or OS.get_cmdline_args().has("--write-movie"):
		clip(LAMPS.CALL)
		clip(LAMPS.REPLY)


# The distant glass has two closely spaced modes. The lower, felt-struck
# lamp in the cabin has a rounder octave and a short wooden contact sound.
# Leave the space between flashes completely dry, even on a mono speaker.
static func clip(phrase: int) -> AudioStreamWAV:
	if phrase != LAMPS.CALL and phrase != LAMPS.REPLY: return null
	if _clips.has(phrase): return _clips[phrase]
	var glass := phrase == LAMPS.CALL
	var hz := 440. if glass else 293.665
	var take := Take.new(roundi(LAMPS.END * 1000.), 271 + phrase)
	for flash: Vector2 in LAMPS.FLASHES[phrase]:
		var at := flash.x
		var span := flash.y - at
		take.mode(at, span, hz, .72, span * .92, .017)
		take.mode(at, span, hz * 2.003, .23 if glass else .36, span * .43, .009)
		if glass:
			take.mode(at, span, hz + 2.1, .22, span * .73, .026)
			take.mode(at, span, hz * 3.17, .14, .054, .006)
		else:
			take.mode(at, span, hz * 2.98, .19, .079, .012)
			take.air(at, .059, 930., 370., .14, .007, .021)
	var sound := AudioStreamWAV.new()
	sound.format = AudioStreamWAV.FORMAT_16_BITS
	sound.mix_rate = Take.RATE
	sound.stereo = false
	sound.loop_mode = AudioStreamWAV.LOOP_DISABLED
	sound.data = take.pcm(.043)
	_clips[phrase] = sound
	return sound


func _cut() -> void:
	if stream:
		stop()
		stream = null


func _notification(what: int) -> void:
	match what:
		NOTIFICATION_APPLICATION_FOCUS_IN, NOTIFICATION_WM_WINDOW_FOCUS_IN:
			_focused = true
		NOTIFICATION_APPLICATION_FOCUS_OUT, NOTIFICATION_WM_WINDOW_FOCUS_OUT:
			_focused = false
			_cut()
		NOTIFICATION_PAUSED, NOTIFICATION_APPLICATION_PAUSED, NOTIFICATION_WM_CLOSE_REQUEST, NOTIFICATION_EXIT_TREE:
			_cut()


func _listening(mix, h) -> bool:
	if not _focused or not is_inside_tree() or not can_process() or is_queued_for_deletion(): return false
	if not mix.enabled or mix.silent or not is_instance_valid(h) or not h.cabin_ready: return false
	if h.paused or h.suspended_for_focus or h.transit_locked or h.closing: return false
	var a = h.flight.avionics
	if a.sector != Optical.REGION or a.target != a.Regions.BEACON: return false
	if a.world.lumi and a.optical.time < 0.: return false
	if h.profile.is_empty() or h.profile != mix.profile or h.crew.bridge.guest: return false
	if h.outside or not h.walker.seated or h.walker.helm_transfer.active: return false
	if h.fighter.active or h.eva.active or h.harbour.active or h.frontier.active or h.flight.expedition.away(): return false
	if h.computer.visible or h.comms.visible or h.speech.visible: return false
	var page: String = h.instruments.page
	if page != "" and page != "Contacts" and page != "Contact": return false
	# This also gates range, manual flight, sensors and hardpoints. The
	# optical reply is independent of the receiver and its power switch.
	if a.optical.departure_issue(a) != "" or not mix._effects_audible(): return false
	var effects := AudioServer.get_bus_index(BUS)
	return effects > 0 and not AudioServer.is_bus_mute(effects) and not AudioServer.is_bus_mute(0)


func tick(mix) -> void:
	var h = mix.home
	if not _listening(mix, h):
		_cut()
		return
	var a = h.flight.avionics
	var source: int = a.optical.get_instance_id()
	if _pilot != h.profile or _optics != source:
		_cut()
		_pilot = h.profile
		_optics = source
		_event = -1
	# answer() commits the fragment before the navigation lamps flash.
	# The short reply clock therefore takes priority over the discovery bit.
	var replying: bool = a.optical.time >= 0.
	var age: float = a.optical.time if replying else fposmod(a.orbit_time, CALL_PERIOD)
	# Use the same remainder as the light at the cycle boundary. Dividing
	# the raw clock separately can round up one tick before fposmod wraps.
	var event := REPLY_EVENT if replying else roundi((a.orbit_time - age) / CALL_PERIOD)
	if event == _event:
		# Drop an interrupted or displaced take. Never replay its missing
		# notes after a pause, a clock jump or reacquiring the same target.
		if stream and (not playing or absf(age - get_playback_position()) > .16):
			_cut()
		return
	_cut()
	_event = event
	if age > ONSET: return
	stream = clip(LAMPS.REPLY if replying else LAMPS.CALL)
	play()
