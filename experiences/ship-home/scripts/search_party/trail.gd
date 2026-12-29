# SPDX-License-Identifier: GPL-3.0-or-later
extends RefCounted
## Reuse the territory's surveyed floor samples, including turns and grades.
## This object is disposable on unloading the shore. It owns no simulation.
const MAX_PRINTS := 14
const STANDOFF := 2.7
const MAX_AGE := 150
var _sample_at := -INF
var _wash_age := MAX_AGE
var path := PackedVector3Array()
var prints: Array[Dictionary] = []
var person := Vector3.INF
var bower := Vector3.INF
var spring := Vector3.INF

# Breadth first from the spring, so even a small habitat or a fork cannot
# leave the trail on the wrong side of a gap. Require a way back.
func build(points: PackedVector3Array, links: Array, source: int, water: int) -> bool:
	_sample_at = -INF
	path.clear()
	prints.clear()
	person = Vector3.INF
	bower = Vector3.INF
	spring = Vector3.INF
	if links.size() != points.size() or water < 0 or water >= points.size(): return false
	var queue: Array[int] = [water]
	var parent := {water:-1}
	var cursor := 0
	while cursor < queue.size() and not parent.has(source):
		var i := queue[cursor]
		cursor += 1
		var neighbours: Array = links[i].keys()
		neighbours.sort()
		for j: int in neighbours:
			if parent.has(j) or j < 0 or j >= points.size() or not links[j].has(i): continue
			var span: PackedVector3Array = links[j][i]
			if span.size() < 2 or span[0] != points[j] or span[-1] != points[i]: continue
			var back: PackedVector3Array = links[i][j]
			if not _sound(span) or back.size() != span.size() or back[0] != points[i] or back[-1] != points[j]: continue
			parent[j] = i
			queue.append(j)
	if not parent.has(source) or water == source: return false
	var at := source
	var metres := PackedFloat32Array([0.0])
	path.append(points[at])
	while at != water:
		var toward: int = parent[at]
		var line: PackedVector3Array = links[at][toward]
		for k in range(1, line.size()):
			metres.append(metres[-1] + line[k].distance_to(line[k - 1]))
			path.append(line[k])
		at = toward
	bower = path[0]
	spring = path[-1]
	# Stand on the final approach, clear of the pool and drinking animals.
	var end := maxf(metres[-1] * .60, metres[-1] - STANDOFF)
	person = _point(metres, end)
	var count := clampi(floori(end / 3.0), 1, MAX_PRINTS)
	for i in count:
		var d := end * (i + .5) / count
		var p := _point(metres, d)
		var heading := p.direction_to(_point(metres, minf(d + .45, end)))
		prints.append({"point":p, "direction":heading, "before":ceili((end - d) / 1.55) + 4})
	return true

static func _sound(span: PackedVector3Array) -> bool:
	for i in span.size():
		if not span[i].is_finite(): return false
		if i > 0 and (span[i] - span[i - 1]).slide(Vector3.UP).is_zero_approx(): return false
	return true

func _point(metres: PackedFloat32Array, d: float) -> Vector3:
	var i := clampi(metres.bsearch(d), 1, path.size() - 1)
	return path[i - 1].lerp(path[i], inverse_lerp(metres[i - 1], metres[i], d))

# Find the next visible section from the player's actual location, including
# a player cutting in halfway. Never change the walker or ship destination.
func toward(at: Vector3, reverse := false) -> Vector3:
	if path.is_empty() or not at.is_finite(): return Vector3.INF
	var end := bower if reverse else person
	if at.distance_to(end) < 5.0: return end
	var nearest := 0
	for i in range(1, path.size()):
		if at.distance_squared_to(path[i]) < at.distance_squared_to(path[nearest]): nearest = i
	if at.distance_to(path[nearest]) > 6.: return path[nearest]
	var step := -1 if reverse else 1
	for i in range(nearest, -1 if reverse else path.size(), step):
		if not reverse and path[i].distance_to(spring) < STANDOFF: return person
		if at.distance_to(path[i]) >= 5.: return path[i]
	return end

# One read-only sample of the existing front per second for the entire set
# of tracks. Work stays bounded across a long absence. Drying does not
# uncover a print once the rain has washed it out.
func readable(weather, sky: float, age: float, life: float) -> bool:
	if not is_finite(age) or not is_finite(sky) or age < 0 or age >= life: return false
	if weather.dry: return true
	var at := floorf(sky)
	if _sample_at != at:
		_sample_at = at
		_wash_age = MAX_AGE
		var wet := 0.
		for i in range(1, MAX_AGE + 1):
			wet += weather.shower_at(weather.cloud_at(at - i))
			if wet >= 12.:
				_wash_age = i
				break
	return age < _wash_age

static func bearing(direction: Vector3) -> int:
	# Island axes. Zero along -Z, 90 towards +X regardless of landing yaw.
	return posmod(roundi(rad_to_deg(atan2(direction.x, -direction.z))), 360)
