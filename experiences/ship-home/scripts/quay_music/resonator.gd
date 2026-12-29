# SPDX-License-Identifier: GPL-3.0-or-later
extends RefCounted
## One dry mono take. All state, including the turbulence source, belongs to
## this render. On the worker only floats and signed little-endian PCM exist.
const RATE := 16000
const OVERLAP := 2560
const CEILING := .50
var _wave := PackedFloat32Array()
var _frames: int
var _seed: int
var _loop: bool
var seconds: float


func _init(ms: int, seed_value: int, loop := false) -> void:
	_loop = loop
	_seed = seed_value & 0xffffffff
	_frames = roundi(ms * .001 * RATE)
	_wave.resize(_frames + (OVERLAP if loop else 0))
	seconds = float(_wave.size()) / RATE


# An excited mode. The frequency deviation decays independently of the
# amplitude (flexing plates, slack strings, a column of air losing pressure).
func mode(at: float, span: float, hz: float, level: float, decay: float,
		rise := .002, bend := 0., settle := .032, phase := 0.) -> void:
	var start := roundi(at * RATE)
	var n := mini(roundi(span * RATE), _wave.size() - start)
	var steady := _loop and start == 0 and n == _wave.size()
	var attack := maxf(1., rise * RATE)
	var tail := maxf(1., minf(.048 * RATE, .32 * n))
	var step := TAU * hz / RATE
	var shift := TAU * bend / RATE
	var tension := exp(-1. / (RATE * settle))
	var loss := exp(-1. / (RATE * decay))
	for i in n:
		var edge := 1. if steady else smoothstep(0., attack, i) * smoothstep(0., tail, n - 1 - i)
		_wave[start + i] += level * edge * sin(phase)
		phase += step + shift
		shift *= tension
		level *= loss


# Swept band of turbulence through a damped state-variable filter. Moving the
# opening affects bandwidth and colour, with no pitch oscillator in the hiss.
func air(at: float, span: float, low: float, high: float, level: float,
		rise: float, decay: float, damping := .84) -> void:
	var start := roundi(at * RATE)
	var n := mini(roundi(span * RATE), _wave.size() - start)
	if n < 2:
		return
	var g := tan(PI * low / RATE)
	var dg := (tan(PI * high / RATE) - g) / (n - 1)
	var steady := _loop and start == 0 and n == _wave.size()
	var attack := maxf(1., rise * RATE)
	var tail := minf(n * .46, .18 * RATE)
	var loss := exp(-1. / (RATE * decay))
	var a := 0.
	var b := 0.
	var state := _seed
	for i in n:
		state = (state * 1664525 + 1013904223) & 0xffffffff
		var x := state / 2147483648. - 1.
		var band := (a + g * (x - b)) / (1. + g * (g + damping))
		b += 2. * g * band
		a = 2. * band - a
		var edge := 1. if steady else smoothstep(0., attack, i) * smoothstep(0., tail, n - 1 - i)
		_wave[start + i] += level * edge * band
		g += dg
		level *= loss
	_seed = state


# The click of a moving part is shorter than the ring of its housing.
func pin(at: float, hz: float, level: float, span := .070) -> void:
	mode(at, span, hz, level, span * .22, .0009, .11 * hz, .006)
	mode(at, span * .72, hz * 2.34, level * .42, span * .12, .0006)
	air(at, span * .6, 3200., 710., level * 2., .0009, span * .14)


func links(at: float, hz: float, level: float) -> void:
	for i in 4:
		var t := at + float([0., .031, .053, .094][i])
		var f := hz * float([1., 1.39, .95, 1.11][i])
		var a := level * float([.71, 1., .46, .29][i])
		pin(t, f, a, .044)
		mode(t, .14, f * 3.13, a * .41, .034, .001)


# Short early reflections from wood and the opposite wall, in the take
# rather than a new reverb bus. Descending indices keep this feed-forward.
func room(level: float) -> void:
	for i in range(_wave.size() - 1, 0, -1):
		if i >= 379:
			_wave[i] += level * _wave[i - 379]
		if i >= 689:
			_wave[i] -= .58 * level * _wave[i - 689]
		if i >= 1161:
			_wave[i] += .36 * level * _wave[i - 1161]


func pcm(rms: float) -> PackedByteArray:
	# The first frame continues the *end* of the take. Cross back to the
	# head over 160 ms, not two fades to silence at the wrap point.
	if _loop:
		for i in OVERLAP:
			var w := smoothstep(0., OVERLAP - 1., i)
			_wave[i] = lerpf(_wave[i + _frames], _wave[i], w)
	var energy := 0.
	for i in _frames:
		var v := _wave[i]
		if not _loop:
			v *= smoothstep(0., 20., i) * smoothstep(0., 176., _frames - 1 - i)
			_wave[i] = v
		energy += v * v
	var gain := rms / maxf(.000001, sqrt(energy / _frames))
	var out := PackedByteArray()
	out.resize(2 * _frames)
	for i in _frames:
		var value := CEILING * tanh(_wave[i] * gain / CEILING)
		out.encode_s16(2 * i, roundi(value * 32767.))
	return out
