# SPDX-License-Identifier: GPL-3.0-or-later
extends RefCounted
## An optional course cursor. The map, residents and shared visits continue
## to use the unmodified public graph. Never retain a pilot or a scene.
const Site = preload("site.gd")
const Rooms = preload("approach_rooms.gd")
const Links = preload("approach_links.gd")
const VISOR_LIFT := .57 # echo_hud projects walking points at knee height
const TURN := .30
var index := -1
var remaining := 0.
var _stop := ""
var _target := Vector3.INF
var _landmark := Vector3.INF
var _planned := Vector3.INF
var _origin := Vector3.INF
var _line := PackedVector3Array()
var _tail := PackedFloat32Array()
var _next := 1

func aim(trail, stop: String, target: Vector3, landmark: Vector3, feet: Vector3) -> void:
	_landmark = landmark
	_target = target
	if _stop != stop or _planned.distance_squared_to(target) > .04:
		_stop = stop
		index = trail.stops[stop]
		_build(trail,feet)

func ahead() -> PackedVector3Array:
	var points := _line.slice(_next)
	if not points.is_empty():
		points[-1] = _target
	return points

# Preserve bends, ramp landings and changes of grade. The street graph's
# dense samples along a straight need only one distance and one direction.
func _push(p: Vector3, sills: PackedVector3Array) -> void:
	if not _line.is_empty() and p.distance_squared_to(_line[-1]) < .0001:
		return
	while _line.size() >= 2:
		var to := _line[-1].direction_to(p)
		var previous := _line[-2].direction_to(_line[-1])
		if absf(to.dot(previous)) < .99999 or sills.has(_line[-1]):
			break
		_line.resize(_line.size()-1)
		if p.distance_squared_to(_line[-1]) < .0001:
			return
	_line.append(p)

func _build(trail, feet: Vector3) -> void:
	_origin = feet
	_planned = _target
	_line.clear()
	_next = 1
	var rooms := Rooms.new(trail.frame)
	var walk := _walk(trail,feet,rooms)
	for p: Vector3 in walk:
		_push(p,rooms.sills)
	if _line.is_empty():
		return
	if _line.size()==1:
		_line.append(_target)
	_tail.resize(_line.size())
	_tail[-1] = 0.
	for i in range(_line.size()-2,-1,-1):
		_tail[i] = _tail[i+1]+_line[i].distance_to(_line[i+1])

# The public graph links both doors through a house centre. Do not use a
# controlled house as a shortcut, even when a passing resident has opened
# it. Only a crossing needs a second search, over the same sampled streets.
func _street(trail, source: int, rooms: Rooms) -> PackedVector3Array:
	var graph: AStar3D = trail.guide
	var road := graph.get_point_path(source,index)
	var blocked: Array[int] = []
	var crossing := false
	for id: String in rooms.controlled:
		var centre: int = trail.stops[id]
		if centre != source and centre != index:
			blocked.append(centre)
			crossing = crossing or road.has(graph.get_point_position(centre))
	if not crossing:
		return road
	var queue: Array[int] = [source]
	var parent: Dictionary[int,int] = {}
	parent[source] = -1
	var cursor := 0
	while cursor < queue.size() and not parent.has(index):
		var here := queue[cursor]
		cursor += 1
		for other in graph.get_point_connections(here):
			if other in blocked or parent.has(other) or graph.is_point_disabled(other):
				continue
			parent[other] = here
			queue.append(other)
	road.clear()
	var back := index
	while parent.has(back):
		road.append(graph.get_point_position(back))
		back = parent[back]
	road.reverse()
	return road

func _walk(trail, feet: Vector3, rooms: Rooms) -> PackedVector3Array:
	var home := rooms.room_at(feet,.25)
	var house := _stop if Site.BUILDINGS.has(_stop) else ""
	if house != "" and rooms.room_at(feet,Rooms.PORCH-Rooms.D) == house:
		return rooms.join(house,feet,_target)
	var start := PackedVector3Array([feet])
	var bay := Links.bay(feet)
	if home == "" and bay != "":
		start = Links.outward(bay,feet)
		if start.is_empty():
			return start
	# Starting in a room forces the graph to choose a real exit. A nearby
	# street behind the back wall is never the walker's first graph node.
	var source: int = trail.stops[home] if home != "" else trail.nearest(start[-1])
	var road := _street(trail,source,rooms)
	if road.is_empty() or absf(road[0].y-start[-1].y) > .95:
		return PackedVector3Array()
	if home == "" and bay == "":
		home = rooms.room_at(road[0],.25)
	if home != "" and home == house:
		return rooms.join(house,feet,_target)
	# Trim the public centre-to-centre path at its actual street mouths.
	# This avoids entering the middle of a room only to double back to a
	# fixture near the door, and works for either bearing of a corner shop.
	var first := 0
	var last := road.size()-1
	if home != "":
		while first < last and rooms.room_at(road[first],.62)==home:
			first += 1
		start = rooms.join(home,feet,road[first])
	if house != "":
		while last > first and rooms.room_at(road[last],.62)==house:
			last -= 1
	var finish: PackedVector3Array
	if house != "":
		finish = rooms.join(house,road[last],_target)
	else:
		finish = Links.outward(_stop,_target)
		if home == "" and source == index and not finish.is_empty():
			var direct := Links.truncate(finish,feet)
			if not direct.is_empty():
				direct.reverse()
				return direct
			direct = Links.truncate(start,_target)
			if not direct.is_empty():
				return direct
		finish.reverse()
	if start.is_empty() or finish.is_empty():
		return PackedVector3Array()
	start.append_array(road.slice(first,last+1))
	start.append_array(finish)
	return start

func advance(trail, feet: Vector3) -> Vector3:
	remaining = 0.
	if _line.is_empty():
		if feet.distance_squared_to(_origin) < .25:
			return Vector3.INF
		_build(trail,feet)
	else:
		var projection := Geometry3D.get_closest_point_to_segment(feet,_line[_next-1],_line[_next])
		if feet.distance_squared_to(projection) > 1.44 and feet.distance_squared_to(_origin) > .25:
			_build(trail,feet)
	if _line.is_empty():
		return Vector3.INF
	while _next < _line.size()-1:
		# A walker can round a bend without touching its exact centre.
		var on_exit := Geometry3D.get_closest_point_to_segment(feet,_line[_next],_line[_next+1])
		if feet.distance_squared_to(on_exit) >= TURN*TURN:
			break
		_next += 1
	var final := _next == _line.size()-1
	var point := _target if final else _line[_next]
	remaining = feet.distance_to(point)+_tail[_next]
	if not final:
		# A guide or a counter may move slightly between route updates.
		remaining += _line[-2].distance_to(_target)-_line[-2].distance_to(_line[-1])
	elif remaining < .62 and absf(feet.y-_target.y) < .32:
		# Let the existing visor point at the clasp/face without moving the
		# standing destination into the object. Only the owner knows reach.
		return _landmark-Vector3.UP*VISOR_LIFT
	return feet.move_toward(point,6.)
