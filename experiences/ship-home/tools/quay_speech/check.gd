# SPDX-License-Identifier: GPL-3.0-or-later
## Run with real time, Dummy audio and the project's standard bus layout.
extends SceneTree

const Murmur := preload("res://scripts/quay_speech/murmur.gd")
const Phrase := preload("res://scripts/quay_speech/phrase.gd")
const LINE := "The tide has turned. We can go out together."

class Fox extends RefCounted:
	var reading := false
	func busy() -> bool:
		return reading

class Recorder extends RefCounted:
	var active := false
	func replaying() -> bool:
		return active

class Ship extends RefCounted:
	var paused := false
	var suspended_for_focus := false
	var transit_locked := false
	var closing := false
	var sound := {"silent": false, "enabled": true, "danger": 0., "duck": 0.,
			"soundings": Recorder.new(), "values": {"Effects": 75, "Game volume": 80, "Music": 60, "Ambience": 70}}
	var flight := {"avionics": {"receiver": {"playing": false}},
			"landing": {"radio": {"player": {"playing": false}, "pending": null}}}
	var companion := {"voice": Fox.new()}

var speech := Murmur.new()
var ship := Ship.new()
var checks := 0
var failures: Array[String] = []
var heard := 0
var rests := 0
var index := 0


func _initialize() -> void:
	run.call_deferred()


func check(ok: bool, message: String) -> void:
	checks += 1
	if not ok:
		failures.append(message)
		push_error(message)


func mark(strength: float, duration: float) -> void:
	heard += 1
	check(strength > 0. and strength <= 1. and duration > .1 and duration < .33, "Gesture bounds")


func pause_at(duration: float) -> void:
	rests += 1
	check(duration > .09 and duration < .42, "Silent breath")


func start_line() -> void:
	index += 1
	speech.start("quay/%d" % index, LINE, "warm", index % 6)
	speech.tick(.02, 1)
	check(speech.speaking(), "Prompt opens on first letter %d" % index)


func clear(label: String) -> void:
	check(not speech.speaking() and not speech._voice.stream and speech._pcm.is_empty()
			and not speech._phrase and not speech.is_processing(), label)


func letters() -> void:
	for silent: String in [
			"CC/42   232CC  ９ＣＣ   № 1  ₽ € + ",
			"⁴²Ⅷ ½ ① 1️⃣ 3.14…？！。:    \n\t", "🪸 🧑🏾‍🚀🗺️🚩🇧🇷🐚❤️‍🔥",
			"\u0308\u0301\u20dd\u200d\u200e\u0007", "[wave][pause] *laugh* <nod> {actor} (sigh)",
			"[img]res://icon.png[/img][color=lime][/color]&nbsp;", "    "]:
		speech.start("counter", silent)
		speech.tick(.1)
		clear("No voice on symbols, markup or whitespace")
	check(heard == 0, "No false attacks")
	for text: String in ["A", "Ё", "水", "ñ", "ã", "え", "𠀀"]:
		var before := heard
		speech.start("counter", "1 CC   " + text)
		speech.tick(.04, 7)
		check(heard == before and speech._pcm.is_empty(), "Silent prefix for " + text)
		speech.tick(.04, 8)
		check(heard == before + 1, "First visible letter " + text)
		speech.stop()
	for row: Array in [["e\u0301", 1], ["Ко́шка", 5], ["船を出そう", 5], ["谢谢！", 2],
			["¿Sí? 12 CC", 2], ["pão", 3], ["[b]Dock[/b] 🧑‍🚀 11CC", 4], ["No. 5", 2]]:
		var parsed := Phrase.new()
		parsed.score(speech._words, "reader", row[0], "neutral", -1, 0)
		check(parsed.marks.count(Phrase.LETTER) == row[1], "Letter count in " + row[0])
	var before_rest := rests
	speech.start("reader", "，[pause]Espera")
	speech.tick(.03, 1)
	speech.tick(.03, 8)
	check(rests == before_rest + 2 and not speech.speaking(), "Comma and marked rest")
	speech.tick(.06, 9)
	check(not speech.speaking(), "Letter respects the breath")
	speech.tick(.3, 9)
	check(not speech.speaking(), "No catch-up on a frozen letter")
	speech.tick(.03, 10)
	check(speech.speaking(), "Resume on a new letter")
	speech.stop()


func profiles() -> void:
	var voices := {}
	var shortest := 1.
	var longest := 0.
	for i in 60:
		var key := "egregore/atlas-v2/sounding-v1/%d/passenger" % (32 + i)
		var a := Phrase.new()
		var b := Phrase.new()
		a.score(speech._words, key, LINE, "warm", i % 6, 0)
		b.score(speech._words, key, "洪水退了。", "curious", i % 6, 1)
		check(a.family == i % 6 and a.family == b.family, "Specialist")
		check(a.spacing < b.spacing and a.pitch < b.pitch, "Intonation")
		b = Phrase.new()
		b.score(speech._words, key, LINE, "warm", i % 6, 0)
		check(a.motions == b.motions and a.pitch == b.pitch and a.spacing == b.spacing, "Stable identity")
		for mood: String in ["neutral", "warm", "curious", "pleased", "worried", "quiet"]:
			var choice := Phrase.new()
			choice.score(speech._words, key, LINE, mood, i % 6, i % 6)
			var distinct := {}
			for motion: int in choice.motions:
				distinct[motion] = true
			check(distinct.size() == choice.motions.size(), "Distinct takes in " + mood)
		var staff := Phrase.new()
		staff.score(speech._words, key + "/counter", LINE, "neutral", -1, 0)
		voices[staff.family] = true
		for page: Phrase in [a, b, staff]:
			check(page.motions.size() <= 3, "Concise")
			while not page.done():
				var take := page.next()
				var seconds: float = (Phrase.EDGES[take+1] - Phrase.EDGES[take]) * .001 / page.speed()
				shortest = minf(shortest, seconds)
				longest = maxf(longest, seconds)
	check(voices.size() == 6, "Staff draw from all six profiles")
	print("60 identity keys · %d staff families · %.3f–%.3f s per gesture" % [voices.size(), shortest, longest])


func cancellation() -> void:
	speech.start("soft", LINE, "quiet", 5)
	for i in range(1, 14):
		speech.tick(.002, i)
	check(speech.speaking(), "Individual fast letters leave the final hum intact")
	speech.stop()
	start_line()
	speech.tick(.04, LINE.length())
	clear("Instant reveal")
	start_line()
	speech.tick(.07, 0)
	clear("Backwards seek")
	start_line()
	speech.tick(.8, 2)
	clear("No burst after a stall")
	start_line()
	speech.tick(.02, -1)
	clear("Manual to reveal-all")
	start_line()
	var initial := heard
	for i in 25:
		speech.start("quay/%d" % index, LINE, "warm", index % 6)
		speech.tick(.01, 1)
	check(heard == initial, "Repaint makes no new sound")
	speech.stop()
	speech.start("quay/%d" % index, LINE, "warm", index % 6)
	speech.tick(.02, 1)
	clear("Immediate duplicate")
	start_line()
	speech.level = .5
	check(is_equal_approx(speech._voice.volume_linear, Murmur.TRIM * .95 * .5), "Separate level")
	speech.level = 0.
	clear("Separate mute")
	speech.level = 1.
	start_line()
	speech.blocked = true
	clear("Extra priority")
	speech.blocked = false
	start_line()
	paused = true
	paused = false
	clear("Tree pause cancels immediately")
	start_line()
	speech.notification(Node.NOTIFICATION_APPLICATION_FOCUS_OUT)
	clear("Application loses focus")
	start_line()
	speech.notification(Node.NOTIFICATION_WM_WINDOW_FOCUS_OUT)
	clear("Window loses focus")
	start_line()
	speech.bind(ship)
	clear("Rebind discards the prior page")
	for i in 48:
		start_line()
		check(speech.get_child_count() == 1 and speech._voice.max_polyphony == 1, "Monophonic replacement")
	speech.stop()
	clear("Rapid speaker changes")


func priority() -> void:
	for key: String in ["paused", "transit_locked", "closing", "suspended_for_focus"]:
		start_line()
		ship.set(key, true)
		speech.tick(.016, 2)
		clear(key)
		ship.set(key, false)
	for obj: Dictionary in [ship.sound, ship.sound.values, ship.flight.avionics.receiver,
			ship.flight.landing.radio.player]:
		for key: String in obj.keys():
			var old: Variant = obj[key]
			var limits := {"enabled": false, "silent": true, "Effects": 0, "Game volume": 0,
					"danger": 1., "duck": .18, "playing": true}
			if not limits.has(key):
				continue
			start_line()
			obj[key] = limits[key]
			speech.tick(.016, 2)
			clear("Yield to " + key)
			speech.start("blocked", LINE)
			obj[key] = old
			speech.tick(.2, 3)
			clear("No late start " + key)
	start_line()
	ship.flight.landing.radio.pending = AudioStreamWAV.new()
	speech.tick(.02, 2)
	clear("Priority starts before clearance playback")
	ship.flight.landing.radio.pending = null
	start_line()
	ship.sound.soundings.active = true
	speech.tick(.02, 2)
	clear("Journal recording takes over")
	speech.start("history", LINE)
	ship.sound.soundings.active = false
	speech.tick(.02, 3)
	clear("No stale page after requested listening")
	start_line()
	ship.companion.voice.reading = true
	speech.tick(.02, 2)
	clear("Fox has priority")
	ship.companion.voice.reading = false
	for name_bus: String in ["Master", "Effects"]:
		start_line()
		var bus := AudioServer.get_bus_index(name_bus)
		AudioServer.set_bus_mute(bus, true)
		speech.tick(.016, 2)
		clear("Bus mute " + name_bus)
		AudioServer.set_bus_mute(bus, false)
	ship.sound.values.Music = 0
	ship.sound.values.Ambience = 0
	start_line()
	speech.stop()


func actual_audio() -> void:
	# Flush the preceding same-frame start/stop stress test. A full buffer
	# can still be pre-roll. Require actual voiced samples before blocking.
	await create_timer(.24, true, false, true).timeout
	var bus := AudioServer.get_bus_index(&"Effects")
	var slot := AudioServer.get_bus_effect_count(bus)
	var tap := AudioEffectCapture.new()
	tap.buffer_length = 2.
	AudioServer.add_bus_effect(bus, tap)
	start_line()
	var rate := AudioServer.get_mix_rate()
	var until := Time.get_ticks_msec() + 2000
	var peak := 0.
	var onset := -1
	var frames := 0
	while peak < .012 and Time.get_ticks_msec() < until:
		await process_frame
		OS.delay_msec(6)
		var count := tap.get_frames_available()
		if count == 0:
			continue
		for sample: Vector2 in tap.get_buffer(count):
			peak = maxf(peak, absf(sample.x))
			if onset < 0 and peak >= .012:
				onset = frames
			frames += 1
	check(onset >= 0 and peak < .24, "Audible bounded gesture before interruption")
	# No host tick after the interruption. The independent priority guard
	# must discard the rest of this page on its own.
	ship.flight.avionics.receiver.playing = true
	await process_frame
	await process_frame
	clear("Receiver interrupted between panel ticks")
	ship.flight.avionics.receiver.playing = false
	speech.tick(.032, 3)
	var release := tap.get_frames_available()
	until = Time.get_ticks_msec() + 2000
	while tap.get_frames_available() < release + .56*rate and Time.get_ticks_msec() < until:
		await process_frame
		OS.delay_msec(8)
	var samples := tap.get_buffer(tap.get_frames_available())
	var tail := 0.
	for i in range(release + ceili(.12*rate), samples.size()):
		tail = maxf(tail, absf(samples[i].x))
	print("Effects · %d Hz · onset frame %d · %.1f dBFS peak · %.7f after interruption" % [
			rate, onset, linear_to_db(peak), tail])
	check(samples.size() >= release + .54*rate and tap.get_discarded_frames() == 0, "Complete buffer")
	check(tail < .00001, "No sound after the driver drains")
	AudioServer.remove_bus_effect(bus, slot)
	var same := "quay/%d" % index
	speech.start(same, LINE, "warm", index % 6)
	speech.tick(.02, 1)
	clear("Redraw stays silent after interruption")
	speech.stop()
	speech.start(same, LINE, "warm", index % 6)
	speech.tick(.02, 1)
	check(speech.speaking(), "Explicit reread can answer again")
	speech.stop()


func run() -> void:
	root.add_child(speech)
	speech.bind(ship)
	speech.syllable.connect(mark)
	speech.rest.connect(pause_at)
	check(speech._voice.bus == &"Effects" and speech._pcm.is_empty(), "Lazy Effects player")
	letters()
	profiles()
	cancellation()
	priority()
	await actual_audio()
	start_line()
	var ref: WeakRef = weakref(speech)
	speech.queue_free()
	# Let the Dummy driver return its last mixed buffers after free.
	await create_timer(.24, true, false, true).timeout
	check(not ref.get_ref() and not ResourceLoader.has_cached(Murmur.BANK), "Speaker and bank released")
	print("QUAY SPEECH · %d checks · %s" % [checks, "PASS" if failures.is_empty() else str(failures)])
	quit(int(not failures.is_empty()))
