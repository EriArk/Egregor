# SPDX-License-Identifier: GPL-3.0-or-later
extends RefCounted
## A sliding window of small, world-fixed gusts. Reuse a row only after its
## old plumes have faded out. Measure grade on the island's triangle lattice
## at those crossings, never by raycasting or simulating individual particles.
const Coast := preload("../atlas_coast.gd")
const SIDE := 7
const COUNT := SIDE * SIDE
const PITCH := 10.
const PER_TICK := 2
const SEA := Coast.SEA_Y - Coast.GAP
const WHARF := Rect2(6., -5.4, 13.6, 10.8)
const STREET := Rect2(18., -14.5, 26., 24.5)
var _coast := Coast.new(true)
var _land: Dictionary
var _seed: int
var _axis: Vector2
var _dry: bool
var _rng := RandomNumberGenerator.new()
var _center := Vector2.INF
var _slots := PackedVector2Array()
var _pending := PackedVector2Array()
var _mist: MultiMesh
var _flecks: MultiMesh

func _init(shore, mist: MultiMesh, flecks: MultiMesh) -> void:
	_land = shore.entry.land
	_seed = shore.climate.tile_seed
	_axis = shore.climate.weather.axis
	_dry = shore.climate.weather.dry
	_mist = mist
	_flecks = flecks
	_slots.resize(COUNT)
	_slots.fill(Vector2.INF)

static func _slot(p: Vector2) -> int:
	return posmod(roundi(p.x/PITCH), SIDE) + SIDE * posmod(roundi(p.y/PITCH), SIDE)

func follow(eye: Vector3) -> void:
	var p := Vector2(eye.x, eye.z)
	var delta := (p - _center).abs()
	if maxf(delta.x, delta.y) >= PITCH * .61:
		_center = p.snapped(Vector2.ONE * PITCH)
		_pending.clear()
		# Visit the outermost cells last when the lens jumps to a new area.
		for ring in range(3, -1, -1):
			for z in range(-ring, ring+1):
				for x in range(-ring, ring+1):
					if maxi(absi(x),absi(z)) != ring: continue
					var point := _center + Vector2(x,z)*PITCH
					if _slots[_slot(point)] != point: _pending.append(point)
	for i in mini(PER_TICK, _pending.size()):
		var point := _pending[-1]
		_pending.resize(_pending.size()-1)
		var index := _slot(point)
		_slots[index] = point
		_plant(index, point)

func _height(p: Vector2) -> float:
	return _coast.shore_height(p + Coast.PAD_FROM_CENTER, _land.radius, _land.angle, _land.form) - Coast.GAP

func _plant(index: int, point: Vector2) -> void:
	_rng.seed = _seed + hash(Vector2i(point))
	var p := point + Vector2(_rng.randf_range(-1.8, 1.8), _rng.randf_range(-1.8, 1.8))
	var y := _height(p)
	var valid := is_finite(y) and (not _dry or y > SEA) and p.length_squared() > 76.
	# Leave the pad, cargo hoist and any future district clear during a visit.
	valid = valid and not WHARF.has_point(p) and not STREET.has_point(p)
	var grade := .0
	if valid:
		y = maxf(y, SEA)
		var a := maxf(_height(p - _axis*5.), SEA)
		var b := maxf(_height(p + _axis*5.), SEA)
		grade = (b-a) * .1
		valid = absf(grade) < .42 and absf((a+b)*.5 - y) < .66
		if _dry and minf(a,b) <= SEA: valid = false
	var origin := Vector3(p.x, y if valid else SEA, p.y)
	var frame := Transform3D(Basis.IDENTITY, origin)
	# Zero is reserved for inactive cells. Fill one layer at a time
	# so the Reduced preset still leaves gusts in all directions.
	var slope := .5 + grade if valid else .0
	var phase := _rng.randf()
	for i in range(index, _mist.instance_count, COUNT):
		_mist.set_instance_transform(i, frame)
		_mist.set_instance_custom_data(i, Color(phase, _rng.randf(), _rng.randf(), slope))
		phase = fposmod(phase + .48, 1.)
	for i in range(index, _flecks.instance_count, COUNT):
		_flecks.set_instance_transform(i, frame)
		var timing := fposmod(phase + _rng.randf_range(-.38, .38), 1.)
		_flecks.set_instance_custom_data(i, Color(timing, _rng.randf(), _rng.randf(), slope))
