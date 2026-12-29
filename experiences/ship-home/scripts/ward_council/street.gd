# SPDX-License-Identifier: GPL-3.0-or-later
extends Node3D
## A single walking group represents the local service. No new collision,
## normal map pin, autonomous production, queued actors or persistent timer.
const Resident = preload("../port_resident.gd")
const Citizen = Resident.Citizen
const Crossing = preload("crossing.gd")
const Watch = Crossing.Watch
const Notice = preload("notice.gd")
const AMBER := Color("ffb339")
const TURQUOISE := Color("41e9d9")
var _walk: Crossing
var _guest := Citizen.new()
var _guide: Citizen
var _markers: Array[StandardMaterial3D] = []
var _route := PackedVector3Array()
var _metres := PackedFloat32Array()
var _length := 0.0
var _position := 0.0
var _last := -1
var _roster := {}
var _lit := false
var _signal := AMBER


func mount(v, walk: Crossing) -> void:
	name = "VillageEscorts"
	_walk = walk
	var town = v.shore.town
	var word: int = v.ship.store.frontier.council.word(v.id)
	_signal = AMBER if v.id % 2 == 0 else TURQUOISE
	_lit = Watch.has(word, Watch.LIGHTS)
	for p: Vector3 in town.waypoints:
		if not _route.is_empty():
			var length := _route[-1].distance_to(p)
			if length < 0.01:
				continue
			_length += length
		_route.append(p)
		_metres.append(_length)
	# Stand clear of the two interaction spots. A local resident accompanies
	# the captain on the survey and the regular guide on later visits.
	add_child(_guest)
	_guest.build(Notice.resident_key(v.id), "Casual_Female", Color("ce7043"),
			Resident.PASSENGER_HEIGHT, "traveller")
	if not walk:
		_guide = Citizen.new()
		add_child(_guide)
		_guide.build(Notice.resident_key(v.id) + "/guide", "Casual_Male", Color("28766c"),
				Resident.STAFF_HEIGHT, "attendant", true)
	_position = 0.0 if not walk or walk.outward else _length
	var route: PackedVector3Array = town.plan.route
	for fraction: float in Crossing.POSTS:
		_beacon(route[0].lerp(route[1], fraction) + Vector3.BACK * 0.79)
	v.Shore.layer(self)
	refresh()
	update(v, 0.0, v.local())


func _beacon(foot: Vector3) -> void:
	var marker := MeshInstance3D.new()
	var pole := CylinderMesh.new()
	pole.top_radius = 0.06
	pole.bottom_radius = 0.08
	pole.radial_segments = 8
	pole.height = 1.02
	marker.mesh = pole
	marker.position = foot + Vector3.UP * 0.51
	var wood := StandardMaterial3D.new()
	wood.albedo_color = Color("834f3a")
	marker.material_override = wood
	add_child(marker)
	var lamp := MeshInstance3D.new()
	var glass := CylinderMesh.new()
	glass.radial_segments = 8
	glass.top_radius = 0.09
	glass.bottom_radius = 0.13
	glass.height = 0.23
	lamp.mesh = glass
	lamp.position = foot + Vector3.UP * 1.13
	var ink := StandardMaterial3D.new()
	ink.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	lamp.material_override = ink
	lamp.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_markers.append(ink)
	add_child(lamp)


func refresh() -> void:
	for i in _markers.size():
		var colour := _signal if _lit else Color("8c795b")
		if _walk:
			var index := i if _walk.outward else 1 - i
			if index < _walk.passed:
				colour = Color("93e271")
			elif index == _walk.passed:
				colour = _signal
		_markers[i].albedo_color = colour


func _along(metres: float) -> Vector3:
	var d := clampf(metres, 0.0, _length)
	var i := clampi(_metres.bsearch(d), 1, _metres.size() - 1)
	return _route[i - 1].lerp(_route[i], (d - _metres[i - 1]) / (_metres[i] - _metres[i - 1]))


func _nearest(at: Vector3) -> float:
	var best := INF
	var location := 0.0
	for i in range(1, _route.size()):
		var foot := Geometry3D.get_closest_point_to_segment(at, _route[i - 1], _route[i])
		var distance := at.distance_squared_to(foot)
		if distance < best:
			best = distance
			location = _metres[i - 1] + _route[i - 1].distance_to(foot)
	return location


func _pose(actor: Citizen, d: float, outward: bool, speed: float, lane: float) -> void:
	var spot := clampf(d, 0.45, _length - 0.65)
	var forward := (_along(spot + 0.28) - _along(spot - 0.28)).normalized()
	actor.position = _along(spot) + Vector3.UP.cross(forward).normalized() * lane
	actor.rotation.y = atan2(forward.x, forward.z) + (0.0 if outward else PI)
	var clip := &"Walk" if speed > 0.05 else &"Idle"
	if actor.player.current_animation != clip:
		actor.player.play(clip, 0.14)
	actor.player.speed_scale = clampf(speed, 0.7, 1.65) if clip == &"Walk" else 1.0


func update(v, dt: float, at: Vector3) -> void:
	if not is_visible_in_tree():
		return
	if _walk:
		# The actor follows the public centreline, even when the pilot cuts
		# across the apron. Walking speed never gates the pilot's handoff.
		var target := _nearest(at) + (-0.8 if _walk.outward else 0.8)
		target = clampf(target, 0.45, _length - 0.65)
		var before := _position
		_position = move_toward(before, target, dt * 3.1)
		_pose(_guest, _position, _position > before if _position != before else _walk.outward,
				absf(_position - before) / maxf(dt, 0.001), 0.40)
		return
	var world = v.ship.flight.avionics.world
	if _last != world.now:
		_last = world.now
		_roster = Watch.forecast(v.ship.store.frontier, v.ship.flight.expedition.plan, v.id, _last)
	var slot := Watch.timetable(v.entry, _last + world.fraction, _roster)
	var duration := minf(slot.period * 0.46, _length / 1.1)
	var distance := minf(_length, slot.age * _length / duration)
	var outward: bool = _roster.shift == 0
	var speed := _length / duration if slot.age < duration else 0.0
	_pose(_guest, distance if outward else _length - distance, outward, speed, -0.34)
	# The guide walks back alone for the next departure.
	if slot.age > slot.period - duration:
		distance = (slot.period - slot.age) * _length / duration
		speed = _length / duration
		_pose(_guide, distance if outward else _length - distance, not outward, speed, 0.34)
	else:
		_pose(_guide, distance if outward else _length - distance, outward, speed, 0.34)
