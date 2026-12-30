# SPDX-License-Identifier: GPL-3.0-or-later
extends RefCounted
## The same striker and chipped die are heard on the wreck, at Rook's
## counter and in the timetable archive. Only play the mechanism here.
const REEL := preload("res://assets/audio/return-flight/archive.ogg")
const KEY := "ticket-punch"


static func cut() -> AudioStreamWAV:
	# See bake_return_flight.archive. 330 ms of catches and silence precede
	# the stamp. The boarding announcement starts at 665 ms.
	var rate := roundi(AudioServer.get_mix_rate())
	var reader := REEL.instantiate_playback()
	reader.start(.33)
	var frames := reader.mix_audio(1., roundi(rate * .325))
	reader.stop()
	var pcm := PackedByteArray()
	var fade := maxi(1, roundi(rate * .004))
	pcm.resize(frames.size() * 2)
	for i in frames.size():
		var gain := minf(1., float(mini(i, frames.size()-1-i)) / fade)
		pcm.encode_s16(2*i, roundi(32767. * clampf(frames[i].x * gain, -1., 1.)))
	var sample := AudioStreamWAV.new()
	sample.format = AudioStreamWAV.FORMAT_16_BITS
	sample.mix_rate = rate
	sample.data = pcm
	return sample


static func ring(home) -> void:
	var bank: Dictionary = home.sound.samples
	if not bank.has(KEY):
		bank[KEY] = cut()
	home.sound.cue(KEY, -3.)
