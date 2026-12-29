# SPDX-License-Identifier: GPL-3.0-or-later
extends RefCounted
## A single dry, mono utterance. The consonants are Egregore's original
## Bazaar voices, read in place. No new sample bank, mixer effects or tails.
const Phrase := preload("phrase.gd")
const RATE := 24000
const PLAZA := "res://market/plaza/assets/audio/voice%d.wav"
const ROOTS := [195., 202., 209., 216., 222., 229.]

# In Phrase order: round, tap, curl, chuckle, hum, tip, wonder.
# Each row gives a consonant, length in ms, and three throat pitches in Hz.
# The bends, apertures and pulses below belong to the species, not the role.
const TAKES := {
	"Bunny": [
		[4, 146, 292, 357, 308], [3, 120, 337, 368, 284], [5, 168, 307, 286, 382],
		[4, 214, 340, 385, 312], [2, 162, 314, 327, 279], [5, 125, 302, 366, 343],
		[3, 189, 324, 295, 392],
	],
	"Yeti": [
		[1, 235, 106, 134, 113], [0, 174, 129, 142, 105], [2, 248, 102, 124, 133],
		[1, 268, 122, 146, 104], [0, 259, 124, 118, 96], [2, 191, 111, 141, 129],
		[1, 251, 114, 103, 147],
	],
	"Frog": [
		[2, 171, 146, 227, 158], [1, 123, 209, 238, 157], [3, 194, 154, 224, 182],
		[2, 222, 172, 241, 152], [1, 168, 193, 204, 137], [3, 139, 145, 229, 194],
		[2, 211, 185, 148, 238],
	],
	"Dino": [
		[0, 181, 169, 159, 127], [3, 133, 154, 184, 138], [4, 207, 134, 179, 145],
		[3, 239, 179, 187, 134], [1, 191, 157, 147, 120], [0, 148, 155, 185, 163],
		[4, 218, 161, 138, 191],
	],
	"Birb": [
		[5, 139, 419, 571, 462], [4, 120, 551, 612, 409], [3, 169, 582, 405, 570],
		[5, 201, 473, 633, 434], [2, 153, 482, 519, 374], [4, 124, 406, 606, 573],
		[5, 180, 492, 398, 652],
	],
	"Lumi": [
		[2, 221, 224, 268, 244], [5, 164, 271, 282, 232], [0, 237, 246, 224, 288],
		[3, 256, 231, 286, 251], [2, 248, 248, 252, 209], [5, 185, 215, 267, 281],
		[0, 262, 236, 217, 306],
	],
}


static var _consonants: Dictionary = {}


static func consonant(slot: int) -> PackedByteArray:
	if _consonants.has(slot):
		return _consonants[slot]
	# Development trees may omit the market. The voiced part is independent.
	var path := PLAZA % slot
	if ResourceLoader.exists(path):
		var wav := load(path) as AudioStreamWAV
		if wav and not wav.stereo and wav.mix_rate == RATE:
			if wav.format == AudioStreamWAV.FORMAT_16_BITS:
				_consonants[slot] = wav.data
			else:
				# Export imports these six takes as QOA. Decode with Godot's
				# own stream playback at source rate, without an output bus.
				var count := roundi(wav.get_length() * RATE)
				var stream := wav.instantiate_playback()
				stream.start()
				var frames := stream.mix_audio(AudioServer.get_mix_rate() / RATE, count)
				stream.stop()
				if frames.is_empty():
					return PackedByteArray()
				# A resampler may omit the final few silent support frames.
				var pcm := PackedByteArray()
				pcm.resize(count * 2)
				for i in mini(frames.size(), count):
					pcm.encode_s16(2 * i, roundi(32767. * clampf(frames[i].x, -1., 1.)))
				_consonants[slot] = pcm
			return _consonants[slot]
	return PackedByteArray()


static func render(page: Phrase, take: int) -> PackedByteArray:
	var row: Array = TAKES[page.species][take]
	var slot: int = row[0]
	var samples := consonant(slot)
	var last := (samples.size() >> 1) - 1
	var root: float = ROOTS[slot]
	var frames := roundi(float(row[1]) * .001 * RATE)
	var start: float = row[2]
	var bend: float = row[3]
	var end: float = row[4]
	var pivot := .30 if take in [Phrase.TAP, Phrase.TIP] else .47
	var rise := .14 if take in [Phrase.TAP, Phrase.CURL] else .24
	var release := .46 if take == Phrase.HUM else .61
	var species := page.species
	var aperture := page.aperture
	var pcm := PackedByteArray()
	pcm.resize(2 * frames)
	var phase := 0.
	var cursor := 0.
	var low := 0.
	var band := 0.
	for i in frames:
		var u := float(i) / (frames - 1)
		var t := float(i) / RATE
		var hz := lerpf(start, bend, smoothstep(0., pivot, u))
		hz = lerpf(hz, end, smoothstep(pivot, 1., u))
		hz *= 1. + .012 * sin(38. * t)
		# Move the original lip sound with the throat, then let the vowel
		# finish by itself. The read head never wraps or holds its last frame.
		var lip := 0.
		var at := floori(cursor)
		if at < last:
			lip = lerpf(samples.decode_s16(2 * at), samples.decode_s16(2 * at + 2), cursor - at) / 32768.
		cursor += hz / root
		phase += TAU * hz / RATE
		var tone := cos(phase)
		var second := 2. * tone * tone - 1.
		var third := 2. * tone * second - tone
		var mouth := sin(PI * u)
		var envelope := smoothstep(0., rise, u) * (1. - smoothstep(release, 1., u))
		if take == Phrase.CHUCKLE:
			envelope *= .12 + .88 * smoothstep(0., .22, absf(u - .44))
		elif take == Phrase.CURL:
			envelope *= 1. - .38 * sin(83. * t) * (1. - u)
		var hz_centre := 0.
		var source := 0.
		match species:
			"Bunny":
				# A quick nose puff and a small answering flick of the tongue.
				source = .64 * lip + .146 * tone + .067 * third
				hz_centre = 935. + 540. * mouth
				envelope *= 1. - .53 * (1. - smoothstep(0., .13, absf(u - .57)))
			"Yeti":
				# Broad chest vowel, alternating folds and a gradual lip seal.
				source = .41 * lip + .178 * tone + .084 * second + .035 * cos(.5 * phase)
				hz_centre = 264. + 134. * mouth
				envelope *= smoothstep(0., .37, u) * (.91 + .09 * cos(104. * t))
			"Frog":
				# An inflating throat sac. The pulses accelerate as it closes.
				source = .53 * lip + .121 * tone + .128 * second + .079 * third
				hz_centre = 462. + 388. * mouth
				envelope *= .71 + .29 * cos(TAU * t * (17. + 6. * u))
			"Dino":
				# A compact, grainy onset and a rolling, darker release.
				source = .58 * lip + .146 * tone + .093 * third + .052 * cos(5. * phase)
				hz_centre = 1370. - 760. * u
				envelope *= (1. - .27 * u) * (1. + .19 * cos(phase * .5))
			"Birb":
				# Whistled reed. The beak opens briefly between the two arcs.
				source = .28 * lip + .178 * tone + .046 * second
				hz_centre = 1180. + 671. * mouth
				envelope *= .27 + .73 * smoothstep(0., .11, absf(u - .39))
			"Lumi":
				# Slow, luminous vowel. Two close upper partials beat together.
				source = .38 * lip + .131 * tone + .048 * second + .049 * cos(2.027 * phase)
				hz_centre = 513. + 238. * mouth
				envelope *= smoothstep(0., .42, u)
		# A damped moving formant. Local state and a final zero on both
		# edges keep interrupted conversations independent of the next one.
		var f := 2. * sin(PI * hz_centre * aperture / RATE)
		low += f * band
		band += f * (source - low - .52 * band)
		var sample := (.88 * source + .38 * band) * envelope
		pcm.encode_s16(i * 2, roundi(19660. * tanh(sample / .60)))
	return pcm
