# SPDX-License-Identifier: GPL-3.0-or-later
extends RefCounted
## A closed service in the coordinate system of the six possible echoes.
## Lane knows the through route. A local arc joins its two holding points
## even when the only other stop is the one the coach just came from.
const Lane := preload("res://scripts/tram/lane.gd")
const Seed := preload("res://scripts/region_generator.gd")
const END_PAUSE := 1.75


class Leg:
	var lane := Lane.new()
	var stop: int
	var start: float
	var duration: float
	var arrival: Transform3D
	var departure: Transform3D
	var up: Vector3
	var bearing: Vector3
	var turn: float
	var inner: float
	var outer: float

	func connect_stop(echoes: Array[Dictionary], bounds: Array[float], next: Lane) -> bool:
		var entry := echoes[stop]
		arrival = lane.frame(1.)
		departure = next.frame(0.)
		var a := arrival.origin - lane.target
		var b := departure.origin - lane.target
		inner = a.length()
		outer = b.length()
		# Lane's inbound and outbound bearings share an elevation above
		# the tilted horizon. The entire transfer fits in this annulus.
		var cap := maxf(inner, outer) + Lane.CLEAR
		if minf(inner, outer) < bounds[stop] + Lane.CLEAR \
				or lane.target.length() + cap > Lane.Region.FLIGHT_RADIUS:
			return false
		for i in echoes.size():
			if i != stop and lane.target.distance_to(echoes[i].p) < bounds[i] + cap:
				return false
		up = Basis(Vector3.UP, entry.turn) * Basis(Vector3.FORWARD, entry.tilt) * Vector3.UP
		bearing = a.normalized()
		turn = a.slide(up).signed_angle_to(b.slide(up), up)
		if absf(turn) < .0001:
			turn += TAU if stop % 2 == 0 else -TAU
		elif absf(turn) < 1.24:
			turn -= signf(turn) * TAU
		# The observation deck faces the coast on the long turn. Leave
		# time at each end to swing the pilot bubble through a quarter turn.
		duration = Lane.DURATION + clampf(6.3 + absf(turn) * outer / 205., 10.4, 31.2)
		return true

	func around(sec: float) -> Transform3D:
		var end := duration - Lane.DURATION
		var u := smoothstep(END_PAUSE, end - END_PAUSE, sec)
		var ray := bearing.rotated(up, turn * u)
		var r := lerpf(inner, outer, u)
		var tangent := up.cross(ray) * (turn * r) + ray * (outer - inner)
		var horizon := Basis.looking_at(tangent.normalized(), up)
		var bank := -.169 * signf(turn) * sin(u * PI)
		horizon = horizon * Basis(Vector3.FORWARD, bank)
		var heading := arrival.basis.slerp(horizon, smoothstep(.24, 3.37, sec))
		heading = departure.basis.slerp(heading, smoothstep(.24, 3.37, end - sec))
		var p := lane.target + ray * r
		if u == 0.:
			p = arrival.origin
		elif u == 1.:
			p = departure.origin
		return Transform3D(heading, p)


var stops: Array[int] = []
var legs: Array[Leg] = []
var period := 0.
var phase := 0.
var from_slot := -1
var to_slot := -1
var orbiting := false
var drive := 0.


func plan(echoes: Array[Dictionary], bounds: Array[float], slots: Array[int]) -> bool:
	if not legs.is_empty() or slots.size() < 2 or slots.size() > echoes.size() \
			or bounds.size() != echoes.size():
		return false
	# The caller supplies operational slots, including settlements made
	# in play. Never infer a new destination from the region seed.
	for i in slots:
		if i < 0 or i >= echoes.size() or i in stops or echoes[i].kind not in ["station", "island"]:
			return false
		stops.append(i)
	stops.sort()
	for i in stops.size():
		var leg := Leg.new()
		leg.stop = stops[(i + 1) % stops.size()]
		if not leg.lane.plan(echoes, bounds, stops[i], leg.stop):
			return false
		legs.append(leg)
	for i in legs.size():
		var leg := legs[i]
		if not leg.connect_stop(echoes, bounds, legs[(i + 1) % legs.size()].lane):
			return false
		leg.start = period
		period += leg.duration
	phase = period * Seed.sample(echoes[stops[0]].key + "/observation/phase")
	return true


## Absolute seconds. Seeking after a landing, pausing or resuming needs
## no catch-up steps and never advances the campaign or the global RNG.
func frame(now: float) -> Transform3D:
	var t := fposmod(now + phase, period)
	var index := 0
	while index + 1 < legs.size() and t >= legs[index + 1].start:
		index += 1
	var leg := legs[index]
	t -= leg.start
	from_slot = stops[index]
	to_slot = leg.stop
	orbiting = t >= Lane.DURATION
	if orbiting:
		var here := t - Lane.DURATION
		var left := leg.duration - t
		drive = .58 * smoothstep(.69, 4.3, minf(here, left))
		return leg.around(here)
	var u := leg.lane.progress(t)
	drive = smoothstep(.0, Lane.LAUNCH, t) * (1. - smoothstep(Lane.BRAKE, Lane.DURATION, t))
	var pose := leg.lane.frame(u)
	var bend := leg.lane.frame(minf(1., u + .04)).basis.z
	var roll := clampf(pose.basis.z.cross(bend).y * 1.73, -.21, .21)
	pose.basis = pose.basis * Basis(Vector3.FORWARD, roll * drive)
	return pose
