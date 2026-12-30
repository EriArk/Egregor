# SPDX-License-Identifier: GPL-3.0-or-later
extends RefCounted
## One explicitly selected house. All public positions are feet in island
## space. Neither a number on the door nor a passing resident grants access.
const Leaves = preload("entry_leaves.gd")
const Walls = Leaves.Walls
const OPEN_AT := 2.35
const NOTICE := 1.84
const CLEAR := .25 + Leaves.DEPTH*.5
const INSET := .86

class Installation extends Node3D:
	var doors: Array[Leaves] = []

var _room: Node3D
var _rooms := {}
var _place := ""
var _entry: Installation
var _company
var _allowed := false


func bind(isle, place: String) -> bool:
	var room: Node3D
	if isle != null and isle.get("rooms") is Dictionary and Leaves.Atelier.TRADES.has(place):
		room = isle.rooms.get(place)
	if not is_instance_valid(room) or room.is_queued_for_deletion() or room.get_parent() != isle.get("origin"):
		return false
	var house := room.get_node_or_null(^"Joinery") as StaticBody3D
	if not house or not house.collision_layer:
		return false
	var entry := room.get_node_or_null(^"EntryLock")
	if entry and (not entry is Installation or entry.is_queued_for_deletion()):
		return false
	if _room == room and _bound():
		return true
	_room = room
	_rooms = isle.rooms
	_place = place
	_company = isle.get("company")
	_allowed = false
	_entry = entry as Installation
	if not _entry:
		_entry = Installation.new()
		_entry.name = "EntryLock"
		for side in 2:
			var door := Leaves.new()
			door.mount(_entry,place,side,house.collision_layer)
			_entry.doors.append(door)
		room.add_child(_entry)
	return true


func _bound() -> bool:
	# Grounds clears this table before the old scenery leaves the tree.
	return is_instance_valid(_room) and not _room.is_queued_for_deletion() and _rooms.get(_place) == _room \
			and is_instance_valid(_entry) and not _entry.is_queued_for_deletion() and _entry.get_parent() == _room


func inside(local_feet: Vector3) -> bool:
	if not _bound() or not local_feet.is_finite():
		return false
	var p := _room.transform.affine_inverse()*local_feet
	# The whole standing capsule must clear the sill on this storey.
	return p.y > -.08 and p.y < .20 and maxf(absf(p.x),absf(p.z)) < Walls.DEPTH-.42


# The street graph approaches along +Z. Only use the service exit when
# already on its apron. Aim through the threshold, not at a closed leaf.
func approach(local_feet: Vector3) -> Vector3:
	if not _bound():
		return Vector3.INF
	var door := _entry.doors[0]
	if local_feet.is_finite():
		var side := _entry.doors[1]
		var p := (_room.transform*side.root.transform).affine_inverse()*local_feet
		if _approaching(side,p) and p.z > -INSET:
			door = side
	return _room.transform*door.root.transform*Vector3(0,0,-INSET)


func close_to(local_feet: Vector3) -> bool:
	if _allowed or not _bound() or not local_feet.is_finite():
		return false
	var room_feet := _room.transform.affine_inverse()*local_feet
	for door in _entry.doors:
		var p := door.root.transform.affine_inverse()*room_feet
		if p.z > 0. and p.z < NOTICE and not door.admitted and _approaching(door,p):
			return true
	return false


# The garden is .16 below the boards. A player below the terrace, above
# the lintel or around the corner must not operate the reader. Stop the
# ray short of the leaves themselves, on the requested side of the sill.
func _approaching(door: Leaves, p: Vector3) -> bool:
	if absf(p.y) > .32 or absf(p.z) > OPEN_AT or absf(p.x) >= door.half-.06:
		return false
	if absf(p.z) <= .19:
		return true
	if not door.root.is_inside_tree():
		return false
	var eye := door.root.to_global(p+Vector3.UP*1.08)
	var target := door.root.to_global(Vector3(0,1.24,signf(p.z)*.17))
	var ray := PhysicsRayQueryParameters3D.create(eye,target,door.layer)
	return door.root.get_world_3d().direct_space_state.intersect_ray(ray).is_empty()


static func _in_sweep(door: Leaves, p: Vector3) -> bool:
	return p.y > -.32 and p.y < Walls.HEAD and absf(p.x) < door.half and absf(p.z) < .53


func step(dt: float, local_feet: Vector3, allowed: bool, plate: String, reduced: bool) -> void:
	if not _bound():
		return
	_allowed = allowed
	var to_room := _room.transform.affine_inverse()
	var feet := to_room*local_feet if local_feet.is_finite() else Vector3.INF
	# Company has already staged its bounded shortlist, including any sidestep.
	var people: Array = []
	if is_instance_valid(_company) and (not feet.is_finite() or feet.length_squared() < 42.*42.):
		people = _company.points()
	for door in _entry.doors:
		var to_sill := door.root.transform.affine_inverse()
		var p := to_sill*feet if feet.is_finite() else Vector3.INF
		# Protect an occupied opening even during a jump. This wider sensor
		# cannot operate a closed door from the other side of a jamb.
		var occupied := door.gap > 0. and _in_sweep(door,p) and absf(p.x) < door.gap+.25
		# Once the body straddles the opening, keep the outgoing side free
		# until its heels clear. An exterior approach cannot set this latch.
		var near := occupied or ((allowed or p.z <= 0.) and _approaching(door,p))
		var exiting := p.z <= 0. and near
		if occupied and door.admitted and p.z < CLEAR+.018:
			exiting = true
		var admitted := allowed or exiting
		var request := admitted and near
		var clearance := absf(p.x)+.32 if admitted and near and _in_sweep(door,p) else 0.
		for person: Dictionary in people:
			var q: Vector3 = to_sill*(to_room*person.position)
			if _in_sweep(door,q):
				clearance = maxf(clearance,absf(q.x)+.32)
				request = true
			elif absf(q.y) < .32 and absf(q.z) < 1.16 and absf(q.x) < door.half-.06:
				request = true
		door.present(maxf(0.,dt),request,clearance,admitted,plate,reduced)
