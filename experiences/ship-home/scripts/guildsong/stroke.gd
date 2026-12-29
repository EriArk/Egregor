# SPDX-License-Identifier: GPL-3.0-or-later
extends RefCounted
## A read-only follower of one 4 s work cycle. Joining, pausing, reversing
## or skipping ahead cannot play a back catalogue of missed contacts.
const SEATS := [Vector3(-4.,0.,.10), Vector3(0.,0.,-3.35), Vector3(4.,0.,.10)]
const ANGLES := [PI*.5, 0., -PI*.5]
const MACHINE := [Vector3(1.19,1.23,-.61), Vector3(1.20,1.49,-.05), Vector3(1.08,1.22,-.035)]
const HAND := [Vector3(-.63,.86,-.25), Vector3(-.821,.889,-.344), Vector3(-.855,.844,-.37)]
const ROTOR := ["oven", "wheel", "water"]
# Chartroom's inclined drawing plane, relative to the centre of the plotter.
const PAPER_UP := Vector3(0.,.8660254,-.5)
const MAX_STEP := .25
# Host samples are float32. A sample exactly on a mark must count on
# approach, but not when joining at that same position.
const EPS := .0000001
# The two palms press .24 s apart. The recording leads the first palm by
# .08 s and contains both weighted strikes. The stamp releases at .96.
const MARKS := [
	[[.20, "dough", .299], [.474, "rack", .124], [.70, "dough", .267]],
	[[.06, "point", .173], [.88, "seal", .249]],
	[[.065, "seed", .146], [.18, "primer", .195], [.26, "mist", .149],
			[.542, "glass", .167], [.658, "leaf", .128], [.91, "slide", .144]],
]

var slot: int
var frame: Transform3D
var motor: Vector3
var hand: Vector3
var counter: Vector3
var phase := 0
var staffed := false
var working := false
var moving := false
var at := -1.
var speed := 0.
var marks := 0
var _fired := 0
var _still := 0.


func _init(index: int) -> void:
	slot = index
	frame = Transform3D(Basis(Vector3.UP, ANGLES[slot]), SEATS[slot])
	motor = frame * MACHINE[slot]
	hand = frame * HAND[slot]
	counter = frame * Vector3(0.,.86,.19)


func reset() -> void:
	at = -1.
	speed = 0.
	marks = 0
	moving = false
	_fired = 0
	_still = 0.


func follow(dt: float, state: int, work: float, present: bool) -> void:
	phase = state
	staffed = present
	working = phase == 3 and staffed and is_finite(work) and work >= 0. and work <= 1.
	if not working:
		reset()
		return
	marks = 0
	if at < 0. or dt <= 0. or dt > MAX_STEP or not is_finite(dt):
		reset()
		at = work
		return
	var wrapped := at > .79 and work < .21
	var delta := work-at + (1. if wrapped else 0.)
	# Allow sampling jitter, but never catch up two contacts in one tick.
	# The nearest pair (primer, mist) is .08 turns apart.
	if delta > .016+minf(MAX_STEP*.25,dt*.49) or delta < -.016:
		reset()
		at = work
		return
	# Hold the high-water mark through a small backward correction.
	if delta <= .000001:
		_still += dt
		if _still > .115:
			speed = 0.
			moving = false
		return
	moving = true
	_still = 0.
	var rate := clampf(4.*delta/dt, .42, 1.42)
	speed = lerpf(speed, rate, 1.-exp(-dt*9.)) if speed > .0 else rate
	var before := _fired
	if wrapped:
		_fired = 0
	for i in MARKS[slot].size():
		var offset: float = MARKS[slot][i][0]
		var mask: int = 1 << i
		if wrapped and offset > at+EPS and (before & mask) == 0:
			marks |= mask
		if (_fired & mask) == 0 and (at+EPS < offset or wrapped) and work+EPS >= offset:
			marks |= mask
			_fired |= mask
	at = work


func pressure() -> float:
	if not moving:
		return 0.
	match slot:
		0: return .83+.17*cos(TAU*(at-.37))
		1: return .68+.32*sin(PI*at)
		_: return .42+.58*smoothstep(.18,.32,at)*(1.-smoothstep(.53,.78,at))


func pen() -> float:
	if slot != 1 or not moving:
		return 0.
	return smoothstep(.06,.097,at)*(1.-smoothstep(.76,.811,at))


func point(key: String) -> Vector3:
	match key:
		"dough", "seed", "point": return hand
		"seal": return frame * (MACHINE[1]-Vector3.RIGHT*.524-PAPER_UP*.411)
		"rack": return frame * Vector3(1.16,.94,-.16)
		"primer": return frame * Vector3(-.405,.856,-.38)
		"leaf": return motor + Vector3.UP*.28
		_: return motor
