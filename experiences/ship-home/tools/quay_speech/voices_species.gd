# SPDX-License-Identifier: GPL-3.0-or-later
## Run headless on an imported stage with the market and an existing,
## private FRONTIER_SHOTS folder outside res://. No real-time playback.
extends SceneTree

const Murmur := preload("res://scripts/quay_speech/murmur.gd")
const LINE := "У причала сегодня пахнет тёплым хлебом."
const KEYS := ["quay/first", "quay/rail"]


class Capture extends Murmur:
	var takes: Array[Dictionary] = []
	var until := .0

	# Only replace the physical output. The page, trigger, source samples,
	# pitch, gain, pauses and gesture timing all come from Murmur.
	func _play() -> void:
		var clip := _voice.stream as AudioStreamWAV
		until = _clock + clip.get_length() / _voice.pitch_scale
		takes.append({"at": _clock, "end": until, "data": clip.data,
				"speed": _voice.pitch_scale, "gain": _voice.volume_linear})

	func speaking() -> bool:
		return _voice.stream != null and _clock < until

	func record(identity: String, body: String, species: String) -> void:
		stop()
		takes.clear()
		level = .9
		start(identity, body, "neutral", -1, species)
		# Instant mode uses the game's own automatic reveal clock.
		for frame in 120:
			tick(1. / 60.)
			if not _phrase:
				break

	func wave() -> AudioStreamWAV:
		if takes.is_empty():
			return null
		var frames := ceili((float(takes[-1].end) + .16) * RATE)
		var pcm := PackedByteArray()
		pcm.resize(frames * 2)
		pcm.fill(0)
		var written := 0
		for part: Dictionary in takes:
			var first := roundi((float(part.at) + .06) * RATE)
			if first < written:
				return null
			var data: PackedByteArray = part.data
			var speed: float = part.speed
			var gain: float = part.gain
			var last := (data.size() >> 1) - 1
			var pos := 0.
			written = first
			while pos < last:
				var at := floori(pos) * 2
				var value := lerpf(data.decode_s16(at), data.decode_s16(at + 2), pos - floori(pos))
				pcm.encode_s16(written * 2, roundi(value * gain))
				pos += speed
				written += 1
		var clip := AudioStreamWAV.new()
		clip.format = AudioStreamWAV.FORMAT_16_BITS
		clip.mix_rate = RATE
		clip.data = pcm
		return clip


func _initialize() -> void:
	run.call_deferred()


func run() -> void:
	var folder := OS.get_environment("FRONTIER_SHOTS").simplify_path()
	var project := ProjectSettings.globalize_path("res://").simplify_path().trim_suffix("/")
	if not folder.is_absolute_path() or "://" in folder or not DirAccess.dir_exists_absolute(folder) \
			or folder == project or folder.begins_with(project + "/"):
		push_error("Set FRONTIER_SHOTS to an existing absolute directory outside the project.")
		quit(1)
		return
	for slot in Murmur.Timbre.ROOTS.size():
		if Murmur.Timbre.consonant(slot).is_empty():
			push_error("Missing staged Bazaar syllable %d" % slot)
			quit(1)
			return
	var capture := Capture.new()
	root.add_child(capture)
	var count := 0
	for kind: String in Murmur.Phrase.SPECIES:
		for i in KEYS.size():
			capture.record(KEYS[i], LINE, kind)
			var clip := capture.wave()
			var path := folder.path_join("voice-%s-%d.wav" % [kind, i + 1])
			if not clip or capture.takes.size() != 3 or clip.save_to_wav(path) != OK:
				push_error("Could not render " + path)
				capture.free()
				quit(1)
				return
			print("%s · %.3f s" % [path, clip.get_length()])
			count += 1
	capture.free()
	print("QUAY VOICES · %d files · %s" % [count, LINE])
	quit()
