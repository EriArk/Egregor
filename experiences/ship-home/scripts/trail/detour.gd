# SPDX-License-Identifier: GPL-3.0-or-later
extends RefCounted
## A second, shore-aligned search for long detours around bays and ridges.
## Only the proposed corridor gets terrain samples. These are hints for A*,
## never authorization to walk. Every published span still needs Sweep.trace.
const Sweep := preload("../ground/trail_sweep.gd")
const PITCH := 3.4 # Three cardinal hops (or two diagonals) fit one sweep.
const SIDE := 82
const FLANK := 23
const SAMPLES := 1140
const PLANS := 24
const BATCH := 8

var _map := AStarGrid2D.new()
var _sweep: Sweep
var _door: Vector2
var _start: Vector2i
var _area: Rect2i
var _pitch: float
var _buckets: Array[Vector2i] = []
var _marked: Dictionary[int, bool] = {}
var _sampled: Dictionary[Vector2i, bool] = {}
var _plans := 0
var _route: Array[Vector2i] = []
var _scan := 0
var _blocked := false
var _from := 0
var _to := 0
var _known: Dictionary[Vector4i, PackedVector3Array] = {}
var profiles: Array[PackedVector3Array] = []
var ok := false
var attempts := 0

# Cull obvious failures before spending a full triangle sweep. Narrow
# chasms or spurs between these probes still have to pass Sweep.trace.
static func plausible(sweep: Sweep, a: Vector2, b: Vector2) -> bool:
	if sweep.obstructed(a, b) or sweep._wild(a, b):
		return false
	var side := a.direction_to(b).orthogonal() * (Sweep.MARGIN - .02)
	var mid := (a + b) * .5
	for p: Vector2 in [b, mid, b + side, b - side, mid + side, mid - side]:
		var hit := sweep._surface.contact(p)
		if hit.w < Sweep.DRY or hit.y < Sweep.UP:
			return false
	return true

# On a long reach a bay can consume the entire survey before we trace
# the first segment. Keep the fine grid for short turns. When the span
# no longer fits with both flanks, trade resolution for survey width.
# Keep two cardinal hops per certified strip where the extent permits.
# Space for the departure and approach remains inside the same grid.
static func pitch_for(span: Vector2) -> float:
	var axis := maxf(absf(span.x), absf(span.y))
	var stride := PITCH if span.length() <= (SIDE - 2 * FLANK) * PITCH else Sweep.STRIDE * .4
	var normal := maxf(stride, axis / (SIDE - 9))
	var paired := (Sweep.STRIDE - .1) * .5
	if normal > paired and axis <= paired * (SIDE - 4):
		return paired
	return normal


func _init(sweep: Sweep) -> void:
	_sweep = sweep
	_door = sweep.frame * Sweep.DOOR
	var span := _door - Sweep.APRON
	_pitch = pitch_for(span)
	_start = Vector2i((span / _pitch).round())
	var border := Vector2i(FLANK, FLANK).min((Vector2i(SIDE, SIDE) - _start.abs()) / 2)
	_area = Rect2i(_start.min(Vector2i.ZERO) - border, _start.abs() + border * 2 + Vector2i.ONE)
	_map.region = _area
	_map.default_compute_heuristic = AStarGrid2D.HEURISTIC_OCTILE
	_map.default_estimate_heuristic = AStarGrid2D.HEURISTIC_OCTILE
	_map.update()
	var lo := Vector2i((_point(_area.position) / Sweep.Air.CELL).floor())
	var hi := Vector2i((_point(_area.end) / Sweep.Air.CELL).floor())
	for x in range(lo.x, hi.x + 1):
		for y in range(lo.y, hi.y + 1):
			var key := Vector2i(x, y)
			if sweep._air._cells.has(key):
				_buckets.append(key)
	_reserve()

func _point(id: Vector2i) -> Vector2:
	return _door if id == _start else Sweep.APRON + Vector2(id) * _pitch

func _disc(at: Vector2, radius: float) -> void:
	var centre := (at - Sweep.APRON) / _pitch
	var r := radius / _pitch
	var lo := maxi(ceili(centre.y - r), _area.position.y)
	var hi := mini(floori(centre.y + r), _area.end.y - 1)
	for y in range(lo, hi + 1):
		var dz := centre.y - y
		var w := sqrt(maxf(0., r * r - dz * dz))
		var left := maxi(ceili(centre.x - w), _area.position.x)
		var right := mini(floori(centre.x + w), _area.end.x - 1)
		for x in range(left, right + 1):
			_map.set_point_solid(Vector2i(x, y))

func _reserve() -> void:
	for rect: Rect2 in [Sweep._street, Sweep._bridge, Sweep._quay]:
		var lo := Vector2i(((rect.position - Sweep.APRON) / _pitch).ceil())
		var hi := Vector2i(((rect.end - Sweep.APRON) / _pitch).floor())
		if hi.x >= lo.x and hi.y >= lo.y:
			_map.fill_solid_region(Rect2i(lo, hi - lo + Vector2i.ONE))
	for p in _sweep._obstacles:
		_disc(Vector2(p.x, p.y), p.z)
	var centre := Vector2i(((_sweep.frame.origin - Sweep.APRON) / _pitch).round())
	var radius := ceili(Sweep.Air.REACH / _pitch)
	for x in range(centre.x - radius, centre.x + radius + 1):
		for y in range(centre.y - radius, centre.y + radius + 1):
			var cell := Vector2i(x, y)
			if _area.has_point(cell):
				var p := _sweep._inverse * _point(cell)
				if _sweep._hull.has_point(p) or Sweep._lift.has_point(p):
					_map.set_point_solid(cell)

func _sample(cell: Vector2i) -> bool:
	if cell == _start or cell == Vector2i.ZERO or _sampled.has(cell) or not _area.has_point(cell):
		return false
	if _map.is_point_solid(cell) or _sampled.size() >= SAMPLES:
		return false
	_sampled[cell] = true
	var hit := _sweep._surface.contact(_point(cell))
	if hit.w < Sweep.DRY or hit.y < Sweep.UP:
		_map.set_point_solid(cell)
		return true
	if hit.y < .88:
		_map.set_point_weight_scale(cell, 1.1)
	return false

# Widen the survey only where the proposed line hits an actual cliff or
# inlet. Find a route around the bank instead of retrying its next pixel.
func _scan_some() -> void:
	for i in BATCH:
		var cell := _route[_scan]
		_scan += 1
		if _sample(cell):
			_blocked = true
			for offset: Vector2i in [Vector2i.UP, Vector2i.DOWN, Vector2i.RIGHT, Vector2i.LEFT,
					Vector2i(1, 1), Vector2i(1, -1), Vector2i(-1, 1), Vector2i(-1, -1)]:
				var near := cell + offset
				_sample(near)
				if _area.has_point(near) and _map.is_point_solid(near):
					_sample(near + offset)
			break
		if _scan == _route.size():
			break
	if _scan == _route.size() and _blocked:
		_route.clear()

# Called in the same frame budget as the first search. The native grid
# has a fixed extent and each unit performs at most one full strip proof.
func advance(limit: int, probes: int) -> bool:
	if not _buckets.is_empty():
		for i in mini(3, _buckets.size()):
			for p: Vector4 in _sweep._air._cells[_buckets.pop_back()]:
				if not _marked.has(int(p.w)):
					_marked[int(p.w)] = true
					_disc(Vector2(p.x, p.y), p.z + Sweep.MARGIN)
		return false
	if _sampled.size() >= SAMPLES or attempts >= limit or _known.size() >= probes:
		return true
	if _route.is_empty():
		if _plans >= PLANS:
			return true
		_plans += 1
		# The door is not snapped to the centre of its cell.
		_map.set_point_solid(_start, false)
		_map.set_point_solid(Vector2i.ZERO, false)
		_route = _map.get_id_path(_start, Vector2i.ZERO)
		_scan = 0
		_blocked = false
		_from = 0
		_to = 0
		profiles.clear()
		return _route.size() < 2
	if _scan < _route.size():
		_scan_some()
		return false
	return _prove()

# Cut across short bends only when the whole shortcut is certified. A
# blocked adjacent link excludes its far cell from this optional search.
# Keep the successful prefix proofs for the next plan on the same field.
func _prove() -> bool:
	var a := _route[_from]
	var p := _point(a)
	if _to == _from:
		_to += 1
		while _to + 1 < _route.size() and p.distance_to(_point(_route[_to + 1])) < Sweep.STRIDE:
			_to += 1
	var b := _route[_to]
	var key := Vector4i(a.x, a.y, b.x, b.y)
	if not _known.has(key):
		var target := _point(b)
		if plausible(_sweep, p, target):
			attempts += 1
			_known[key] = _sweep.trace(p, target)
		else:
			_known[key] = PackedVector3Array()
	var strip := _known[key]
	if not strip.is_empty():
		profiles.append(strip)
		_from = _to
		ok = _to == _route.size() - 1
		return ok
	_to -= 1
	if _to == _from:
		_map.set_point_solid(a if b == Vector2i.ZERO else b)
		_route.clear()
	return false
