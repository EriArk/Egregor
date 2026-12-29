# SPDX-License-Identifier: GPL-3.0-or-later
extends RefCounted
## The existing full-resolution waterline is already a spatial index. Its
## vertices and drift poses are sea-local. Pools and swimmers are field-local.
const REACH := 20.
# A surveyed stand can be 10 m back from its pool centre. Allow for
# the raised ears, the swimmer's orbit and a soft falloff beyond them.
const POCKET := 15.5
const GROWTH := 11.
const NONE := Vector4.INF

var shore
var shoals
var water := Vector3.INF
var normal := Vector2.ZERO
var growth := Vector3.INF
var pool := Vector3.INF
var colony := Vector3.INF
var _pools: Dictionary[Vector2i, PackedVector3Array] = {}


func _init(field) -> void:
	shore = field.littoral
	shoals = field.shoals


func _cell(at: Vector3) -> Vector2i:
	return Vector2i((Vector2(at.x, at.z) / shore._edge.CELL).floor())


func set_pools(points: PackedVector3Array) -> void:
	_pools.clear()
	for point in points:
		if point.is_finite():
			var cell := _cell(point)
			if not _pools.has(cell):
				_pools[cell] = PackedVector3Array()
			_pools[cell].append(point)


func _line(at: Vector3, radius: float) -> Vector4:
	var edge = shore._edge
	var local: Vector3 = at - shore.position
	var p := Vector2(local.x, local.z)
	var nearest := radius*radius - local.y*local.y
	if nearest <= 0.:
		return NONE
	var answer := NONE
	# The survey pads each segment by 5 m. A short query needs just
	# one bucket. Expand by up to one neighbour for the farther water.
	var extent := Vector2.ONE * maxf(0., sqrt(nearest) - 5.)
	var lo := Vector2i(((p-extent)/edge.CELL).floor())
	var hi := Vector2i(((p+extent)/edge.CELL).floor())
	for x in range(lo.x, hi.x+1):
		for z in range(lo.y, hi.y+1):
			var cell := Vector2i(x, z)
			if not edge.cells.has(cell):
				continue
			for i in edge.cells[cell]:
				var a: Vector2 = edge.points[i]
				var b: Vector2 = edge.ends[i]
				if a.is_equal_approx(b):
					continue
				var foot := Geometry2D.get_closest_point_to_segment(p, a, b)
				var distance := foot.distance_squared_to(p)
				if distance < nearest:
					nearest = distance
					var out := (b-a).orthogonal().normalized()
					answer = Vector4(foot.x, foot.y, out.x, out.y)
	return answer


func scan(ears: Vector3) -> void:
	water = Vector3.INF
	growth = Vector3.INF
	pool = Vector3.INF
	colony = Vector3.INF
	normal = Vector2.ZERO
	var closest := _line(ears, 5.)
	if closest == NONE:
		closest = _line(ears, REACH)
	if closest == NONE:
		return
	water = shore.position + Vector3(closest.x, 0., closest.y)
	normal = Vector2(closest.z, closest.w)
	var local: Vector3 = ears - shore.position
	var bed_cell := _cell(local)
	var pool_cell := _cell(ears)
	var plant_d2 := GROWTH * GROWTH
	var pool_d2 := POCKET * POCKET
	for x in range(-1, 2):
		for z in range(-1, 2):
			var bed := bed_cell + Vector2i(x, z)
			if shore._beds.has(bed):
				for plant in shore._beds[bed]:
					if plant.rank > shore._density:
						continue
					var point: Vector3 = plant.pose.origin
					var d2 := point.distance_squared_to(local)
					if d2 < plant_d2:
						growth = shore.position + point
						plant_d2 = d2
			var cell := pool_cell + Vector2i(x, z)
			if _pools.has(cell):
				for centre in _pools[cell]:
					var d2 := centre.distance_squared_to(ears)
					if d2 < pool_d2:
						pool_d2 = d2
						pool = centre
	# Calls belong to surveyed colonies, never an empty sampling pool.
	var school_d2 := POCKET * POCKET
	if is_instance_valid(shoals):
		for school in shoals.schools:
			var d2: float = school.pool.centre.distance_squared_to(ears)
			if d2 < school_d2:
				school_d2 = d2
				colony = school.pool.centre
	if not pool.is_finite() or school_d2+2.25 < pool_d2:
		pool = colony


func breaking(front: Vector3, span: float) -> Vector3:
	# Face the crest down the side of the bank the listener is looking at.
	# Reproject onto surveyed rock, including inner banks and sharp corners.
	var along := Vector3(-normal.y, 0., normal.x)
	var facing := front.dot(along)
	if absf(facing) > .24:
		span = signf(facing)*absf(span)
	var other := _line(water + along*span, absf(span)+.15)
	if other == NONE or normal.dot(Vector2(other.z, other.w)) < -.15:
		return water
	return shore.position + Vector3(other.x, 0., other.y)


func dive() -> Vector3:
	# The host ticks shoals first. A startle is stamped with that exact
	# simulation clock, so a hidden or old dive can never be replayed.
	if is_instance_valid(shoals):
		for school in shoals._active:
			if school.startled == shoals._clock:
				return school.members[0].pose.origin
	return Vector3.INF
