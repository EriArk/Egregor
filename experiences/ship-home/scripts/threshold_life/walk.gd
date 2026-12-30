# SPDX-License-Identifier: GPL-3.0-or-later
extends RefCounted
## A timetable compiled once from walkable polylines. Sample by distance,
## including slopes. Do not navigate by aiming at the final door each frame.
const EASE := .24
const Gate = preload("../arrival_art/gate.gd")
const FALL := Gate.FALL_SECONDS
const RISE := 1.25
const CUSHION := .4525
const AISLE := .651
var steps: Array[Dictionary] = []
var length := 0.
var start := 0.
var speed := 1.
var repeat := true
var valid := true
var end := Vector3.ZERO

# Reused output in shore metres. An off-screen route owns no scene objects.
var p := Vector3.ZERO
var target := Vector3.ZERO
var place := ""
var action := ""
var age := 0.
var left := 0.
var stride := 0.
var travel := 0.
var seat := 0.
var backrest := false
var segment := -1

# The schedule stops in the aisle. The pose and the occupied space travel
# together from that mark onto the cushion and back, in shore coordinates.
func anchor() -> Vector3:
	if action != "meal" or seat <= 0.:
		return p
	return p + p.direction_to(target) * seat * (-AISLE if backrest else AISLE)

func stay(stop: String, at: Vector3, look: Vector3, what: String, seconds: float, backed := false) -> void:
	if not steps.is_empty() and not end.is_equal_approx(at):
		valid = false
	steps.append({"begin":length, "duration":seconds, "place":stop, "at":at, "look":look, "action":what})
	if backed:
		steps[-1].backrest = true
	length += seconds
	end = at

func drop(release: Vector3, mat: Vector3) -> void:
	steps.append({"begin":length, "duration":FALL, "place":"portal", "at":release, "look":mat, "action":"fall"})
	length += FALL
	end = mat

func walk(stop: String, route: PackedVector3Array, pace := 0.) -> void:
	if route.is_empty() or (not steps.is_empty() and not end.is_equal_approx(route[0])):
		valid = false
		return
	var points := PackedVector3Array([route[0]])
	var distances := PackedFloat32Array([0.])
	var total := 0.
	for i in range(1, route.size()):
		var d := points[-1].distance_to(route[i])
		if d < .0001:
			continue
		total += d
		points.append(route[i])
		distances.append(total)
	end = route[-1]
	if total < .0001:
		return
	var rate := pace if pace > 0. else speed
	var ease := minf(EASE, total / rate)
	var duration := total / rate + ease
	steps.append({"begin":length, "duration":duration, "place":stop, "action":"walk",
			"points":points, "distances":distances, "speed":rate, "ease":ease})
	length += duration

func ready() -> bool:
	return valid and length > 0. and (not repeat or end.is_equal_approx(steps[0].at))

func sample(clock: float, reduced := false) -> void:
	var t := fposmod(clock - start, length) if repeat else clampf(clock - start, 0., length)
	# Usually the previous step is still current. Re-index after a time
	# skip or a reload without walking the elapsed ticks.
	if segment < 0 or t < steps[segment].begin or t >= steps[segment].begin + steps[segment].duration:
		segment = steps.size() - 1
		while segment > 0 and t < steps[segment].begin:
			segment -= 1
	var step: Dictionary = steps[segment]
	age = t - step.begin
	left = maxf(0., step.duration - age)
	place = step.place
	action = step.action
	stride = 0.
	travel = 0.
	seat = 0.
	backrest = false
	if action == "walk":
		_follow(step)
		return
	p = step.at
	target = step.look
	if action == "fall":
		var u := age / FALL
		p = p.lerp(target, u)
		p.y = lerpf(step.at.y, target.y, u * u)
		target = p + Vector3.BACK
		if reduced:
			p = step.look
			target = p + Vector3.BACK
	elif action == "meal":
		backrest = step.get("backrest",false)
		seat = smoothstep(.0, RISE, minf(age, left))

func _follow(step: Dictionary) -> void:
	var path: PackedVector3Array = step.points
	var distances: PackedFloat32Array = step.distances
	var rate: float = step.speed
	var ease: float = step.ease
	var d := (age - .5 * ease) * rate
	if age < ease:
		d = .5 * rate * age * age / ease
	elif left < ease:
		d = distances[-1] - .5 * rate * left * left / ease
	travel = d
	stride = rate * minf(1., minf(age, left) / ease)
	var i := clampi(distances.bsearch(d), 1, path.size() - 1)
	var w := clampf((d - distances[i - 1]) / (distances[i] - distances[i - 1]), 0., 1.)
	p = path[i - 1].lerp(path[i], w)
	# Look around the next corner before taking it. Feet stay on the ramp.
	var ray := (path[i] - path[i - 1]).normalized()
	if i + 1 < path.size():
		var turn := (path[i + 1] - path[i]).normalized()
		ray = ray.lerp(turn, .48 * (1. - smoothstep(.0, .43, distances[i] - d)))
	target = p + ray
