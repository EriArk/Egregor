# SPDX-License-Identifier: GPL-3.0-or-later
extends Node
## One foreground speaker. The panel owns the page and the reveal clock.
## No speech queue, autonomous chatter, bus edits, simulation or persistence.
const Phrase := preload("phrase.gd")
const Timbre := preload("timbre.gd")
const BANK := "res://assets/audio/quay_speech/quay.wav"
const RATE := Timbre.RATE
const BYTES_PER_MS := RATE * 2 / 1000
const TRIM := .3548 # −9 dB, before the player's Effects and Game volume.
const SPAN := 1.35
const FAST_REVEAL := 8

signal syllable(strength: float, seconds: float)
signal rest(seconds: float)

# Set before an accessible reading is requested, including TTS pre-roll.
# Releasing the block never resumes an old page.
var blocked := false:
	set(value):
		blocked = value
		if blocked:
			stop()
var level := 1.:
	set(value):
		level = clampf(value, 0., 1.) if is_finite(value) else 0.
		if level == 0.:
			stop()
		elif _voice.playing:
			_voice.volume_linear = TRIM * _accent * level

var _ship
var _bound := false
var _words := RegEx.new()
var _voice := AudioStreamPlayer.new()
var _pcm := PackedByteArray()
var _phrase: Phrase
var _at := 0
var _count := 0
var _clock := .0
var _first := -1.
var _wait := .0
var _accent := .0
var _manual := false
var _in_replay := false
var _page := -1
var _presented := false
var _repeat_after := 0
var _turn := 0


func _init() -> void:
	process_mode = PROCESS_MODE_PAUSABLE
	set_process(false)
	_words.compile(Phrase.TOKENS)
	_voice.name = "Murmur"
	_voice.bus = &"Effects"
	add_child(_voice)


func bind(ship, replay := false) -> void:
	stop()
	_in_replay = replay
	process_mode = PROCESS_MODE_ALWAYS if replay else PROCESS_MODE_PAUSABLE
	_ship = ship
	_bound = true
	_page = -1
	_turn = 0
	_repeat_after = 0


func _allowed() -> bool:
	if blocked or level <= 0. or not is_inside_tree() or (get_tree().paused and not _in_replay):
		return false
	if _bound:
		if not is_instance_valid(_ship) or _ship.paused != _in_replay or _ship.suspended_for_focus:
			return false
		if _ship.closing or _ship.transit_locked:
			return false
		var mix = _ship.sound
		# Only the paused screening owns this voice. The live world and
		# its alerts stay paused until Settings gives the controls back.
		if _in_replay:
			return _ship.menu.page == "intro" and _ship.menu.is_visible_in_tree() \
					and mix.enabled and not mix.silent and mix.values.get("Effects",0) > 0 \
					and mix.values.get("Game volume",0) > 0
		if not mix.enabled or mix.silent or mix.danger > 0. or mix.duck > 0.:
			return false
		if mix.values.get("Effects", 0) <= 0 or mix.values.get("Game volume", 0) <= 0:
			return false
		if _ship.flight.avionics.receiver.playing or _ship.companion.voice.busy():
			return false
		# The clearance can be queued one frame before the port radio
		# raises the mixer's duck. Let it and a requested recording finish.
		var landing = _ship.flight.get(&"landing")
		if landing and landing.radio and (landing.radio.pending or landing.radio.player.playing):
			return false
		var soundings = mix.get(&"soundings")
		if soundings and soundings.replaying():
			return false
	var bus := AudioServer.get_bus_index(&"Effects")
	return bus > 0 and not AudioServer.is_bus_mute(0) and not AudioServer.is_bus_mute(bus)


func _load_bank() -> bool:
	if not _pcm.is_empty():
		return true
	if not ResourceLoader.exists(BANK):
		return false
	var wav := load(BANK) as AudioStreamWAV
	if not wav or wav.stereo or wav.mix_rate != RATE or wav.format != AudioStreamWAV.FORMAT_16_BITS:
		return false
	_pcm = wav.data
	return _pcm.size() == Phrase.COLOUR.size() * Phrase.EDGES[-1] * BYTES_PER_MS


func start(identity: String, text: String, emotion := "neutral", role := -1,
		species: String = "Citizen") -> void:
	if identity.is_empty() or text.is_empty() or not Phrase.SPECIES.has(species) or not _allowed():
		stop()
		return
	# Ignore a repaint of this page. Explicit rereads vary the inflection,
	# while the speaker's register and timing remain the same.
	var stamp := hash([identity, text, emotion, role, species])
	var now := Time.get_ticks_msec()
	if stamp == _page and (_presented or now < _repeat_after):
		return
	stop()
	_turn = (_turn + 1) % 6 if stamp == _page else 0
	_page = stamp
	_presented = true
	_repeat_after = now + 350
	var reply := Phrase.new()
	reply.score(_words, identity, text, emotion, role, _turn, species)
	if reply.done():
		return
	_phrase = reply
	_at = 0
	_count = 0
	_clock = 0.
	_first = -1.
	_wait = 0.
	_manual = false
	set_process(true)


func stop() -> void:
	_presented = false
	_finish()


func _finish() -> void:
	# Remember the page stamp until the panel actually closes or changes.
	# A redraw after the last syllable must not start another reply.
	set_process(false)
	_phrase = null
	_voice.stop()
	_voice.stream = null
	_pcm.clear()


func speaking() -> bool:
	return _voice.playing


func _play() -> void:
	# The offline listening fixture substitutes only the output device.
	_voice.play()


func _sound() -> void:
	var take := _phrase.next()
	var clip := AudioStreamWAV.new()
	clip.format = AudioStreamWAV.FORMAT_16_BITS
	clip.mix_rate = RATE
	if _phrase.species == "Citizen":
		if not _load_bank():
			_finish()
			return
		var base: int = _phrase.family * Phrase.EDGES[-1]
		var left: int = (base + Phrase.EDGES[take]) * BYTES_PER_MS
		var right: int = (base + Phrase.EDGES[take+1]) * BYTES_PER_MS
		clip.data = _pcm.slice(left, right)
	else:
		clip.data = Timbre.render(_phrase, take)
	_voice.stream = clip
	_voice.pitch_scale = _phrase.speed()
	_accent = _phrase.strength()
	_voice.volume_linear = TRIM * level * _accent
	_play()
	var duration := clip.get_length() / _voice.pitch_scale
	_wait = duration + _phrase.breath()
	_count = 0
	if _first < 0.:
		_first = _clock
	syllable.emit(_accent, duration)


func tick(dt: float, visible_characters := -1) -> void:
	if not _phrase:
		return
	if not _allowed() or not is_finite(dt) or dt < 0. or dt > .4:
		_finish()
		return
	_clock += dt
	_wait = maxf(0., _wait - dt)
	# A completed line, a frozen count or a long frame cannot build up a
	# backlog of syllables to play after the pilot has moved on.
	if _manual and visible_characters < 0:
		_finish()
		return
	_manual = visible_characters >= 0
	var seen := visible_characters if _manual else 1 + floori(_clock * 26.)
	if seen < _at or (_manual and seen - _at > FAST_REVEAL):
		_finish()
		return
	if _phrase.done() or (_first >= 0. and _clock - _first > SPAN):
		# Normal progress while the closing hum rings out is not a skip.
		_at = seen
		if not speaking():
			_finish()
		return
	seen = mini(seen, _phrase.marks.size())
	var page := _phrase
	while _at < seen and _phrase == page:
		var mark := page.marks[_at]
		_at += 1
		if mark == Phrase.REST or mark == Phrase.COMMA:
			var hold := (.21 if mark == Phrase.REST else .096) + page.spacing
			_wait = maxf(_wait, hold)
			rest.emit(hold)
		elif mark == Phrase.LETTER:
			_count += 1
			if _wait <= 0. and not speaking() and not page.done() and (_first < 0. or _count >= page.stride):
				_sound()
	if _phrase and _at >= _phrase.marks.size() and not speaking():
		_finish()


func _process(_dt: float) -> void:
	# Priority and lifecycle changes may arrive after the panel's last tick.
	if not _allowed() or (_phrase and (_phrase.done() or _at >= _phrase.marks.size()) and not speaking()):
		_finish()


func _notification(what: int) -> void:
	if what in [NOTIFICATION_PAUSED, NOTIFICATION_APPLICATION_FOCUS_OUT, NOTIFICATION_WM_WINDOW_FOCUS_OUT]:
		stop()


func _exit_tree() -> void:
	stop()
	_ship = null
