# SPDX-License-Identifier: GPL-3.0-or-later
extends RefCounted
## A temporary fader after ShipSound, never a change to its program or transport.
const PERIOD := 72.
var amount := 0.
var linked := false
var _dry := [0., 0.]
var _wet := [0., 0.]
var _streams := [null, null]
var _clock := -1.
var _at := 0.
var _guard := 0.
var _tries := 0


func entry(score, fallback: float) -> float:
	var i: int = score.current
	linked = i >= 0 and score.names[i] in score.SUITE and score.decks[i].playing
	_at = fposmod(score.decks[i].get_playback_position(), PERIOD) if linked else fallback
	_guard = .54 if linked else 0.
	_tries = 2
	return _at


func settled(score, hands: AudioStreamPlayer3D, melody: AudioStreamPlayer3D,
		supper: AudioStreamPlayer3D, dt: float) -> bool:
	# A cold 3D start can miss the next buffer while the 2D deck rolls
	# on. Wait for the first mixed samples. Correct only while silent,
	# never seek in the middle of a phrase or change a player's pitch.
	if _guard <= 0.:
		return true
	var i: int = score.current
	if i < 0 or score.names[i] not in score.SUITE or not score.decks[i].playing:
		linked = false
		_guard = 0.
		return true
	_guard = maxf(0., _guard - dt)
	var deck: AudioStreamPlayer = score.decks[i]
	AudioServer.lock()
	var time := fposmod(deck.get_playback_position(), PERIOD)
	var now := hands.get_playback_position()
	var tune := melody.get_playback_position()
	var third := supper.get_playback_position() if supper.stream else now
	AudioServer.unlock()
	# A freshly sought Vorbis decoder can already report 128 samples
	# (4 ms) of read-ahead before its first active buffer. Both clocks
	# must have advanced independently of that prefill.
	if _guard > 0. and (absf(wrapf(now-_at, -36., 36.)) < .008 \
			or absf(wrapf(time-_at, -36., 36.)) < .008):
		return false
	var gap := maxf(absf(wrapf(time-now, -36., 36.)), absf(wrapf(time-tune, -36., 36.)))
	gap = maxf(gap, absf(wrapf(time-third, -36., 36.)))
	if _guard > 0. and _tries > 0 and gap > .035:
		_tries -= 1
		_at = time
		hands.seek(time)
		melody.seek(time)
		if supper.stream:
			supper.seek(time)
		return false
	# If the audio clock stopped, keep the two programs separated.
	linked = gap <= .035
	_guard = 0.
	return true


func local() -> float:
	# Leave a breath between pieces with different keys and tempi.
	return sin(.5*PI*(amount if linked else smoothstep(.42, 1., amount)))


func scale(mix, goal: float, step: float) -> void:
	amount = move_toward(amount, goal, step)
	var gain := cos(.5*PI*(amount if linked else smoothstep(0., .58, amount)))
	var fresh: bool = _clock != mix.time
	_clock = mix.time
	for i in mix.score.decks.size():
		var deck: AudioStreamPlayer = mix.score.decks[i]
		if not deck.playing:
			_streams[i] = null
			continue
		# ShipSound writes absolute gains once per presentation tick. A
		# stationary mixer must not keep multiplying the same quiet deck.
		if fresh or deck.stream != _streams[i] or not is_equal_approx(deck.volume_db, _wet[i]):
			_streams[i] = deck.stream
			_dry[i] = deck.volume_db
		deck.volume_db = maxf(-100., _dry[i] + linear_to_db(maxf(.00001, gain)))
		_wet[i] = deck.volume_db


func release(mix) -> void:
	# Only undo our own last write. Another deck can have taken the slot.
	if is_instance_valid(mix) and is_instance_valid(mix.score):
		for i in mix.score.decks.size():
			var deck: AudioStreamPlayer = mix.score.decks[i]
			if is_instance_valid(deck) and deck.stream and deck.stream == _streams[i] \
					and is_equal_approx(deck.volume_db, _wet[i]):
				deck.volume_db = _dry[i]
	_streams.fill(null)
	_clock = -1.
	_guard = 0.
	amount = 0.
	linked = false
