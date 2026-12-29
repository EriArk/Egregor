# SPDX-License-Identifier: GPL-3.0-or-later
extends RefCounted
## Only used if the quick spiral and island sweep both fail. Rank gaps
## between actual trees and rocks, then try turning in each opening.
## The scores are hints. Descent.inspect still owns every verdict.
const Ground := preload("../frontier_ground.gd")
const Air := Ground.Airspace
const Land := Air.Landscape
const SIDE := 96
const COUNT := 64
const STEP := TAU / 8.
const GAP := 10. # Radius of open ground worth favouring around the hull.
const PROBES := [Vector2(6., 0.), Vector2(-6., 0.), Vector2(0., 6.), Vector2(0., -6.)]

var _pitch: float
var _origin: Vector2
var _size: Vector2i
var _requested: Vector2
var _groups: Array = []
var _obstacle := 0
var _gaps := PackedFloat32Array()
var _cell := 0
var _best := PackedVector3Array()
var _turns := PackedFloat64Array()


static func reserved(shore, p: Vector2) -> bool:
	return Air.reserved(p) or (shore.overlook and shore.Overlook.reserved(p, Air.REACH))


func _init(bounds: Rect2, shore, target: Vector2, yaw: float) -> void:
	# Four metre grid on small islands, at most 97 × 97 floats even on
	# great basins. Anchor it to the field so moving the cursor reorders
	# openings without losing a rare one between samples.
	_pitch = maxf(4., maxf(bounds.size.x, bounds.size.y) / SIDE)
	_origin = bounds.position.snapped(Vector2.ONE * _pitch)
	_size = Vector2i((bounds.size / _pitch).ceil()).min(Vector2i(SIDE, SIDE)) + Vector2i.ONE
	_requested = target
	_gaps.resize(_size.x * _size.y)
	_gaps.fill(GAP)
	var terrain: MeshInstance3D = shore.terrain
	var trees: Array = terrain.get_meta(&"biome_trees")
	var stones: Dictionary = terrain.get_meta(&"biome_stones")
	if not trees.is_empty():
		_groups.append([trees, Land.Plants.width(shore.entry.habitat.biome, "tree")])
	for kind: String in stones:
		if not kind.begins_with("drop_"): # suspended below the water
			_groups.append([stones[kind], Land.Rocks.width(kind)])
	# Keep the requested course first, then cover both sides, nearest
	# compass heading first. The lift and rear bay are asymmetric.
	var nearest := snappedf(yaw, STEP)
	if yaw != nearest:
		_turns.append(yaw)
	for offset in [0, 1, -1, 2, -2, 3, -3, 4]:
		_turns.append(wrapf(nearest + offset * STEP, -PI, PI))


func _mark(frame: Transform3D, width: float) -> void:
	var p := Vector2(frame.origin.x, frame.origin.z) - Land.PAD
	var r := frame.basis.y.length() * width + Air.SWAY
	var reach := Vector2.ONE * (r + GAP)
	var lo := Vector2i(((p - reach - _origin) / _pitch).ceil()).max(Vector2i.ZERO)
	var hi := Vector2i(((p + reach - _origin) / _pitch).floor()).min(_size - Vector2i.ONE)
	for z in range(lo.y, hi.y + 1):
		for x in range(lo.x, hi.x + 1):
			var j := z * _size.x + x
			var gap := p.distance_to(_origin + Vector2(x, z) * _pitch) - r
			_gaps[j] = minf(_gaps[j], gap)


func _rank(ground: Ground, shore, p: Vector2, gap: float) -> void:
	var low := ground.height(p)
	if low < Ground.Footprint.DRY or reserved(shore, p):
		return
	var high := low
	for off: Vector2 in PROBES:
		var y := ground.height(p + off)
		low = minf(low, y)
		high = maxf(high, y)
		if low < Ground.Footprint.DRY or high - low > 4.5:
			return
	# Prefer proximity among patches of similar width and relief. Keep
	# only a small sorted shortlist, never sort the island in one frame.
	var cost := p.distance_to(_requested) * .015 + (GAP - gap) * .9 + high - low
	var pick := Vector3(cost, p.x, p.y)
	var i := _best.bsearch(pick)
	if i < COUNT:
		_best.insert(i, pick)
		if _best.size() > COUNT:
			_best.resize(COUNT)


func prepare(ground: Ground, shore, until: int) -> bool:
	while not _groups.is_empty():
		var group: Array = _groups.back()
		var frames: Array = group[0]
		while _obstacle < frames.size():
			if Time.get_ticks_usec() >= until:
				return false
			_mark(frames[_obstacle], group[1])
			_obstacle += 1
		_groups.pop_back()
		_obstacle = 0
	while _cell < _gaps.size():
		if Time.get_ticks_usec() >= until:
			return false
		var gap := _gaps[_cell]
		if gap > 4.:
			var p := _origin + Vector2(_cell % _size.x, _cell / _size.x) * _pitch
			_rank(ground, shore, p, gap)
		_cell += 1
	_gaps.clear()
	return true


func position(index: int) -> Vector2:
	var i := index / _turns.size()
	if i >= _best.size():
		return Vector2.INF
	var point := _best[i]
	return Vector2(point.y, point.z)


func heading(index: int) -> float:
	return _turns[index % _turns.size()]
