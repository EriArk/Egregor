# SPDX-License-Identifier: GPL-3.0-or-later
extends RefCounted
## Keep the lift exit and the quay lane. Between them, pull out unnecessary
## corners only after rechecking the entire replacement against the island.
const Sweep := preload("../ground/trail_sweep.gd")
const LIMIT := 12
# The 112 radial strips converge to less than a metre here. Avoid drawing
# a new long diagonal through their narrowest collision triangles.
const FAN := 15.5

var path: Array[PackedVector3Array] = []
var attempts := 0
var _sweep: Sweep
var _at := 0
var _checked_fan := false
var _to := 0
var _chunks := 0
var _next := 0
var _shortcut := PackedVector3Array()

static func _xz(p: Vector3) -> Vector2:
	return Vector2(p.x, p.z)

func _init(sweep: Sweep, strips: Array[PackedVector3Array]) -> void:
	_sweep = sweep
	path.append(strips[0])
	var axis := Vector2.ZERO
	for i in range(1, strips.size() - 1):
		var run := _xz(strips[i][-1]) - _xz(strips[i - 1][-1])
		var direction := run.normalized()
		if direction.dot(axis) < .999999:
			path.append(strips[i])
		else:
			path[-1].append_array(strips[i])
		axis = direction
	path.append(strips[-1])
	_to = path.size() - 2

func _point(i: int) -> Vector2:
	return _xz(path[i][-1])

func _clearance(a: Vector2, b: Vector2) -> float:
	var pole := _sweep._surface._origin
	return Geometry2D.get_closest_point_to_segment(pole, a, b).distance_to(pole)

# A tight corner in the central fan can pull a capsule across several
# floor seams at once. Try rounding the nearest such bend away from the
# pole. Trim the original two strips only after certifying the new link.
func _round_fan() -> bool:
	var nearest := FAN - 2.
	var bend := -1
	for i in range(1, path.size() - 2):
		var radius := _point(i).distance_to(_sweep._surface._origin)
		if radius < nearest:
			nearest = radius
			bend = i
	if bend < 0:
		return false
	var p := _point(bend)
	var left := _point(bend - 1)
	var right := _point(bend + 1)
	var arm := minf(2.7, minf(p.distance_to(left), p.distance_to(right)) - 1.6)
	if arm < 1.2:
		return false
	# Keep each cut on the exact segment of the original profile even
	# when two input strips met at a very small angle.
	var head := path[bend]
	var tail := path[bend + 1]
	var last := head.size() - 1
	while last > 0 and _xz(head[last - 1]).distance_to(p) < arm:
		last -= 1
	var first := 0
	while first + 1 < tail.size() and _xz(tail[first]).distance_to(p) < arm:
		first += 1
	var a := Geometry2D.get_closest_point_to_segment(p.move_toward(left, arm),
			left if last == 0 else _xz(head[last - 1]), _xz(head[last]))
	var b := Geometry2D.get_closest_point_to_segment(p.move_toward(right, arm),
			p if first == 0 else _xz(tail[first - 1]), _xz(tail[first]))
	if _clearance(a, b) < nearest + .1 or a.distance_to(b) < 1.5:
		return false
	attempts += 1
	var proof := _sweep.trace(a, b)
	if proof.is_empty():
		return true
	if last > 0 and _xz(head[last - 1]).distance_to(a) < .001:
		last -= 1
	if _xz(tail[first]).distance_to(b) < .001:
		first += 1
	head.resize(last)
	head.append(Vector3(a.x, _sweep.ground.height(a), a.y))
	path[bend] = head
	path[bend + 1] = tail.slice(first)
	path.insert(bend + 1, proof)
	_to = path.size() - 2
	return true

# Pick complete corners to remove. Avoid exchanging them for a hairpin
# which could lead the pilot back across a previous leg at jogging speed.
func _candidate() -> bool:
	var start := _point(_at)
	var incoming := _sweep.frame.x if _at == 0 else _point(_at - 1).direction_to(start)
	while _to > _at + 1:
		var end := _point(_to)
		var span := start.distance_to(end)
		if span > 1.5 and span < 3. * Sweep.STRIDE - .01:
			var axis := (end - start) / span
			if incoming.dot(axis) >= -.001 and axis.dot(end.direction_to(_point(_to + 1))) >= -.001 \
					and _clearance(start, end) > FAN and not _sweep.obstructed(start, end):
				_chunks = ceili(span / (Sweep.STRIDE - .003))
				_next = 0
				_shortcut = PackedVector3Array()
				return true
		_to -= 1
	return false

# Each call can consume one sweep from the shared search budget. A partial
# shortcut never displaces any of the already certified ground profiles.
func advance() -> bool:
	if attempts >= LIMIT or _at + 2 >= path.size() - 1:
		return true
	if not _checked_fan:
		_checked_fan = true
		if _round_fan():
			return false
	if _chunks == 0 and not _candidate():
		_at += 1
		_to = path.size() - 2
		return false
	var start := _point(_at)
	var end := _point(_to)
	var a := start if _next == 0 else _xz(_shortcut[-1])
	_next += 1
	var b := end if _next == _chunks else start.lerp(end, float(_next) / _chunks)
	attempts += 1
	var proof := _sweep.trace(a, b)
	if proof.is_empty():
		_chunks = 0
		_to -= 1
		return false
	_shortcut.append_array(proof)
	if _next == _chunks:
		for i in range(_to, _at + 1, -1):
			path.remove_at(i)
		path[_at + 1] = _shortcut
		_chunks = 0
		_at += 1
		_to = path.size() - 2
	return false
