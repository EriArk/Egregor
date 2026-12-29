# SPDX-License-Identifier: GPL-3.0-or-later
extends RefCounted
## Room metres, including the floor points. Only the approach stored on a
## marker is in marker space, as expected by Walker.rest_at.
const TABLE := Vector3(-2.807,0,.711)
const TABLE_LENGTH := 2.576
const TABLE_TOP := .711
const TABLE_END := TABLE.z + TABLE_LENGTH*.5
const STOOL := Vector3(TABLE.x+.027,0,TABLE_END+.421)
const STOOL_WIDTH := .56
const STOOL_YAW := PI
# Household.bench has a cloth pad over a slightly deeper wooden rim.
const CUSHION := .411 + .083*.5
const EDGE := .47*.5
const BED := Vector3(-3.238,0,1.39)
const PILLOW_Z := -.737
const QUILT_TOP := .6785
const BODY_DEPTH := .085


static func pose(place: String) -> Transform3D:
	match place:
		"cafe":
			return Transform3D(Basis(Vector3.UP,STOOL_YAW),STOOL+Vector3.UP*CUSHION)
		"dorm":
			# Like C6, the visual origin is at the soles on the body's axis,
			# above the dressed mattress. Leave the letter on the aisle side.
			var sole := BED+Vector3(-.128,QUILT_TOP+BODY_DEPTH,PILLOW_Z+1.17)
			return Transform3D(Basis(Vector3.FORWARD,Vector3.UP,Vector3.RIGHT),sole)
	return Transform3D.IDENTITY


static func approach(place: String) -> Vector3:
	match place:
		"cafe": return STOOL+Vector3(.90,0,.60)
		"dorm": return BED+Vector3(1.228,0,.04)
	return Vector3.INF


# A floor point for the intermediate step, clear of the furniture even
# with a standing capsule. Pass room.to_global(tread(place)) to Walker.
static func tread(place: String) -> Vector3:
	match place:
		"cafe": return STOOL+Vector3(STOOL_WIDTH*.5+.35,0,.11)
		"dorm": return BED+Vector3(.96,0,.04)
	return Vector3.INF


static func mount(room: Node3D, place: String) -> Marker3D:
	if place not in ["cafe","dorm"] or not is_instance_valid(room) or room.is_queued_for_deletion():
		return null
	var existing := room.get_node_or_null(^"CampusRest")
	if existing:
		if existing is Marker3D and not existing.is_queued_for_deletion() \
				and existing.get_meta("campus",false) == true and existing.get_meta("place","") == place:
			return existing
		return null
	var marker := Marker3D.new()
	marker.name = "CampusRest"
	marker.transform = pose(place)
	marker.set_meta("campus",true)
	marker.set_meta("place",place)
	marker.set_meta("rest","bench" if place=="cafe" else "bed")
	marker.set_meta("approach",marker.transform.affine_inverse()*approach(place))
	if place=="cafe":
		marker.set_meta("seat_edge",EDGE)
	room.add_child(marker)
	return marker
