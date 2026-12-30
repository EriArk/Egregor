# SPDX-License-Identifier: GPL-3.0-or-later
extends RefCounted
## Optional call from the biostation's existing once-per-second crew sync.
const Archivist = preload("archivist.gd")
const Shift = Archivist.Shift
const GROUP := "archive_connection"
# Station-local feet on the outer edges of the two permanent pier slabs.
# Clear of the 03–05 arrows, both ticket desks and Reed's moving ramp.
const TO_ARCHIVE := Vector3(3.39, 0., -7.86)
const TO_ORCHARD := Vector3(-3.74, 0., 7.69)


static func sync(room, world) -> void:
	var row := Shift.at(world, Shift.CHANGE)
	var group: Node3D = room.crew_groups.get(GROUP)
	if group:
		var waiting: Archivist = group.get_child(0) as Archivist
		if waiting.matches(row):
			return
		room.release_team(group)
		room.crew_groups.erase(GROUP)
	if row.is_empty():
		return
	# Being on the first boat's arrival platform doesn't reserve the next one.
	# Reuse the room's cleanup for changes of berth, profile and scene.
	group = Node3D.new()
	room.add_child(group)
	room.crew_groups[GROUP] = group
	var rider := Archivist.new()
	group.add_child(rider)
	rider.dress(world, row)
	rider.position = TO_ARCHIVE if row.until == 0 else TO_ORCHARD
	rider.rotation.y = 1.08 if row.until == 0 else -1.98
	rider.reset_physics_interpolation()
