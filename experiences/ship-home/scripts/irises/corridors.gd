# SPDX-License-Identifier: GPL-3.0-or-later
extends RefCounted
## Field-space reservations for the walking routes. The landing grade,
## summit and obstacles are checked independently by the planting survey.
const STRIDE := 8.
const PASSAGE := 1.25
const JUNCTION := Vector3(7.38,.0,.0)
const SEARCH := PASSAGE+.61
var _segments: Dictionary[Vector2i,PackedVector4Array] = {}
var _path
var _accepted
var _town := -1

func bind(field) -> void:
	# FrontierVisit already owns the path. Do not start a search, change
	# steering or hold the host ship. A standalone field has no visit.
	if field is Node and field.get_parent():
		var visit = field.get_parent().get(&"frontier")
		if visit!=null and "descent" in visit and visit.descent:
			_path = visit.descent.path
	refresh(field)

func refresh(field) -> bool:
	var route = _path.trail if field.away and _path and _path.ready() else null
	var town: int = field.town.get_instance_id() if field.town else 0
	if _accepted==route and _town==town:
		return false
	_accepted = route
	_town = town
	_segments.clear()
	if field.overlook:
		_add(PackedVector3Array([JUNCTION])+field.overlook.waypoints)
	if field.portal and field.portal.ready_here:
		_add(PackedVector3Array([JUNCTION])+field.portal.waypoints+PackedVector3Array([field.portal.spot]))
	if field.town:
		_add(field.town.waypoints)
		_add(field.town.to_shop)
	if route:
		# These are precisely the bends used in the lift branch. The
		# other points describe grade changes on the same horizontal run.
		var bends := PackedVector3Array([field.gate])
		for index in route.turns:
			bends.append(route.points[index])
		bends.append(JUNCTION)
		_add(bends)
	return true

func _add(path: PackedVector3Array) -> void:
	for i in range(1,path.size()):
		var a := Vector2(path[i-1].x,path[i-1].z)
		var b := Vector2(path[i].x,path[i].z)
		if a.distance_squared_to(b)<.0001:
			continue
		# Keep indexing linear even on a long diagonal.
		var span := maxi(1,ceili(a.distance_to(b)/STRIDE))
		for j in span:
			var p := a.lerp(b,float(j)/span)
			var q := a.lerp(b,float(j+1)/span)
			var low := Vector2i(((p.min(q)-Vector2.ONE*SEARCH)/STRIDE).floor())
			var high := Vector2i(((p.max(q)+Vector2.ONE*SEARCH)/STRIDE).floor())
			for x in range(low.x,high.x+1):
				for z in range(low.y,high.y+1):
					var key := Vector2i(x,z)
					if not _segments.has(key):
						_segments[key] = PackedVector4Array()
					_segments[key].append(Vector4(p.x,p.y,q.x,q.y))

func clear(p: Vector2, radius: float) -> bool:
	var key := Vector2i((p/STRIDE).floor())
	if _segments.has(key):
		for line in _segments[key]:
			var q := Geometry2D.get_closest_point_to_segment(p,Vector2(line.x,line.y),Vector2(line.z,line.w))
			if p.distance_squared_to(q)<(PASSAGE+radius)*(PASSAGE+radius):
				return false
	return true
