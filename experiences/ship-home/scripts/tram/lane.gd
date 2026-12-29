# SPDX-License-Identifier: GPL-3.0-or-later
extends RefCounted
## A single, continuous line between two holding shells in the current model.
## No distance, fuel or discovery is posted by the cinematic.
const Approach := preload("res://scripts/atlas_approach.gd")
const Region := preload("res://scripts/egregore_regions.gd")
const DURATION := 15.5
const LAUNCH := 3.7
const BRAKE := 10.6
const CLEAR := 41.0
const CHECKS := 64
var source: Vector3
var target: Vector3
var station: bool
var start: Vector3
var finish: Vector3
var _out: Vector3
var _in: Vector3
var _bow: Vector3
var _first: float
var _last: float


# Pick the outbound face of the origin for the establishing shot. The
# player's real holding position can be *behind* the island. Frame both
# islands from above their own tilted horizon, even on a descending line.
static func _bearing(entry: Dictionary, forward: Vector3) -> Vector3:
	var local_up := Basis(Vector3.UP, entry.turn) * Basis(Vector3.FORWARD, entry.tilt) * Vector3.UP
	var elevation := .44 if entry.kind == "island" else .265
	return (forward.slide(local_up).normalized() + local_up * elevation).normalized()


func plan(echoes: Array[Dictionary], bounds: Array[float], from: int, to: int) -> bool:
	if from == to or from < 0 or to < 0 or bounds.size() != echoes.size():
		return false
	for i in [from, to]:
		if i >= echoes.size() or echoes[i].kind not in ["station", "island"]:
			return false
	source = echoes[from].p
	target = echoes[to].p
	station = echoes[to].kind == "station"
	var across := (target - source).slide(Vector3.UP).normalized()
	if across.is_zero_approx():
		return false
	var outward := _bearing(echoes[from], across)
	var inward := _bearing(echoes[to], -across)
	start = source + outward * (bounds[from] + 106.)
	finish = target + inward * (bounds[to] + Approach.STOP)
	var span := start.distance_to(finish)
	_out = start + outward * (span * .34)
	_in = finish + inward * (span * .34)
	# Keep the time spent close to each landmark independent of the
	# length of the fast crossing. Cubic Hermite joins match velocities.
	_first = minf(.145, (bounds[from] * 1.1 + 215.) / span)
	_last = minf(.190, (bounds[to] * 1.4 + 360.) / span)
	# A sideways bow changes neither heading at the terminals. Try both
	# sides of an intervening formation, then pass above it.
	var side := across.cross(Vector3.UP)
	for k: float in [.04, -.05, .106, -.12, .202, -.22, .31, -.32]:
		_bow = side * span * k
		if _clear(echoes, bounds):
			return true
	_bow = Vector3.UP * span * .23
	return _clear(echoes, bounds)


func at(u: float) -> Vector3:
	return start.bezier_interpolate(_out, _in, finish, u) + _bow * (16. * u * u * (1. - u) * (1. - u))


func frame(u: float) -> Transform3D:
	var direction := start.bezier_derivative(_out, _in, finish, u) + _bow * (32. * u * (1. - u) * (1. - 2. * u))
	return Transform3D(Basis.looking_at(direction.normalized()), at(u))


func progress(sec: float) -> float:
	if sec <= LAUNCH:
		return _first * pow(sec / LAUNCH, 2.)
	if sec >= BRAKE:
		return 1. - _last * pow((DURATION - sec) / (DURATION - BRAKE), 2.)
	var t := (sec - LAUNCH) / (BRAKE - LAUNCH)
	var a := _first * 2. * (BRAKE - LAUNCH) / LAUNCH
	var b := _last * 2. * (BRAKE - LAUNCH) / (DURATION - BRAKE)
	return lerpf(_first, 1. - _last, smoothstep(0., 1., t)) + t * (1. - t) * lerpf(a, -b, t)


func _clear(echoes: Array[Dictionary], bounds: Array[float]) -> bool:
	# Bound deviation of the actual curve between samples by max|p''| h²/8.
	# This also protects the camera, the convoy and the full wake at low fps.
	var a := (start - 2. * _out + _in).length()
	var b := (_out - 2. * _in + finish).length()
	var error := (6. * maxf(a, b) + 32. * _bow.length()) / (8. * CHECKS * CHECKS)
	var margin := CLEAR + error
	var previous := start
	for j in range(1, CHECKS + 1):
		var p := at(float(j) / CHECKS)
		if maxf(p.length(), previous.length()) + margin > Region.FLIGHT_RADIUS:
			return false
		for i in bounds.size():
			var centre: Vector3 = echoes[i].p
			var nearest := Geometry3D.get_closest_point_to_segment(centre, previous, p)
			var radius := bounds[i] + margin
			if nearest.distance_squared_to(centre) < radius * radius:
				return false
		previous = p
	return true
