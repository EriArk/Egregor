# SPDX-License-Identifier: GPL-3.0-or-later
extends RefCounted
## The visitor walks to a stance. The local coach owns the actual aim,
## equipment, carrier motion and evidence once the exercise is playable.


static func resolve(day, isle, page: Dictionary, feet: Vector3, nearby: String) -> Dictionary:
	var field: Dictionary = isle.field
	var root: Node3D = field.get("root")
	if not is_instance_valid(root) or root.is_queued_for_deletion() or root.get_parent() != isle.origin:
		return {}
	if page.chapter == "arms":
		var weapons = day.h.weapons
		var row: Dictionary = weapons.range_target()
		if row.is_empty() or row.phase != page.goal or row.place not in ["range","ring"]:
			return {}
		# The gun can be borrowed at any painted line. For a blade, walking
		# onto the broad mat is not yet close enough to reach the cuff.
		row.available = weapons._isle == isle and weapons._pilot == day.pilot and weapons._at == row.place \
				and day.h.walker.is_on_floor() and weapons.Drill.station_at(row.place,feet) \
				and (row.place == "range" or weapons.Drill.at_guard(feet))
		return row
	if not day.pilot.course.completed("reach") or day.suit.quiet():
		return {}
	return _court(day,isle,page.id,feet,nearby)


static func _court(day, isle, event: String, feet: Vector3, nearby: String) -> Dictionary:
	var lesson = day.suit
	var w = day.h.walker
	var p: Dictionary = isle.field.points
	var live: bool = lesson._isle == isle and lesson._pilot == day.pilot and lesson.track.valid()
	if live and (lesson._replay or not lesson.example.id.is_empty()):
		return {}
	var here: bool = live and lesson._place == "court"
	var free: bool = live and w.field_controls and not w.require_neutral and not w.diving \
			and not w.pad_overlay and lesson._free()
	var use: bool = free and nearby.is_empty() and w.parkour.mode == "" and not day.h.foot.ability_held
	var floor_contact: bool = w.is_on_floor()
	var stand: Vector3 = p.start
	var look: Vector3 = p.start
	var ready := false
	match event:
		"equip":
			ready = (use and lesson._context() == "equip") \
					or (here and free and nearby == day.PREFIX + "court" and lesson._at_tavi())
		"jump","dash":
			if free and lesson.on_strip():
				ready = floor_contact if event == "jump" else not floor_contact and not w.parkour.dash_used
		"grapple":
			# Never use the hub itself as a destination for feet. Practice
			# already tested the camera and hand rays this physics tick.
			look = p.anchor
			ready = here and (lesson.track.hooked or (use and lesson._pointing \
					and not w.motor.crouched and lesson._context() == "grapple"))
		"boots","invert":
			var attached: bool = here and lesson.track.locked
			stand = p.reverse if attached else p.boots
			look = stand
			ready = attached or (here and use and lesson._context() == "boots" and lesson.track.boot_entry())
		"glide","touchdown":
			# Only the coach asks for a return to the mat, e.g. after
			# walking up the ramp. A real flight can start on either side.
			var airborne: bool = here and (lesson.track.locked or lesson.evidence.approaching())
			var reset: bool = here and not airborne and lesson.Coach.target(event,feet,false,false,floor_contact) == "catch_mat"
			stand = p.landing if airborne else p.catch_mat
			look = p.catch_mat if reset else p.landing
			ready = airborne or (here and free and lesson.outfit.wearing(w) and not reset)
		_:
			return {}
	return {"place":"court","phase":event,"stand":stand,"look":look,"available":ready}
