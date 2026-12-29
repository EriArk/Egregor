# SPDX-License-Identifier: GPL-3.0-or-later
extends RefCounted
## A short file of animals picks its way around a feeding pocket. A turn
## reaches the follower after the leader. Only moving feet approaching
## the water can start a dive, never a photograph or a passing camera.
const Banks := preload("banks.gd")
const MAX_MEMBERS := 5
# Minimum and maximum group, swimming pace, stroke rate, scale.
const SPECIES := {
	"orchard":[3,5,.78,2.32,.92],
	"autumn":[3,4,.72,2.04,1.],
	"reed":[4,5,.84,2.47,1.],
	"fen":[3,4,.66,1.94,1.05],
	"prism":[3,4,.62,1.24,.99],
	"ember":[2,3,.53,1.13,1.08],
	"steppe":[2,3,.42,.82,1.04],
}
const ALERT_TIME := 3.4
const DIVE := .236

class Member:
	var scale: float
	var hue: float
	var offset: float
	var phase: float
	var pose: Transform3D
	var skin: Color
	var wake: Color
	var speed: float

var pool: Banks.Pool
var members: Array[Member] = []
var startled := -INF
var _close := false
var _threshold: float
var _flight := Vector3.ZERO
var _phase: float
var _dives := 0
var _pace: float
var _frequency: float
var _side: Vector3
var _bask: bool
var _major: float
var _minor: float

func _init(site: Banks.Pool, biome: String) -> void:
	pool = site
	var rng := RandomNumberGenerator.new()
	rng.seed = pool.seed_id
	var species: Array = SPECIES[biome]
	_phase = rng.randf_range(.0,TAU)
	_pace = species[2]*rng.randf_range(.89,1.09)
	_frequency = species[3]
	_bask = biome=="steppe"
	_major = rng.randf_range(1.18,1.35)
	_minor = rng.randf_range(.92,1.06)
	_side = Vector3.UP.cross(pool.out)*(1. if rng.randf()>.5 else -1.)
	_threshold = maxf(5.15,pool.stand.distance_to(pool.centre)+.46)
	var count := rng.randi_range(species[0],species[1])
	var gap := rng.randf_range(1.06,1.17) if count==5 else rng.randf_range(1.14,1.47)
	for j in count:
		var fish := Member.new()
		fish.scale = species[4]*(1. if j==0 else rng.randf_range(.72,.96))
		fish.hue = rng.randf()
		fish.offset = gap*j+rng.randf_range(-.047,.047)
		fish.phase = rng.randf_range(.0,TAU)
		members.append(fish)

# Hysteresis lets a group surface and feed while the pilot stands still.
# An approach from the opposite bank produces the opposite escape vector.
func approach(t: float, feet: Vector3) -> void:
	if not feet.is_finite():
		_close = false
		return
	var d := pool.centre-feet
	if d.length_squared() > (_threshold+1.3)*(_threshold+1.3):
		_close = false
	elif not _close and d.length_squared() < _threshold*_threshold:
		_close = true
		if t-startled > ALERT_TIME:
			if is_finite(startled):
				_dives += 1
			startled = t
			_flight = Vector3(d.x,0.,d.z).normalized()

# The same smooth impulse controls forward distance, beat, dive and
# wake. Parameterising distance keeps swimming stable at a low frame rate.
func pose(t: float, rain: float, awake: float) -> void:
	var phase := t*_pace+_phase
	var drift := pool.out*(.046*sin(.79*phase)-.065*awake)
	var major := _major+.038*sin(phase*.68)
	var minor := _minor+.046*cos(phase*.84)
	var bend := _side*(.14*sin(.48*phase)) + pool.out
	var age := t-startled if is_finite(startled) else -1.
	for j in members.size():
		var fish := members[j]
		var delay := age-.043*j
		var surge := smoothstep(.0,1.28,delay)
		var dive := smoothstep(.0,.51,delay)*(1.-smoothstep(.81,2.7,delay))
		var shift := smoothstep(.0,.73,delay)*(1.-smoothstep(1.14,3.03,delay))
		var sprint := clampf(delay/1.28,.0,1.)
		var speed := _pace+1.08*6.*sprint*(1.-sprint)/1.28
		var course := phase+1.08*(_dives+surge)-fish.offset
		var u := course+.054*sin(2.*course+_phase)
		var along := _side*(major+.05*cos(fish.phase))
		var across := bend*(minor+.041*sin(fish.phase))
		var arm := along*cos(u)+across*sin(u)
		var turn := -along*sin(u)+across*cos(u)
		# Match the facing to the accelerating path, including the brief
		# push toward clear water and the slower return after the dive.
		var push := clampf(delay/.73,.0,1.)
		var back := clampf((delay-1.14)/1.89,.0,1.)
		var escape := _flight*.24
		var v := turn*speed*(1.+.108*cos(2.*course+_phase)) \
				+escape*6.*(push*(1.-push)/.73-back*(1.-back)/1.89)
		var frame := Basis.looking_at(v,Vector3.UP)
		var roll := clampf(-frame.x.dot(arm)/turn.length_squared(),-1.8,1.8)
		fish.speed = v.length()
		fish.pose = Transform3D(frame.scaled(Vector3.ONE*fish.scale),pool.centre+arm+drift+escape*shift)
		# Small animals beat faster. A stroke travels down the spine and
		# quickens as the following fish accelerates out of a turn.
		var stroke := (t+.82*(_dives+surge))*_frequency/sqrt(fish.scale)+fish.phase/TAU
		stroke += .057*sin(2.*u+fish.phase)
		var rest := .5+.5*cos(.98*t+fish.phase)
		var depth := .018+.043*rest*rest+.018*rain
		if _bask:
			depth = .007+.016*rest
		var sink := lerpf(depth,DIVE,dive)
		var bank := .5+.25*roll
		fish.skin = Color(fposmod(stroke,1.),sink/DIVE,bank,fish.hue)
		fish.wake = Color(clampf(fish.speed*.65,.0,1.),sink/DIVE,bank,fposmod(t*.84+fish.hue,1.))
