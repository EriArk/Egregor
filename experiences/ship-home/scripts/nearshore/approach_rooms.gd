# SPDX-License-Identifier: GPL-3.0-or-later
extends RefCounted
## Doorways and the aisle on either side of a street. Only the two rooms
## at the ends of a route need a survey. All calculations use room metres.
const Site = preload("site.gd")
const Walls = preload("../nearshore_arch/walls.gd")
const D := Walls.DEPTH
const PORCH := D+1.46
const INSTRUMENTS := {
	"clinic": ^"Clinic/NearshoreIntake",
	"lab": ^"ShoreInstruments/NearshoreFenlo",
	"magic": ^"ShoreInstruments/NearshoreNevi",
}
var frames: Dictionary[String,Transform3D] = {}
var sills := PackedVector3Array()
var controlled: Array[String] = []
var _houses: Dictionary[String,Node3D] = {}
var _island: Node3D
var _boxes: Array[AABB] = []
var _local: Array[Transform3D] = []

func _init(shore: Node3D) -> void:
	_island = shore
	for id: String in Site.BUILDINGS:
		var room: Node3D
		if is_instance_valid(shore):
			room = shore.get_node_or_null(NodePath("Nearshore"+id.to_pascal_case())) as Node3D
		if room and not room.is_queued_for_deletion():
			_houses[id] = room
			frames[id] = room.transform
			if room.has_node(^"EntryLock"):
				controlled.append(id)
		else:
			frames[id] = Site.frame(id)

func room_at(p: Vector3, margin := .0) -> String:
	for id: String in frames:
		var q := frames[id].affine_inverse()*p
		if absf(q.y) < .85 and maxf(absf(q.x),absf(q.z)) < D+margin:
			return id
	return ""

# Keep the orientation of an instrument. The scanner's diagonal back plate
# would cover the standing position if reduced to a room-aligned envelope.
func _box(pose: Transform3D, size: Vector3) -> void:
	var bounds := pose*AABB(-size*.5,size)
	if bounds.end.y < .18 or bounds.position.y > 1.30:
		return
	if absf(pose.basis.y.y) < .999:
		pose = Transform3D(Basis.IDENTITY,bounds.get_center())
		size = bounds.size
	var half := Vector3(size.x*.5+.25,5.,size.z*.5+.25)
	_local.append(pose.affine_inverse())
	_boxes.append(AABB(-half,half*2.))

func _read(room: Node3D, inverse: Transform3D) -> void:
	if not is_instance_valid(room):
		return
	var body := room.get_node_or_null(^"Joinery") as StaticBody3D
	if not body or not body.collision_layer:
		return
	var pose := inverse*room.transform*body.transform
	for node in body.get_children():
		var solid := node as CollisionShape3D
		if solid and not solid.disabled and solid.shape is BoxShape3D:
			_box(pose*solid.transform,(solid.shape as BoxShape3D).size)

func _walls(id: String) -> void:
	_boxes.clear()
	_local.clear()
	var inverse := frames[id].affine_inverse()
	_read(_houses.get(id),inverse)
	if _boxes.is_empty():
		# Charts without mounted scenery still have the two authored locks.
		for i in 4:
			var facing := Basis(Vector3.UP,i*PI*.5)
			var gap := Walls.opening(i)-.195 if i<2 else 0.
			for side: float in [-1.,1.]:
				var at := Vector3(side*(D+gap)*.5,1.,D)
				_box(Transform3D(facing,facing*at),Vector3(D-gap,2.,.39))
	if INSTRUMENTS.has(id) and is_instance_valid(_island):
		_read(_island.get_node_or_null(INSTRUMENTS[id]) as Node3D,inverse)

func _clear(a: Vector3, b: Vector3) -> bool:
	for i in _boxes.size():
		var start := _local[i]*a
		var end := _local[i]*b
		if _boxes[i].has_point(start) or _boxes[i].intersects_segment(start,end) != null:
			return false
	return true

static func _inside(p: Vector3) -> bool:
	return maxf(absf(p.x),absf(p.z)) < D

func _aisle(a: Vector3, b: Vector3, main: Vector3, gallery: Vector3) -> PackedVector3Array:
	var outside := not _inside(a) and not _inside(b)
	if not outside and _inside(a)==_inside(b) and _clear(a,b):
		return PackedVector3Array([a,b])
	# Only the centres of the +Z and +X locks may join inside and outside.
	# The perimeter also gives a walker behind the house a way to the door.
	var points := PackedVector3Array([a,b,main,gallery,Vector3.ZERO])
	for p: Vector3 in [a,b]:
		if _inside(p):
			points.append(Vector3(p.x,0,0))
			points.append(Vector3(0,0,p.z))
	if not _inside(a) or not _inside(b):
		for i in 4:
			var turn := Basis(Vector3.UP,i*PI*.5)
			points.append(turn*Vector3(PORCH,0,PORCH))
			if i<2:
				points.append(turn.z*PORCH)
	var aisles := AStar3D.new()
	var half := Vector3(D-.02,2.,D-.02)
	var interior := AABB(-half,half*2.)
	for i in points.size():
		aisles.add_point(i,points[i])
		for j in i:
			if outside and interior.intersects_segment(points[i],points[j]) != null:
				continue
			if i not in [2,3] and j not in [2,3] and _inside(points[i]) != _inside(points[j]):
				continue
			if _clear(points[i],points[j]):
				aisles.connect_points(i,j)
	return aisles.get_point_path(0,1)

func join(id: String, start: Vector3, end: Vector3) -> PackedVector3Array:
	var room := frames[id]
	var inverse := room.affine_inverse()
	var a := inverse*start
	var b := inverse*end
	if maxf(absf(a.y),absf(b.y)) >= .85:
		return PackedVector3Array()
	_walls(id)
	var main := Vector3.BACK*D
	var gallery := Vector3.RIGHT*D
	if id in controlled:
		var lock := _houses[id].get_node(^"EntryLock") as Node3D
		var front := lock.get_node_or_null(^"Main") as Node3D
		var side := lock.get_node_or_null(^"Gallery") as Node3D
		if not front or not side:
			return PackedVector3Array()
		main = lock.transform*front.position
		gallery = lock.transform*side.position
	sills.append(room*main)
	sills.append(room*gallery)
	var path := _aisle(a,b,main,gallery)
	for i in path.size():
		path[i] = room*path[i]
	return path
