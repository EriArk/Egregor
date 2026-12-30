# SPDX-License-Identifier: GPL-3.0-or-later
extends RefCounted
## Nox's two takes. The window is on the left, Ors is on the right.
## No bus effects. The sound, the two needles and the comparison share one print.
const Punch = preload("../ticket_punch.gd")
const RATE := 22050
const FRAMES := 79380 # 3.6 seconds at the original archive rate.
const BLOCK := 147 # 150 meter readings per second.
const PEAK := 26028. # -2 dBFS in signed PCM16.

class Master:
	var mixer: int
	var sound := AudioStreamWAV.new()
	var envelope := PackedVector2Array()
	var offsets := PackedInt32Array()


static var _last: Master
var stream: AudioStreamWAV
var duration := 0.
var control_ms := 0
var lead_ms := 0
var _levels := PackedVector2Array()


func build() -> bool:
	if not _last or _last.mixer != roundi(AudioServer.get_mix_rate()):
		var cut := Punch.cut()
		var dry := _mechanism(cut)
		if dry.is_empty():
			return false
		var tape := Master.new()
		tape.mixer = cut.mix_rate
		tape.sound.format = AudioStreamWAV.FORMAT_16_BITS
		tape.sound.mix_rate = RATE
		tape.sound.stereo = true
		tape.sound.data = _dub(dry)
		if not _read(tape):
			return false
		_last = tape
	stream = _last.sound
	duration = stream.get_length()
	control_ms = _last.offsets[0]
	lead_ms = _last.offsets[1]
	_levels = _last.envelope
	return true


func meters(seconds: float) -> Vector2:
	if not is_finite(seconds) or seconds < 0. or seconds >= duration:
		return Vector2.ZERO
	return _levels[mini(floori(seconds * RATE / BLOCK), _levels.size()-1)]


# Return from the device mixer to the archive bandwidth. Ride the gain down
# between the die and the spring so the catch never masks the first strike.
static func _mechanism(cut: AudioStreamWAV) -> PackedFloat32Array:
	var dry := PackedFloat32Array()
	if not cut or cut.stereo or cut.format != AudioStreamWAV.FORMAT_16_BITS or cut.mix_rate <= 0:
		return dry
	var pcm := cut.data
	var frames := pcm.size() >> 1
	if absf(float(frames)/cut.mix_rate - .325) > .002:
		return dry
	var step := float(cut.mix_rate) / RATE
	dry.resize(roundi(frames / step))
	var die := 0.
	var spring := 0.
	var split := roundi(.19 * RATE)
	for i in dry.size():
		var at := i * step
		var k := int(at)
		var a := pcm.decode_s16(2*k)
		var b := pcm.decode_s16(2*mini(k+1,frames-1))
		var value := lerpf(a,b,at-k)
		dry[i] = value
		if i < split:
			die = maxf(die,absf(value))
		else:
			spring = maxf(spring,absf(value))
	if die == 0. or spring == 0.:
		return PackedFloat32Array()
	var strike_gain := PEAK / die
	var return_gain := minf(strike_gain,.67 * PEAK / spring)
	for i in dry.size():
		dry[i] *= lerpf(strike_gain,return_gain,smoothstep(.17*RATE,.21*RATE,i))
	return dry


static func _dub(dry: PackedFloat32Array) -> PackedByteArray:
	var pcm := PackedByteArray()
	pcm.resize(FRAMES*4)
	pcm.fill(0)
	var check_at := roundi(.38 * RATE)
	var window := roundi(1.92 * RATE)
	var cabin := window + roundi(.46 * RATE)
	for i in dry.size():
		var sample := roundi(dry[i])
		pcm.encode_s16(4*(check_at+i),sample)
		pcm.encode_s16(4*(check_at+i)+2,sample)
		pcm.encode_s16(4*(cabin+i)+2,sample)
	_window(pcm,window,dry)
	return pcm


static func _delay(size: int) -> PackedFloat32Array:
	var line := PackedFloat32Array()
	line.resize(size)
	line.fill(0.)
	return line


# Four paths through a high room, about 12, 17, 23 and 30 metres longer
# than the first arrival. Only the reflected field runs at half rate.
static func _window(pcm: PackedByteArray, start: int, dry: PackedFloat32Array) -> void:
	var a := _delay(379)
	var b := _delay(557)
	var c := _delay(751)
	var d := _delay(953)
	var room := _delay(roundi(.68*RATE)+1)
	var fade := room.size()-1
	var x := 0.
	var y := 0.
	var z := 0.
	var w := 0.
	var peak := 0.
	for i in room.size():
		var j := i*2
		var send := 0.
		if j > 0 and j+1 < dry.size():
			send = (dry[j-1]+2.*dry[j]+dry[j+1])*.25 * smoothstep(.112*RATE,.13*RATE,j)
		var ia := i % a.size()
		var ib := i % b.size()
		var ic := i % c.size()
		var id := i % d.size()
		# Each surface absorbs a little more treble on every pass.
		x += .79*(a[ia]-x)
		y += .75*(b[ib]-y)
		z += .69*(c[ic]-z)
		w += .64*(d[id]-w)
		# Hadamard diffusion. The factors include the matrix's 1/2 gain.
		a[ia] = send     + .439*(x+y+z+w)
		b[ib] = send*.92 + .413*(x-y+z-w)
		c[ic] = send*.76 + .386*(x+y-z-w)
		d[id] = send*.68 + .360*(x-y-z+w)
		var reflected := (x+.88*y+.72*z+.61*w) * (1.-smoothstep(fade-1200,fade,i))
		room[i] = reflected
		peak = maxf(peak,absf(reflected))
	var gain := .24 * PEAK / maxf(1.,peak)
	for i in room.size()-1:
		var j := i*2
		var even := gain * room[i]
		var odd := gain * .5 * (room[i]+room[i+1])
		if j < dry.size():
			even += .82 * dry[j]
		if j+1 < dry.size():
			odd += .82 * dry[j+1]
		pcm.encode_s16(4*(start+j),roundi(even))
		pcm.encode_s16(4*(start+j+1),roundi(odd))


# Read the finished interleaved PCM without cue positions. Only the needles
# use a block envelope and release. Timing uses the actual peak frame.
static func _read(tape: Master) -> bool:
	var pcm := tape.sound.data
	var half := pcm.size() >> 3
	var level := Vector2.ZERO
	for take in 2:
		var high_l := 0
		var high_r := 0
		var at_l := -1
		var at_r := -1
		var end := (take+1)*half
		for first in range(take*half,end,BLOCK):
			var peak_l := 0
			var peak_r := 0
			for frame in range(first,mini(first+BLOCK,end)):
				var l := absi(pcm.decode_s16(4*frame))
				var r := absi(pcm.decode_s16(4*frame+2))
				if l > peak_l:
					peak_l = l
					if l > high_l:
						high_l = l
						at_l = frame
				if r > peak_r:
					peak_r = r
					if r > high_r:
						high_r = r
						at_r = frame
			level.x = maxf(peak_l/32768.,level.x*.925-.001)
			level.y = maxf(peak_r/32768.,level.y*.925-.001)
			tape.envelope.append(level)
		if at_l < 0 or at_r < 0:
			return false
		tape.offsets.append(roundi(1000.*(at_r-at_l)/tape.sound.mix_rate))
	return true
