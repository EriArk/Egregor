# SPDX-License-Identifier: GPL-3.0-or-later
## Isolated listening fixture. Capture the real Effects, Music and Master paths.
extends SceneTree

const Murmur := preload("res://scripts/quay_speech/murmur.gd")
const Score := preload("res://scripts/adaptive_score.gd")
const INTRO := "The boat is almost ready."
const TAPS := [&"Effects", &"Music", &"Master"]
const LANES := [
	# Start, actor, emotion, plain page, reveal rate. Six trades and two neighbours.
	[.45, 0, "neutral", INTRO, 26], [2., 1, "neutral", INTRO, 26],
	[3.55, 2, "neutral", INTRO, 26], [5.1, 3, "neutral", INTRO, 26],
	[6.65, 4, "neutral", INTRO, 26], [8.2, 5, "neutral", INTRO, 26],
	[9.75, 6, "warm", INTRO, 26], [11.3, 7, "curious", INTRO, 26],
	# The cartographer, one line in six moods.
	[13.45, 2, "neutral", "Море сегодня светлое.", 21],
	[15.15, 2, "curious", "Море сегодня светлое.", 21],
	[16.85, 2, "pleased", "Море сегодня светлое.", 21],
	[18.55, 2, "worried", "Море сегодня светлое.", 21],
	[20.25, 2, "quiet", "Море сегодня светлое.", 21],
	[21.95, 2, "warm", "Море сегодня светлое.", 21],
	# A sequence of short turns against Cedar and Thread. Auto reveal on the last two.
	[25.20, 0, "warm", "The cuttings have taken root.", 25],
	[27.65, 1, "curious", "А как там наша помпа?", 22],
	[30.20, 2, "neutral", "我来给浅滩画一张地图。", 11],
	[32.60, 3, "pleased", "¡El pan acaba de salir!", 30],
	[35.10, 4, "warm", "Chegou uma carta para você.", 28],
	[37.60, 5, "curious", "あの星、見えますか？", 10],
	[40.05, 6, "quiet", "Almost home.", 0],
	[42.20, 7, "pleased", "Добро пожаловать!", 0],
]
var score := Score.new()
var speech := Murmur.new()
var taps := {}
var files := {}
var counts := PackedInt32Array()
var spot := -1
var time := 0.
var errors := 0


func _initialize() -> void:
	run.call_deferred()


func expect(ok: bool, label: String) -> void:
	if not ok:
		errors += 1
		push_error(label)


func heard(strength: float, length: float) -> void:
	counts[spot] += 1
	print("Take %02d · %6.3f s · voice %d · speed %.3f · weight %.2f · length %.3f s" % [
			spot, time, speech._phrase.family, speech._voice.pitch_scale, strength, length])


func reveal(dt: float) -> void:
	if spot+1 < LANES.size() and time >= LANES[spot+1][0]:
		speech.stop()
		spot += 1
		var row: Array = LANES[spot]
		var person: int = row[1]
		var key := "egregore/atlas-v2/sounding-v1/%d/passenger" % (135 + person)
		if person >= 6:
			key = "quay/%d/counter" % person
		speech.start(key, row[3], row[2], person if person < 6 else -1)
		print("Page %02d · %6.3f s · %d · %s · %s" % [spot, time, person, row[2], row[3]])
	if spot >= 0:
		var rate: int = LANES[spot][4]
		var line: String = LANES[spot][3]
		var visible := mini(line.length(), 1 + floori((time-LANES[spot][0])*rate)) if rate else -1
		speech.tick(dt, visible)
	if time >= 24.:
		score.tick("craft", dt, false, false)


func run() -> void:
	root.add_child(score)
	root.add_child(speech)
	speech.syllable.connect(heard)
	counts.resize(LANES.size())
	var rate := AudioServer.get_mix_rate()
	var gains := [.9, .75, 1.]
	var original := []
	for i in TAPS.size():
		var bus := AudioServer.get_bus_index(TAPS[i])
		original.append(AudioServer.get_bus_volume_db(bus))
		AudioServer.set_bus_volume_db(bus, linear_to_db(gains[i]))
		var tap := AudioEffectCapture.new()
		tap.buffer_length = 2.
		AudioServer.add_bus_effect(bus, tap)
		taps[TAPS[i]] = tap
		var path := "user://quay-%s-%d.f32" % [TAPS[i], rate]
		files[TAPS[i]] = FileAccess.open(path, FileAccess.WRITE)
		expect(files[TAPS[i]] != null, "Open " + path)
	var frames := 0
	var deadline := Time.get_ticks_msec() + 95000
	AudioServer.lock()
	for tap: AudioEffectCapture in taps.values():
		tap.clear_buffer()
	AudioServer.unlock()
	while time < 45. and Time.get_ticks_msec() < deadline:
		await process_frame
		OS.delay_msec(7)
		var n: int = taps.Master.get_frames_available()
		for tap: AudioEffectCapture in taps.values():
			n = mini(n, tap.get_frames_available())
		if n == 0:
			continue
		for key in TAPS:
			files[key].store_buffer(taps[key].get_buffer(n).to_byte_array())
		frames += n
		time = frames / rate
		reveal(minf(.1, n / rate))
	for i in TAPS.size():
		var bus := AudioServer.get_bus_index(TAPS[i])
		expect(taps[TAPS[i]].get_discarded_frames() == 0, "Continuous " + TAPS[i])
		AudioServer.remove_bus_effect(bus, AudioServer.get_bus_effect_count(bus) - 1)
		AudioServer.set_bus_volume_db(bus, original[i])
		files[TAPS[i]].close()
	for i in counts.size():
		expect(counts[i] >= 1 and counts[i] <= 3, "Gesture count on page %d" % i)
	expect(time >= 45. and score.title() == "Cedar and Thread", "Music remained independent")
	print("QUAY REEL · %d Hz · %d frames · %d pages · %s" % [
			rate, frames, counts.size(), "PASS" if not errors else "FAIL"])
	speech.stop()
	speech.queue_free()
	score.queue_free()
	# Let the Dummy driver return its last mixed buffers after free.
	await create_timer(.24, true, false, true).timeout
	quit(int(errors > 0))
