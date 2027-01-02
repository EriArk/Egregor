# SPDX-License-Identifier: GPL-3.0-or-later
extends RefCounted
## Compile local visits only after the last edge of the campus has been laid.
## A post, a walking-graph stop and a seat are three different positions.
const Cast = preload("roster.gd")
const Walk = preload("walk.gd")
const Shipwright = preload("shipwright.gd")
const Shift = preload("shift.gd")
const City = preload("rounds_city.gd")
const Service = preload("../passenger_service.gd")
const Channel = preload("../nearshore/channel.gd")
const Site = preload("../nearshore/site.gd")
const Gate = Walk.Gate
var centers: Dictionary[String, Vector3] = {}
var posts: Dictionary[String, Vector3] = {}
var rooms: Dictionary[String, Transform3D] = {}
var paths: Dictionary[String, Walk] = {}
var shifts: Dictionary[String, Shift] = {}
var pier: Walk
var gate := Vector3.ZERO

func build(trail) -> void:
	for id: String in Cast.POSTS:
		if not trail.stops.has(id):
			continue
		centers[id] = trail.nodes[trail.stops[id]].p
		posts[id] = trail.staff(id)
		if Site.BUILDINGS.has(id):
			rooms[id] = Transform3D(Site.frame(id).basis, centers[id])
		var duty := Walk.new()
		duty.stay(id, posts[id], centers[id], "duty", 1.)
		paths[id] = duty
	if posts.has("portal"):
		gate = posts.portal - Gate.Landing.DUTY
		_relief()
	if rooms.has("cafe"):
		_kitchen()
	if centers.has_all(["cafe", "academy", "dorm", "court", "lab"]):
		_class(trail)
	if centers.has("yard"):
		_yard(trail)
	if centers.has_all(["archive", "reception", "council"]):
		_circuit(trail, "chalk", .91, 17., [
			_inside("archive", Vector2(-.71,-2.19), Vector2.UP, "sketch", 38.),
			_inside("reception", Vector2(.16,-2.38), Vector2.UP, "file", 22.),
			_inside("council", Vector2(-1.12,-1.66), Vector2.UP, "report", 32.)])
	if centers.has_all(["portal", "reception", "dorm", "cafe"]):
		_newcomer(trail, "reed", -1.)
		_newcomer(trail, "cinder", 1.)
	if centers.has("quay"):
		pier = _guest_lane(trail)
	if trail.stops.has_all(Site.District.ENTRIES.keys()):
		shifts = City.new().build(trail)

func _inside(id: String, at: Vector2, gaze: Vector2, action: String, seconds: float) -> Dictionary:
	var frame: Transform3D = rooms[id]
	var spot := frame * Vector3(at.x, 0., at.y)
	return {"id":id, "p":spot, "look":spot + frame.basis * Vector3(gaze.x, 0., gaze.y),
			"action":action, "duration":seconds}

func _class(trail) -> void:
	# Two places on the open side of the same bench. Walking ends in the
	# aisle. Only the sit/stand animation moves onto the cushion.
	_circuit(trail, "folio", 1.04, 5., [
		_inside("cafe", Vector2(-1.37,1.13), Vector2.LEFT, "meal", 35.),
		_inside("lab", Vector2(-2.34,1.53), Vector2.LEFT, "measure", 23.),
		_inside("dorm", Vector2(2.53,2.73), Vector2.RIGHT, "read", 39.),
		_inside("academy", Vector2(-1.01,-1.87), Vector2.UP, "study", 35.)])
	# Stand beside Tavi on the west edge of the practice floor. The
	# drill → court → gold ring approach stays open for the whole lesson.
	var pupil := posts.court + Vector3.LEFT * 1.25
	_circuit(trail, "kite", 1.23, 10., [
		_inside("cafe", Vector2(-1.37,.27), Vector2.LEFT, "meal", 32.),
		_inside("academy", Vector2(-1.93,1.83), Vector2.LEFT, "study", 27.),
		{"id":"court", "p":pupil, "look":posts.court, "action":"practice", "duration":39.},
		# Pack at the left end of the clothes rail, clear of the fitting spot.
		_inside("dorm", Vector2(-.51,-2.38), Vector2(.53,-1.), "pack", 45.)])

func _circuit(trail, id: String, speed: float, phase: float, visits: Array) -> void:
	var route := Walk.new()
	route.speed = speed
	route.start = -phase
	for i in visits.size():
		var a: Dictionary = visits[i]
		var b: Dictionary = visits[(i + 1) % visits.size()]
		route.stay(a.id, a.p, a.look, a.action, a.duration)
		_connect(trail, route, a.id, b.id, b.p)
	if route.ready():
		paths[id] = route

func _connect(trail, route: Walk, first: String, last: String, to: Vector3) -> void:
	var road: PackedVector3Array
	if first == "portal" or "reception" not in [first,last]:
		road = trail.route(centers[first], trail.stops[last])
	else:
		# Use the public porch for everyday trips. The shorter side gallery
		# leads straight over both arrival mats, including our own landing.
		var porch := Site.at("awnings")
		road = trail.route(porch, trail.stops[first])
		var out: PackedVector3Array = trail.route(porch, trail.stops[last])
		if road.is_empty() or out.is_empty() or not road[0].is_equal_approx(out[0]):
			route.valid = false
			return
		road.reverse()
		road.append_array(out.slice(1))
	if road.size() < 2 or not road[0].is_equal_approx(centers[first]) or not road[-1].is_equal_approx(centers[last]):
		route.valid = false
		return
	if first == "court" or last == "court":
		# Both class walks use the lane from the north. Turn onto the
		# apron at Tavi's line instead of doubling back from the marker.
		if first == "court":
			road.reverse()
		_turn_at(road, Site.at("drill") + (posts.court - centers.court), Vector3.FORWARD)
		if first == "court":
			road.reverse()
	if first in ["dorm","cafe"]:
		road.reverse()
		_front_aisle(road,rooms[first],route.end)
		road.reverse()
	if last in ["dorm","cafe"]:
		_front_aisle(road,rooms[last],to)
	var path := PackedVector3Array([route.end])
	# Pass on the right. The offset is well inside the 1.6 m shared lane,
	# vanishes at the door centre and never changes the height of a tread.
	for i in road.size():
		var at := road[i]
		var landing: bool = first == "portal" and at.distance_to(gate) < 4.8
		if landing and at.x >= route.end.x:
			continue
		if not landing and i > 0 and i + 1 < road.size():
			var entering := (at - road[i-1]).slide(Vector3.UP)
			var leaving := (road[i+1] - at).slide(Vector3.UP)
			var normal := (entering.normalized() + leaving.normalized()).cross(Vector3.UP)
			at += normal * minf(.16, .23 * minf(entering.length(), leaving.length()))
		path.append(at)
	path.append(to)
	route.walk(last, path)

# Both rooms have a straight approach along local +Z. For furniture beside
# that door, turn *inside* the jamb instead of doubling back from the room
# centre across the captain's bunk. Keep the surveyed lane through the sill.
static func _front_aisle(road: PackedVector3Array, room: Transform3D, stop: Vector3) -> void:
	var local := room.affine_inverse() * stop
	if local.z < 2. or local.z > 3.25:
		return
	_turn_at(road, room.origin + room.basis.z * local.z, room.basis.z)

static func _turn_at(road: PackedVector3Array, turn: Vector3, approach: Vector3) -> void:
	for i in range(road.size()-1,0,-1):
		if (road[i-1]-turn).dot(approach) < 0.:
			continue
		if Geometry3D.get_closest_point_to_segment(turn,road[i-1],road[i]).is_equal_approx(turn):
			road.resize(i+1)
			road[i] = turn
		return

func _yard(trail) -> void:
	# Keep the public approach to the boarding ramp clear.
	# Work the two sides of Brin's actual slipway and stop before the ship.
	var route := Shipwright.new()
	route.speed = 1.12
	# Stand on Brin's tool side. Leave both the stamped number and the
	# student's marked reading spot in front of the counter clear.
	var bench: Vector3 = posts.yard + Vector3(.74,0,-.90)
	for end_id: String in ["ways", "gantry"]:
		var end := Site.at(end_id)
		var lane: PackedVector3Array = trail.route(end, trail.stops.yard)
		if lane.is_empty() or not lane[0].is_equal_approx(end) or not lane[-1].is_equal_approx(centers.yard):
			continue
		# Peel off the walking line before the junction. The return uses
		# the reverse path, so there is no snap back to the public mark.
		var post := Shipwright.work_post(end_id)
		for i in lane.size():
			var distance := lane[i].distance_to(end)
			if distance >= 2.6:
				break
			lane[i] += (post - end) * (1. - smoothstep(0.,2.6,distance))
		lane[0] = post
		# The last stretch from the ways already runs beside the tool
		# station. Do not walk past it to the reader and double back.
		if end_id == "ways":
			lane[-1] = bench
		else:
			lane.append(bench)
		route.stay("yard", bench, posts.yard, "fit", 24. if end_id == "ways" else 17.)
		route.departures[end_id] = route.length
		var outbound := lane.duplicate()
		outbound.reverse()
		route.walk("yard", outbound)
		route.stay("yard", post, Site.LAST_FLOOR, "check" if end_id == "ways" else "signal", 14.)
		route.walk("yard", lane)
	if route.ready():
		paths.rivet = route

func _relief() -> void:
	var route := Walk.new()
	var edge := gate + Vector3(-1.63,Gate.Landing.RISE,1.72)
	var post := gate + Vector3(-2.77,Gate.Landing.OLD,1.76)
	route.stay("portal", edge, gate + Gate.Landing.SPARE, "welcome", 21.)
	route.walk("portal", PackedVector3Array([edge,post]), .87)
	route.stay("portal", post, posts.portal, "handover", 12.)
	route.walk("portal", PackedVector3Array([post,edge]), .92)
	paths.watch = route

func _kitchen() -> void:
	var room: Transform3D = rooms.cafe
	var oven := room * Vector3(-1.867,0,-1.54)
	var turn := room * Vector3(-.64,0,-1.49)
	var pot := room * Vector3(-.239,0,-2.32)
	var pan := room * Vector3(.529,0,-2.32)
	var route := Walk.new()
	route.speed = .84
	route.stay("cafe", pot, pot - room.basis.z, "stir", 14.)
	route.walk("cafe", PackedVector3Array([pot,pan]))
	route.stay("cafe", pan, pan - room.basis.z, "taste", 6.)
	route.walk("cafe", PackedVector3Array([pan,turn,oven]))
	route.stay("cafe", oven, oven - room.basis.z, "bake", 10.)
	route.walk("cafe", PackedVector3Array([oven,turn,pot]))
	paths.ladle = route

func _newcomer(trail, id: String, side: float) -> void:
	var route := Walk.new()
	route.repeat = false
	route.speed = .97 if side < 0. else 1.09
	var landing := gate + Gate.Landing.SPARE
	route.drop(gate + Gate.GUEST_RELEASE, landing)
	route.stay("portal", landing, posts.portal, "steady", 3.6)
	route.stay("portal", landing, gate + Vector3(-1.63,0,1.72), "thank", 4.)
	route.walk("portal", PackedVector3Array([landing, gate + Vector3(-1.92,.1,.16),
			gate + Vector3(-2.02,.036,.16), gate + Vector3(-2.31,.036,.17),
			gate + Vector3(-2.47,0,.17)]), .86)
	var desk: Vector3 = rooms.reception * Vector3(-1.88,0,.68 + .54 * side)
	_connect(trail, route, "portal", "reception", desk)
	route.stay("reception", desk, posts.reception, "arrive", 21.)
	# The chest is beyond the foot of the bunk. Arrivals alternate well
	# outside this short unpacking stop, even when both stay for a drink.
	var chest: Vector3 = rooms.dorm * Vector3(-2.11,0,3.13)
	_connect(trail, route, "reception", "dorm", chest)
	route.stay("dorm", chest, chest - rooms.dorm.basis.x, "unpack", 26.)
	# Rooms._cafe's red bench, opposite the students and the free place
	# at the long table. Face into the room before lowering onto the seat.
	var aisle: Vector3 = rooms.cafe * Vector3(3.545-Walk.AISLE,0,2.81+.37*side)
	var across: Vector3 = aisle - rooms.cafe.basis.x
	_connect(trail, route, "dorm", "cafe", aisle)
	route.stay("cafe", aisle, across, "rest", 1.)
	route.stay("cafe", aisle, across, "meal", 35., true)
	if route.ready():
		paths[id] = route

func _guest_lane(trail) -> Walk:
	# No calls to pathfinding *from* a visitor to an internal destination.
	# A graph detour inland (or to the ship) is not a guest walkway.
	var pier_at := Channel.PIER
	var quay: Vector3 = centers.quay
	var road: PackedVector3Array = trail.route(pier_at, trail.stops.quay)
	var lane := PackedVector3Array([pier_at + Vector3(-.81,0,-.1), pier_at])
	for at: Vector3 in road:
		var near := Geometry3D.get_closest_point_to_segment(at, pier_at, quay)
		if at.distance_to(near) > 2.35 or absf(at.y - near.y) > .35:
			return null
		if at.distance_to(lane[-1]) > .01:
			lane.append(at)
	if lane.size() < 3 or not lane[-1].is_equal_approx(quay):
		return null
	# Keep the desk and the centre of the public approach available.
	var scales := quay + Vector3(-.64,0,.16)
	lane[-1] = scales
	var route := Walk.new()
	route.repeat = false
	route.speed = 1.03
	var wait := lane[0]
	var way_back := lane.duplicate()
	way_back.reverse()
	route.walk("quay", lane)
	var travel := route.length
	var gauge := scales + Vector3(.19,0,.84)
	if travel * 2. + 30. > Service.SHIFT:
		return null
	# Return before the end of the paid or unpaid assignment. The same
	# person can wait through multiple departures until actually seated.
	while route.length + travel + 66. < Service.SHIFT:
		route.stay("quay", scales, posts.quay, "inspect", 29.)
		route.walk("quay", PackedVector3Array([scales,gauge]), .84)
		route.stay("quay", gauge, pier_at, "signal", 26.)
		route.walk("quay", PackedVector3Array([gauge,scales]), .84)
	route.stay("quay", scales, posts.quay, "inspect", Service.SHIFT - route.length - travel - 3.)
	route.walk("quay", way_back)
	route.stay("quay", wait, wait + Vector3.FORWARD, "return", 3.)
	return route
