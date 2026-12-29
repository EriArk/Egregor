# SPDX-License-Identifier: GPL-3.0-or-later
extends RefCounted
## An optional walking guide for one confirmed alternate landing. Build from
## the mounted field and Ground.query, then step until done. No automatic
## movement. An empty result only means that this search found no safe trail.
const Ground := preload("frontier_ground.gd")
const Sweep := preload("ground/trail_sweep.gd")
const Detour := preload("trail/detour.gd")
const Steering := preload("trail/steering.gd")
const CELL := 5.
const WEIGHT := 1.48
const LIMIT := 96
const VISITS := 48
const DIRECTIONS := [Vector2i.RIGHT, Vector2i(1, 1), Vector2i(1, -1), Vector2i.UP,
		Vector2i.DOWN, Vector2i(-1, 1), Vector2i(-1, -1), Vector2i.LEFT]

var done := true
var ok := false
var reason := "invalid"
var points := PackedVector3Array()
var lengths := PackedFloat64Array()
## Grounded steering indices, including intermediate bearings on a crest
## or sustained climb where the motor can drift across the grade.
var turns := PackedInt32Array()
var distance := 0.

class Leg:
	var cell: Vector2i
	var end: Vector2
	var previous: Leg
	var cost: float
	var profile := PackedVector3Array()

var _sweep: Sweep
var _grid: Transform2D
var _field: WeakRef
var _terrain: WeakRef
var _industrial: bool
var _start: Vector3
var _lane := PackedVector3Array()
var _legs: Array[Leg] = []
# Queue entries (candidate cell X, Y, parent index). The negative scores
# sort the best option last, so popping it never shifts the remaining data.
var _open: Array[Vector3i] = []
var _scores := PackedFloat64Array()
var _seen: Dictionary[Vector2i, bool] = {}
var _attempts := 0
var _probes := 0
var _detour: Detour
var _target: Vector2
var _steering: Steering

func begin(ground: Ground, site: Dictionary, shore) -> void:
	_finish("invalid")
	points = PackedVector3Array()
	lengths = PackedFloat64Array()
	turns = PackedInt32Array()
	distance = 0.
	_attempts = 0
	_probes = 0
	if not ground or not ground.bounds().has_area() or not site.get("ok", false):
		return
	# A deferred request can arrive after release. Even the "is" operator
	# raises a script error for a freed Node, so check its lifetime first.
	if typeof(shore) != TYPE_OBJECT or not is_instance_valid(shore) or not shore is Node3D:
		return
	if not is_instance_valid(shore.get("terrain")) or not is_instance_valid(shore.get("hull")) \
			or not shore.get("entry") is Dictionary or shore.entry.get("kind") != "island":
		return
	if not site.get("yaw") is float or not is_finite(site.yaw):
		return
	for key in ["center", "spawn", "gate"]:
		if not site.get(key) is Vector3 or not site[key].is_finite():
			return
	_start = site.spawn - Vector3.UP * .10
	var xz := Vector2(_start.x, _start.z)
	var y := ground.height(xz)
	if not is_finite(y) or absf(y - _start.y) > .001:
		return
	_start.y = y
	_sweep = Sweep.new(ground, site, shore)
	if xz.distance_to(_sweep.frame * Ground.SPAWN) > .001 or not _sweep.matches(site, shore.hull.industrial):
		_finish("invalid")
		return
	_field = weakref(shore)
	_terrain = weakref(shore.terrain)
	_industrial = shore.hull.industrial
	done = false
	reason = "pending"

func _finish(why: String) -> void:
	reason = why
	ok = why.is_empty()
	done = true
	_field = null
	_terrain = null
	_sweep = null
	_detour = null
	_steering = null
	_open.clear()
	_legs.clear()
	_scores.clear()
	_seen.clear()
	_lane = PackedVector3Array()

## Soft time budget, at least one short sweep. Neither frame rate nor a
## slower machine changes the deterministic limit on total work.
func step(budget_usec := 1150) -> bool:
	if done:
		return true
	var shore = _field.get_ref()
	# Field.release() can hand the landmark back while it and the old
	# landing are both still alive. Never publish work for a retired shore.
	if not shore or not is_instance_valid(shore.terrain) or _terrain.get_ref() != shore.terrain \
			or not is_instance_valid(shore.hull) or _industrial != shore.hull.industrial \
			or not _sweep.current() or not shore.is_ancestor_of(shore.terrain):
		_finish("invalid")
		return true
	var until := Time.get_ticks_usec() + maxi(1, budget_usec)
	while not done:
		_advance()
		if Time.get_ticks_usec() >= until:
			break
	return done

# Check the actual candidate edge only when it reaches the head. The queue
# contains alternative incoming edges so a blocked diagonal never certifies
# a corner or rules out reaching the same opening from another direction.
func _offer(from: Leg, cell: Vector2i, target: Vector2) -> void:
	var cost := from.cost + from.end.distance_to(target)
	if from.previous and from.cell - from.previous.cell != cell - from.cell:
		cost += .8
	var score := -(cost + WEIGHT * target.distance_to(Sweep.APRON))
	var index := _scores.bsearch(score)
	_scores.insert(index, score)
	_open.insert(index, Vector3i(cell.x, cell.y, _legs.size() - 1))

func _expand(leg: Leg) -> void:
	_legs.append(leg)
	_seen[leg.cell] = true
	if leg.end.distance_to(Sweep.APRON) <= Sweep.STRIDE:
		_offer(leg, leg.cell, Sweep.APRON)
	for offset: Vector2i in DIRECTIONS:
		var cell := leg.cell + offset
		if not _seen.has(cell):
			_offer(leg, cell, _grid * Vector2(cell))

func _advance() -> void:
	if _steering:
		if _attempts + _steering.attempts >= LIMIT or _steering.advance():
			_attempts += _steering.attempts
			_publish(_steering.path)
		return
	if _detour:
		if _detour.advance(LIMIT - _attempts, LIMIT):
			_attempts += _detour.attempts
			if not _detour.ok:
				_finish("unknown")
				return
			var strips: Array[PackedVector3Array] = [_legs[0].profile]
			strips.append_array(_detour.profiles)
			strips.append(_lane)
			_detour = null
			_steering = Steering.new(_sweep, strips)
		return
	if _lane.is_empty():
		_lane = _sweep.trace(Sweep.APRON, Sweep.BEACON)
		if _lane.is_empty():
			_finish("unknown")
		return
	if _seen.is_empty():
		var door := Leg.new()
		door.end = _sweep.frame * Sweep.DOOR
		door.profile = _sweep.trace(Vector2(_start.x, _start.z), door.end)
		if door.profile.is_empty():
			_finish("unknown")
			return
		# In open country align the lattice to the straight path. Beside an
		# obstruction, follow the ship axes out beyond the bow or stern.
		var axis := (Sweep.APRON - door.end).normalized()
		if _sweep.obstructed(door.end, Sweep.APRON):
			axis = _sweep.frame.x
		_grid = Transform2D(axis * CELL, -axis.orthogonal() * CELL, door.end)
		_target = _grid.affine_inverse() * Sweep.APRON
		_expand(door)
		return
	if _open.is_empty() or _probes >= LIMIT or _legs.size() >= VISITS:
		var direct := _legs[0].end.distance_to(Sweep.APRON)
		if direct > (LIMIT - _attempts) * Sweep.STRIDE:
			_finish("unknown")
		else:
			# Keep only the proven spawn-to-door section while rerouting.
			_legs.resize(1)
			_seen.clear()
			_open.clear()
			_scores.clear()
			_detour = Detour.new(_sweep)
		return
	var edge: Vector3i = _open.pop_back()
	var score := -_scores[-1]
	_scores.resize(_open.size())
	var parent := _legs[edge.z]
	var cell := Vector2i(edge.x, edge.y)
	var arrival := cell == parent.cell
	if not arrival and _seen.has(cell):
		return
	_probes += 1
	if not arrival:
		# Even an unobstructed lattice needs this many additional visits
		# before the apron is within one final sweep. Save dead-end work.
		var remaining := (_target - Vector2(cell)).abs()
		if maxf(remaining.x, remaining.y) > VISITS - _legs.size() - 2 + Sweep.STRIDE / CELL + .001:
			return
	var target := Sweep.APRON if arrival else _grid * Vector2(cell)
	# Keep the fast first few strides cheap on a clear nearby approach.
	if _probes > 2 and not Detour.plausible(_sweep, parent.end, target):
		return
	_attempts += 1
	var profile := _sweep.trace(parent.end, target)
	if profile.is_empty():
		return
	var leg := Leg.new()
	leg.cell = cell
	leg.end = target
	leg.previous = parent
	leg.cost = score - WEIGHT * target.distance_to(Sweep.APRON)
	leg.profile = profile
	if arrival:
		var strips: Array[PackedVector3Array] = [_lane]
		while leg:
			strips.append(leg.profile)
			leg = leg.previous
		strips.reverse()
		_steering = Steering.new(_sweep, strips)
	else:
		_expand(leg)

func _publish(path: Array[PackedVector3Array]) -> void:
	points.append(_start)
	lengths.append(0.)
	var last := _start
	var facing := Vector2.ZERO
	for strip in path:
		var run := strip[-1] - last
		var axis := Vector2(run.x, run.z).normalized()
		if axis.dot(facing) < .999999:
			turns.append(points.size() - 1)
		facing = axis
		for point in strip:
			distance += last.distance_to(point)
			# Remove straight lattice joins and redundant coplanar cuts.
			# Accumulate every actual ground segment before simplifying.
			if points.size() - 1 > turns[-1] \
					and last.distance_to(Geometry3D.get_closest_point_to_segment(last, points[-2], point)) < .0005:
				points.resize(points.size() - 1)
				lengths.resize(lengths.size() - 1)
			points.append(point)
			lengths.append(distance)
			last = point
	turns.append(points.size() - 1)
	_crests()
	_finish("")

# Landpath projects the pilot onto 3D chords. A long climb across a bank
# can pull a jogging pilot sideways even on a straight bearing. Keep a
# closer ground target over rolls and sustained grades. Flat runs stay one
# bearing. A new point is always on an already proved ground segment.
func _crests() -> void:
	var i := 1
	while i < turns.size():
		var a := turns[i - 1]
		var b := turns[i]
		var span := lengths[b] - lengths[a]
		var worst := .27 * .27 if span > 12. else 1.2 * 1.2
		var split := -1
		for j in range(a + 1, b):
			var margin := minf(lengths[j] - lengths[a], lengths[b] - lengths[j])
			var q := Geometry3D.get_closest_point_to_segment(points[j], points[a], points[b])
			var gap := q.distance_squared_to(points[j])
			if gap > worst and (margin > 1.5 or gap > 1.2 * 1.2):
				worst = gap
				split = j
		# Keep midpoint bearings at least 1.8 m apart. The guide changes
		# bearing .66 m before a target, even when jogging uphill.
		if split < 0 and span > 3.65 and absf(points[b].y - points[a].y) > maxf(1.55, span * .29):
			# Divide the actual walked length. Reuse a nearby edge instead
			# of creating a second, nearly coincident point on a seam.
			var half := (lengths[a] + lengths[b]) * .5
			split = lengths.bsearch(half)
			if half - lengths[split - 1] < .002:
				split -= 1
			elif lengths[split] - half >= .002:
				var t := inverse_lerp(lengths[split - 1], lengths[split], half)
				points.insert(split, points[split - 1].lerp(points[split], t))
				lengths.insert(split, half)
				for j in range(i, turns.size()):
					turns[j] += 1
		if split < 0:
			i += 1
		else:
			turns.insert(i, split)
