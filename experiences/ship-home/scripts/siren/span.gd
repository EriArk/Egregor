# SPDX-License-Identifier: GPL-3.0-or-later
extends RefCounted
## The Last Span. Three equal clocks in a room, one shared 24-bar chart.
## ShipSound owns the two travelling decks, their cursors and their settings.
const LENGTH := 72.
const CALL := {"prism": "lens", "cinder": "brass", "sounding": "reed"}
var parts: Array[AudioStreamPlayer3D] = []
var lead := ""
var amount := 0.
var linked := false
var _fallback := 0.
var _cue := 0.
var _guard := 0.
var _attempts := 0
var _dry := [0., 0.]
var _wet := [0., 0.]
var _tracks := [null, null]
var _last_mix := -1.
var _weight := Vector3.ZERO


func build(parent: Node3D, family: String, hand: float, seed_value: int) -> void:
	lead = CALL[family]
	_fallback = 24.*posmod(seed_value, 3)
	var at := [Vector3(-2.86*hand, 2.2, 1.26), Vector3(2.91*hand, 2.34, 1.51),
			Vector3(-3.67*hand, 1.61, 4.44)]
	for i in 3:
		var p := AudioStreamPlayer3D.new()
		p.name = ["LowerStrings", "Caller", "Rigging"][i]
		p.bus = &"Music"
		p.volume_db = -100.
		p.attenuation_model = AudioStreamPlayer3D.ATTENUATION_DISABLED
		p.position = at[i]
		p.panning_strength = .42 if i != 2 else .66
		parent.add_child(p)
		parts.append(p)


func _clock(score) -> AudioStreamPlayer:
	var i: int = score.current
	if i >= 0 and score.names[i] in score.SUITE and score.decks[i].playing:
		return score.decks[i]
	return null


func start(score, strings: AudioStream, caller: AudioStream, travel: AudioStream) -> void:
	if not strings or not caller or not travel:
		return
	parts[0].stream = strings
	parts[1].stream = caller
	parts[2].stream = travel
	var deck := _clock(score)
	linked = deck != null
	_cue = fposmod(deck.get_playback_position(), LENGTH) if linked else _fallback
	_guard = .54 if linked else 0.
	_attempts = 2
	for p in parts:
		p.volume_db = -100.
		p.play(_cue)


func playing() -> bool:
	return not parts.is_empty() and parts[0].stream != null


func _seated(score, dt: float) -> bool:
	# A decoder can prefill 128 samples before it actually plays. Match
	# the active clocks during silence. Never seek or pitch a live phrase.
	if _guard <= 0.:
		return true
	var deck := _clock(score)
	if not deck:
		linked = false
		_guard = 0.
		return true
	_guard = maxf(0., _guard-dt)
	AudioServer.lock()
	var position := fposmod(deck.get_playback_position(), LENGTH)
	var a := parts[0].get_playback_position()
	var b := parts[1].get_playback_position()
	var c := parts[2].get_playback_position()
	AudioServer.unlock()
	if _guard > 0. and (absf(wrapf(position-_cue, -36., 36.)) < .008 \
			or absf(wrapf(a-_cue, -36., 36.)) < .008):
		return false
	var difference := maxf(absf(wrapf(a-position, -36., 36.)), absf(wrapf(b-position, -36., 36.)))
	difference = maxf(difference, absf(wrapf(c-position, -36., 36.)))
	if _guard > 0. and _attempts > 0 and difference > .035:
		_attempts -= 1
		_cue = position
		for p in parts:
			p.seek(_cue)
		return false
	_guard = 0.
	linked = difference <= .035
	return true


func arrange(dt: float, stage: int, approach: float, thrust: float, lock: float,
		hold: bool, welcome: float, hand: float) -> void:
	# The brass or glass opens out across the crossing. On stand-by the
	# fingers rest, but the low desk carries the phrase over the pause.
	var active := 1. if stage == 1 and not hold else 0.
	var near := smoothstep(.13, .96, approach)
	var settled := smoothstep(.28, 1., lock)
	var voice := .174 + .058*near + .064*welcome
	var pulse := active*(.126 + .091*thrust + .054*near)*(1.-.87*settled)
	var target := Vector3(.355-.046*active, .102 if hold else voice, pulse)
	_weight = _weight.lerp(target, 1.-exp(-dt*(6. if hold else 2.7)))
	parts[2].position.x = hand*lerpf(-3.67, .36, near)


func check_return(score) -> void:
	# Quay Lights has a natural end. After a long visit its successor
	# may be playing freely, or a different disc may have taken over.
	if not linked or not playing() or amount < .99:
		return
	var deck := _clock(score)
	if not deck:
		linked = false
		return
	AudioServer.lock()
	var drift := deck.get_playback_position()-parts[0].get_playback_position()
	AudioServer.unlock()
	linked = absf(wrapf(drift, -36., 36.)) < .052


func _outside(mix, gain: float) -> void:
	# Late trim, as in the port piano. Handle repeated frames while the
	# host clock is stationary without multiplying an already faded level.
	for i in mix.score.decks.size():
		var deck: AudioStreamPlayer = mix.score.decks[i]
		if not deck.playing:
			_tracks[i] = null
			continue
		if _last_mix != mix.time or _tracks[i] != deck.stream or not is_equal_approx(deck.volume_db, _wet[i]):
			_tracks[i] = deck.stream
			_dry[i] = deck.volume_db
		deck.volume_db = _dry[i] + linear_to_db(maxf(.00001, gain))
		_wet[i] = deck.volume_db
	_last_mix = mix.time


func finish_frame(mix, dt: float, ears: Vector3, trim: float, leaving: bool,
		release: float, alert: bool) -> void:
	if not playing():
		return
	if not leaving and not alert and not _seated(mix.score, dt):
		return
	var step := 6.5 if alert else release if leaving else .89
	amount = move_toward(amount, 0. if alert or leaving else 1., dt*step)
	if alert and amount == 0.:
		stop(mix)
		return
	# A non-suite cue gets a short breath instead of simultaneous keys.
	_outside(mix, cos(PI*.5*(amount if linked else smoothstep(0., .57, amount))))
	var local := sin(.5*PI*(amount if linked else smoothstep(.43, 1., amount)))
	for i in parts.size():
		var p := parts[i]
		var reach := 1./(1.+.0035*p.position.distance_squared_to(ears))
		p.volume_db = linear_to_db(maxf(.00001, _weight[i]*local*reach)) + trim


func stop(mix) -> void:
	for p in parts:
		if p.stream:
			p.stop()
			p.stream = null
	# Give back exactly the gains we borrowed, and only if they are
	# still ours. An alert, mute or track change can replace a deck.
	if is_instance_valid(mix) and is_instance_valid(mix.score):
		for i in mix.score.decks.size():
			var deck: AudioStreamPlayer = mix.score.decks[i]
			if is_instance_valid(deck) and deck.stream and deck.stream == _tracks[i] \
					and is_equal_approx(deck.volume_db, _wet[i]):
				deck.volume_db = _dry[i]
	_tracks.fill(null)
	amount = 0.
	_guard = 0.
	_last_mix = -1.
	_weight = Vector3.ZERO
