# SPDX-License-Identifier: GPL-3.0-or-later
extends Node
## Local two-deck transport. A door, lesson, retry or map page is not a cue.
## Quietly hand the mix to in-world instruments after tick(), just as before.
const Book = preload("score_book.gd")
const ROOT := "res://assets/audio/music/"
const PROGRAMS := Book.PROGRAMS
const TITLE := Book.TITLE
# Only the in-world instruments use the older common chart internally.
# No independent performance is locked to their phase.
const SUITE := []
const BAR := 3.
const CHART := 72.
const LOOPS := []
const GAP := .04
const SILENT := -80.
var decks: Array[AudioStreamPlayer] = []
var levels: Array[float] = [0., 0.]
var names: Array[String] = ["", ""]
var cursor := {}
var bookmarks := {}
var current := -1
var program := ""
var candidate := ""
var waited := 0.
var space := 0.
var pending := ""
var duck := 1.
var blend := 2.6
var _intro := -1.
var _lift := false
var _lift_due := 0.
var _lifted := false
var _ended_film := false
var _unavailable := {}
var _recent := ""
var _lost := false


func _ready() -> void:
	for i in 2:
		var player := AudioStreamPlayer.new()
		player.bus = &"Music"
		add_child(player)
		decks.append(player)
		player.finished.connect(_ended.bind(i))


func reset() -> void:
	for i in decks.size(): _release(i, false)
	program = ""
	candidate = ""
	_recent = ""
	waited = 0.
	space = 0.
	current = -1
	_intro = -1.
	duck = 1.
	_lift = false
	_lift_due = 0.
	_lifted = false
	_ended_film = false
	_unavailable.clear()
	cursor.clear()
	bookmarks.clear()
	# A request already submitted to Godot still needs to be drained.


# Connect to a local post-commit signal, never to descent, a panel, a
# rehydrated manifest or a press of the throttle. Even a muted pilot can
# never collect this cue later by moving the slider or restarting a save.
func took_off(event: String) -> void:
	if event != "undock" or _lifted: return
	_lifted = true
	_lift = true
	_lift_due = 4.


func align_intro(seconds: float) -> void:
	_intro = seconds


func _advance(zone: String) -> void:
	var n: int = PROGRAMS[zone].size()
	if n: cursor[zone] = (cursor.get(zone,0) + 1) % n


func _track(zone: String) -> String:
	if not PROGRAMS.has(zone): return ""
	var list: Array = PROGRAMS[zone]
	for i in list.size():
		var name_key: String = list[cursor.get(zone,0)]
		if not _unavailable.has(name_key) and (list.size()==1 or name_key != _recent):
			return name_key
		_advance(zone)
	# After a real ending and a rest, a single surviving recording is
	# preferable to silencing the entire region when a file is missing.
	if _recent in list and not _unavailable.has(_recent):
		cursor[zone] = list.find(_recent)
		return _recent
	return ""


func _release(i: int, keep := true) -> void:
	var player := decks[i]
	var track := names[i]
	if keep and not track.is_empty() and track not in ["skyward","signallamp"] and player.playing and player.stream:
		var pos := player.get_playback_position()
		if player.stream.get_length() - pos > 5.:
			bookmarks[track] = pos
		else:
			_recent = track
	player.stop()
	player.stream = null
	names[i] = ""
	levels[i] = 0.
	if i == current: current = -1


func _ended(i: int) -> void:
	# An old stream's completion cannot consume the incoming movement.
	if names[i].is_empty() or decks[i].playing: return
	var track := names[i]
	var active := current == i
	bookmarks.erase(track)
	_release(i, false)
	if not active: return
	if track == "skyward":
		_lift = false
		space = 6.
	elif track == "signallamp":
		_ended_film = true
	elif _track(program) == track:
		_recent = track
		_advance(program)
		space = Book.HUSH.get(program, 12.)


func _start(track: String, stream: AudioStream) -> void:
	var i := names.find("")
	if i < 0 or not stream or track in names: return
	var pos: float = bookmarks.get(track, Book.CUES.get(track, 0.))
	if track == "signallamp": pos = maxf(0.,_intro)
	bookmarks.erase(track)
	var p := decks[i]
	if pos >= stream.get_length() - .08:
		if track == "signallamp":
			_ended_film = true
			return
		pos = 0.
	p.stream = stream
	p.volume_db = SILENT
	names[i] = track
	levels[i] = 0.
	current = i
	p.play(pos)


func _failed(track: String) -> void:
	# Only consult other approved performances, once per missing source.
	_unavailable[track] = true
	if track == "skyward": _lift=false
	if track == "signallamp": _ended_film=true
	if _track(program).is_empty(): space = 20.


func _load_track(track: String) -> void:
	if not pending.is_empty():
		var path := ROOT + pending + ".ogg"
		var status := ResourceLoader.load_threaded_get_status(path)
		if status == ResourceLoader.THREAD_LOAD_IN_PROGRESS: return
		if status == ResourceLoader.THREAD_LOAD_LOADED:
			if pending == track and "" not in names: return
			var clip: AudioStream = ResourceLoader.load_threaded_get(path)
			if pending == track:
				if clip: _start(track,clip)
				else: _failed(track)
		elif pending == track: _failed(track)
		pending = ""
		return
	if track.is_empty() or track in names: return
	var uri := ROOT + track + ".ogg"
	if ResourceLoader.exists(uri,"AudioStream") and ResourceLoader.load_threaded_request(uri,"AudioStream") == OK:
		pending = track
	else: _failed(track)


func _choose(zone: String, dt: float, muted: bool) -> void:
	if _lift:
		_lift_due -= dt
		if muted or zone in Book.THREAT or zone not in ["approach","orbit","cruise","settler"] \
				or (_lift_due <= 0. and "skyward" not in names):
			_lift = false
		else: zone = "lift"
	if zone != candidate:
		candidate = zone
		waited = 0.
	waited += dt
	if zone == program or waited < Book.delay(program,zone): return
	var was := program
	blend = Book.transition(was,zone)
	program = zone
	if zone == "overture": _ended_film = false
	if zone in Book.EVENTS or zone in Book.THREAT or was in Book.THREAT: space = 0.
	if zone == "mirror": space = 1.15
	if was == "settling" and zone == "threshold": space = 2.4
	# Keep the same pulse through a warning that breaks into combat.
	if zone in Book.THREAT and was in Book.THREAT and current >= 0 and names[current] in PROGRAMS[zone]:
		cursor[zone] = PROGRAMS[zone].find(names[current])


func _move(track: String, dt: float, quiet: bool) -> void:
	var found := names.find(track) if not track.is_empty() else -1
	if found >= 0: current = found
	var waiting := found < 0 and not track.is_empty()
	var wanted := -1 if not waiting and found < 0 else current
	# During an asynchronous read retain the live source. If both slots
	# are busy, release only the quieter side, including rapid reversals.
	var rate := maxf(.16, blend)
	if waiting and "" not in names:
		wanted = 0 if levels[0] > levels[1] else 1
		current = wanted
		rate = .19 if program in Book.THREAT else .61
	elif found >= 0 and names[1-found].is_empty() and levels[found] <= .001:
		rate = minf(rate, .52)
	var soft := .36 if quiet else 1.
	duck = move_toward(duck,soft,dt*(4.6 if quiet else .82))
	for i in 2:
		if names[i].is_empty(): continue
		var enter := i == wanted
		var speed := dt / rate
		if enter and names[1-i].is_empty():
			speed = dt / (.32 if program == "overture" else minf(rate,1.64))
		levels[i] = move_toward(levels[i],1. if enter else 0.,speed)
		if not enter and levels[i] <= 0.:
			_release(i)
			continue
		# Clear the first rhythmic phrase before raising a second one. Use
		# the same curve on reversal to avoid a sudden jump in either deck.
		var gain: float = Book.GAIN[names[i]] * duck
		decks[i].volume_linear = gain * smoothstep(.18,1.,levels[i])


func tick(zone: String, dt: float, quiet: bool, muted: bool) -> void:
	if _lost or dt <= 0.: return
	if not PROGRAMS.has(zone): zone = "settling"
	dt = minf(dt,.1)
	space = maxf(0.,space-dt)
	_choose(zone,dt,muted)
	var track := "" if muted or space > 0. or (program=="overture" and _ended_film) else _track(program)
	_load_track(track)
	if muted:
		for i in 2:
			if not names[i].is_empty(): _release(i)
		return
	_move(track,dt,quiet)


func hold(value: bool) -> void:
	_lost = value
	for p in decks: p.stream_paused = value


func title() -> String:
	return TITLE.get(names[current],"") if current >= 0 else ""
