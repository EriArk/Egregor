# SPDX-License-Identifier: GPL-3.0-or-later
extends Node
## Two local decks. ShipSound pauses both, and Lantern's player grand applies
## its own fade to both after tick(). No transport state belongs to a save.
const ROOT := "res://assets/audio/music/"
const PROGRAMS := {
	"cabin": ["paper_suns", "particles", "airy"],
	"port": ["quay_lights", "snow", "particles", "airy"],
	"orbit": ["golden_wake", "airy", "sector", "exploration"],
	"cruise": ["outworld", "golden_wake", "exploration", "pulse"],
	"approach": ["quay_lights", "exploration", "particles"],
	"tension": ["pulse", "urgent"],
	"grove": ["glass_orchard", "snow", "particles", "exploration"],
	"wild": ["glass_orchard", "sector", "pulse", "airy"],
	"craft": ["cedar_and_thread", "particles"],
	"line": ["windows_in_motion", "exploration"],
	"glasshouse": ["leaves_in_orbit", "particles"],
	"settler": ["a_shared_horizon", "exploration"],
	"copper": ["cg_watermark", "particles"],
	"copper_flow": ["cg_small_rivers", "exploration"],
	"rift": ["battle", "urgent", "pursuit"],
	"alert": ["pursuit", "eclipse", "urgent"],
}
# Four movements play two variations of the same 24 bars without a gap.
# The four earlier recordings have one pass and a free decay.
const LOOPS := ["cedar_and_thread", "windows_in_motion", "leaves_in_orbit", "a_shared_horizon", "cg_watermark", "cg_small_rivers"]
const SUITE := ["paper_suns", "golden_wake", "glass_orchard", "quay_lights"] + LOOPS
const BAR := 3.0 # 12/8 at 80 dotted quarters per minute, tools/music/suite.py
const CHART := 24. * BAR
const BLEND := 2.6
# Entry cues let the first orchestral phrase surface through the engines.
# A return from combat always uses the bookmark instead.
const IN_POINT := {"outworld": 15.9, "pulse": 2.15, "eclipse": 7.35, "sector": 1.25}
const TITLE := {
	"paper_suns": "Paper Suns", "golden_wake": "Golden Wake",
	"glass_orchard": "Glass Orchard", "quay_lights": "Quay Lights",
	"cedar_and_thread": "Cedar and Thread", "windows_in_motion": "Windows in Motion",
	"leaves_in_orbit": "Leaves in Orbit", "a_shared_horizon": "A Shared Horizon",
	"cg_watermark": "The High-Water Mark", "cg_small_rivers": "Small Rivers in the Leaves",
	"pursuit": "Determined Pursuit", "eclipse": "Eclipse Legion", "outworld": "Outworld",
	"particles": "First Light Particles", "exploration": "Exploration Theme",
	"snow": "Through the Snow", "sector": "Sector", "airy": "Airy",
	"pulse": "Pulse", "urgent": "Urgent", "battle": "Space Battle",
}
var decks: Array[AudioStreamPlayer] = []
var levels: Array[float] = [0., 0.]
var names: Array[String] = ["", ""]
var cursor := {}
var bookmarks := {}
var reprise := {}
var current := -1
var program := ""
var candidate := ""
var waited := 0.
var space := 0.
var pending := ""
var duck := 1.
var blend := BLEND
var barline := 0.

func _ready() -> void:
	for i in 2:
		var player := AudioStreamPlayer.new()
		player.bus = &"Music"
		add_child(player)
		decks.append(player)
		player.finished.connect(_ended.bind(i))

func _track(zone: String) -> String:
	return PROGRAMS[zone][cursor.get(zone, 0)]

func _advance(zone: String) -> void:
	cursor[zone] = (cursor.get(zone, 0) + 1) % PROGRAMS[zone].size()

func _ended(index: int) -> void:
	var track := names[index]
	bookmarks.erase(track)
	names[index] = ""
	levels[index] = 0.
	decks[index].stream = null
	if current != index:
		return
	current = -1
	# A natural ending while another cue loads must not skip the new cue.
	if _track(program) != track:
		return
	_advance(program)
	# Walking off the ramp or crossing a climate boundary should not replay
	# the same arrangement immediately after its cadence.
	if track in SUITE:
		for zone: String in PROGRAMS:
			if _track(zone) == track:
				_advance(zone)
	space = 0. if program in ["alert", "rift"] else 9.

func _release(i: int) -> void:
	var player := decks[i]
	if player.playing:
		var pos := player.get_playback_position()
		var carried := current >= 0 and current != i and names[current] in SUITE and names[i] in SUITE
		if carried and names[i] in LOOPS:
			# A fresh visit can hear the other variation even after a short stay.
			reprise[names[i]] = pos < CHART
		elif not carried and (names[i] in LOOPS or player.stream.get_length() - pos > 5.):
			bookmarks[names[i]] = pos
		player.stop()
	names[i] = ""
	player.stream = null
	levels[i] = 0.

func _select(index: int, entry := -1.) -> void:
	var short_visit := names[index] in LOOPS
	blend = BAR * .5 if short_visit else BLEND
	barline = 0.
	if current >= 0 and names[current] in SUITE and names[index] in SUITE:
		# End on the incoming clock's downbeat. A short visit needs one
		# dotted quarter of lead instead of the usual two.
		var pos := decks[current].get_playback_position()
		if short_visit or names[current] in LOOPS:
			pos = entry if entry >= 0. else decks[index].get_playback_position()
		var lead := BAR * (.25 if short_visit else .5)
		blend = lead + fposmod(-pos - lead, BAR)
		barline = pos + blend
	current = index

func _start(track: String, stream: AudioStream) -> void:
	var index := names.find("")
	var pos: float = bookmarks.get(track, IN_POINT.get(track, 0.))
	var carried := track in SUITE and current >= 0 and names[current] in SUITE
	if track in SUITE:
		# One shared place in the arrangement, even after a detour through
		# cruise or combat. A running deck's audio clock beats any bookmark.
		var source := ""
		for key: String in SUITE:
			if bookmarks.has(key):
				source = key
				pos = bookmarks[key]
				bookmarks.erase(key)
		if carried:
			source = names[current]
			pos = decks[current].get_playback_position()
		if (track in LOOPS) != (source in LOOPS):
			pos = fposmod(pos, CHART)
			if track in LOOPS and reprise.get(track, false):
				pos += CHART
	bookmarks.erase(track)
	var player := decks[index]
	player.stream = stream
	names[index] = track
	player.volume_db = -80.
	player.play(pos)
	if carried and (track in LOOPS or names[current] in LOOPS):
		# A cold Vorbis seek can miss a buffer. Correct while silent and
		# allow one retry if the correction itself straddled a mix. Take
		# only the clock snapshot under lock, never play or seek.
		for attempt in 2:
			AudioServer.lock()
			var source_pos := decks[current].get_playback_position()
			var at := player.get_playback_position()
			AudioServer.unlock()
			var drift := wrapf(source_pos - at, -CHART * .5, CHART * .5)
			if drift <= .035:
				break
			pos = fposmod(at + drift, stream.get_length())
			player.seek(pos)
	_select(index, pos)

func _failed(track: String) -> void:
	if track in SUITE:
		_advance(program) # An incomplete installation can still play the existing catalogue.
	else:
		space = 20.

func _load_track(track: String, muted: bool) -> void:
	if not pending.is_empty():
		var path := ROOT + pending + ".ogg"
		var status := ResourceLoader.load_threaded_get_status(path)
		if status == ResourceLoader.THREAD_LOAD_IN_PROGRESS:
			return
		var wanted := pending == track and not muted and space <= 0.
		if status == ResourceLoader.THREAD_LOAD_LOADED:
			# During a third request let the quieter deck finish its quick
			# release before reusing it. Never discard an audible stream.
			if wanted and "" not in names:
				return
			var stream: AudioStream = ResourceLoader.load_threaded_get(path)
			if wanted and stream:
				_start(track, stream)
			elif wanted:
				_failed(track)
		elif wanted:
			_failed(track)
		pending = ""
		return
	if muted or space > 0. or track in names:
		return
	if ResourceLoader.load_threaded_request(ROOT + track + ".ogg", "AudioStream") == OK:
		pending = track
	else:
		_failed(track)

func tick(zone: String, dt: float, quiet: bool, muted: bool) -> void:
	if zone != candidate:
		candidate = zone
		waited = 0.
	waited += dt
	var danger := zone in ["alert", "rift"]
	var settle := .2 if zone in ["craft", "line", "glasshouse", "settler", "copper", "copper_flow"] else 1.1
	if zone != program and (program.is_empty() or danger or waited >= settle):
		program = zone
		space = 0.
	space = maxf(0., space - dt)
	var track := _track(program)
	var playing := names.find(track)
	if not muted and playing >= 0 and current != playing:
		_select(playing)
	_load_track(track, muted)
	if muted:
		# Keep a single suite bookmark if the slider reaches zero mid-blend.
		for i in 2:
			if i != current and not names[i].is_empty():
				_release(i)
		if current >= 0:
			_release(current)
		current = -1
		return

	var duration := .8 if danger else blend
	if "" not in names and track not in names:
		# Make a deck available without cutting the louder part of a fade.
		current = 0 if levels[0] > levels[1] else 1
		duration = .12 if danger else .55
	var step := dt / duration
	# ShipSound caps dt during a slow frame. If the audio thread kept playing,
	# spread the rest of the fade over the time actually left to the barline.
	# Even after a missed bar, allow half a second for a full-scale move.
	if barline > 0. and current >= 0 and names[current] == track and levels[current] < 1.:
		var left := barline - decks[current].get_playback_position() + dt
		if names[current] in LOOPS and left > 2. * BAR:
			left -= 2. * CHART # The audio thread has crossed the loop seam.
		var rate := (1. - levels[current]) / maxf(.001, left)
		var timed := dt * minf(2., rate)
		# Under load the control clock can also run ahead of the music.
		# Let a local blend slow down as well as catch up to the bar.
		step = timed if names[current] in LOOPS or names[1-current] in LOOPS else maxf(step, timed)
	duck = move_toward(duck, .4 if quiet else 1., dt * 2.)
	for i in 2:
		if names[i].is_empty():
			continue
		levels[i] = move_toward(levels[i], 1. if i == current else 0., step)
		if i != current and levels[i] <= 0.:
			_release(i)
			continue
		var gain := .56 if names[i] in ["pursuit", "urgent", "eclipse"] else .445
		decks[i].volume_linear = gain * sin(levels[i] * PI * .5) * duck

func title() -> String:
	return TITLE.get(names[current], "") if current >= 0 else ""
