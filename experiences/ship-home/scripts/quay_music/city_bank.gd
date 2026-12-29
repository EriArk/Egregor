# SPDX-License-Identifier: GPL-3.0-or-later
extends "bank.gd"
## Lowest priority extension of the quay bank. Borrow its one worker slot
## only when the regular queue has drained. No city requests at bind time.
const LENGTH := {
	"tug0":1013, "tug1":1087, "rollers0":761, "rollers1":811, "shoe":207,
	"crossbeam":1259, "aero0":1549, "aero1":1703, "race":1511
}


static func dry(key: String) -> PackedByteArray:
	if not LENGTH.has(key):
		return PackedByteArray()
	var s := Take.new(LENGTH[key], key.hash(), key != "shoe")
	var period := float(LENGTH[key]) * .001
	var t := s.seconds
	# Whole cycles under the overlap. The two lanes have slightly different
	# windings and independently filtered turbulence, even on parallel lifts.
	match key:
		"tug0", "tug1":
			var turns := roundf(period * (121. if key == "tug0" else 116.))
			s.mode(0., t, turns / period, .138, 40.)
			s.mode(0., t, (2. * turns + 3.) / period, .083, 38.)
			s.air(0., t, 257., 224., 1.05, .02, 34., .63)
			s.air(0., t, 963., 1078., .29, .02, 39., 1.17)
		"rollers0", "rollers1":
			# The pallet rubs a rubber bed through a thin steel skin.
			s.air(0., t, 176., 149., 1.19, .02, 29., .39)
			s.air(0., t, 695., 560., .53, .02, 31., .65)
			s.air(0., t, 2280., 1990., .16, .02, 33.)
			s.room(.17)
		"shoe":
			# Single damped seating of the lower shoe, never a loop.
			s.air(0., .121, 483., 83., 1.75, .003, .032)
			s.mode(0., .198, 129., .43, .048, .002, 25., .017)
			s.mode(.008, .14, 321., .21, .039, .001)
			s.air(.017, .061, 1360., 735., .47, .004, .02)
			s.room(.18)
		"crossbeam":
			# Tension in the runner and two broad, damped web resonances.
			s.mode(0., t, 112. / period, .14, 37.)
			s.air(0., t, 161., 188., 1.08, .02, 43., .38)
			s.air(0., t, 447., 421., .38, .02, 44., .29)
			s.air(0., t, 1750., 2010., .19, .02, 47., .89)
			s.room(.23)
		"aero0", "aero1":
			# No recorded blade beat. The real blade angle shapes the send.
			s.air(0., t, 112., 135., 1.4, .02, 46., .71)
			s.air(0., t, 351., 309., .62, .02, 42., .87)
			s.air(0., t, 902., 1042., .2, .02, 44.)
		"race":
			s.mode(0., t, 212. / period, .08, 44.)
			s.air(0., t, 215., 176., .9, .02, 42., .49)
			s.air(0., t, 572., 733., .45, .02, 41., .74)
			s.air(0., t, 2520., 2190., .26, .02, 35., 1.27)
	return s.pcm(.096 if key == "shoe" else .078)


static func stream_for(key: String, pcm: PackedByteArray) -> AudioStreamWAV:
	if not LENGTH.has(key) or pcm.size() != 2 * roundi(float(LENGTH[key]) * .001 * Take.RATE):
		return null
	var wav := AudioStreamWAV.new()
	wav.format = AudioStreamWAV.FORMAT_16_BITS
	wav.mix_rate = Take.RATE
	wav.stereo = false
	wav.data = pcm
	if key != "shoe":
		wav.loop_end = pcm.size() >> 1
		wav.loop_mode = AudioStreamWAV.LOOP_FORWARD
	return wav


static func _print_take(key: String, result: Array) -> void:
	result[0] = dry(key)


func warm_city(key: String) -> void:
	if _failed or waiting() or clips.has(key) or not LENGTH.has(key):
		return
	_active = [key]
	_result = [null]
	_task = WorkerThreadPool.add_task(_print_take.bind(key, _result), false, "Nearshore machinery")
	if _task < 0:
		_active = []
		_result = []


func poll() -> void:
	if _active.is_empty() or not LENGTH.has(_active[0]):
		super.poll()
		return
	if not WorkerThreadPool.is_task_completed(_task):
		return
	WorkerThreadPool.wait_for_task_completion(_task)
	_task = -1
	var key: String = _active[0]
	var pcm: PackedByteArray = _result[0]
	var wav := stream_for(key, pcm)
	if wav:
		clips[key] = wav
		bytes += pcm.size()
	_active = []
	_result = []
