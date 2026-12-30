# SPDX-License-Identifier: GPL-3.0-or-later
extends RefCounted
## Read the current action, never select it. The caller owns the pin, sight
## test and input. In particular this must not re-enter nearby() or _station().
const Practice = preload("targets_practice.gd")
const Lock = preload("../nearshore_arch/entry_lock.gd")


static func current(day: RefCounted, nearby: String, visit := "") -> Dictionary:
	if not day or not day.ready() or (visit.is_empty() and not day.in_school()) or not day.ashore() \
			or day.opening.busy() or day.desk.resting():
		return {}
	var h = day.h
	var w = h.walker
	if h.closing or h.suspended_for_focus or h.transit_locked or h.paused or h.speech.visible or h.comms.visible \
			or h.flight.remote_helm or h.crew.bridge.guest or h.riding or h.lift_passage.active \
			or not is_instance_valid(w) or w.seated or w.avatar_owner not in ["",day.pilot.profile]:
		return {}
	var isle = day.grounds()
	if not isle or day._ward != isle.get_instance_id() or isle.tram.riding() \
			or isle.trail.frame != isle.origin or not isle.origin.is_inside_tree():
		return {}
	var feet: Vector3 = isle.origin.to_local(w.global_position)
	if not feet.is_finite():
		return {}
	# Day refreshes this page with the accepted course. Do not rebuild the
	# localised book, poll the company or retain objects between visits.
	var c = day.pilot.course
	# A card can point back to a real door or clerk long after graduation.
	# Keep the same visit, ownership and visibility checks as the first trip.
	if not visit.is_empty():
		if not c.completed("settle"):
			return {}
		if visit == "dorm" and day.pilot.has_key(day.admission._plate):
			return _door(day,isle,feet,visit)
		if visit == "reception" and c.completed("pass_claim"):
			return _speaker(day,isle,nearby,visit)
		return {}
	var page: Dictionary = day._page if day._previous == c.get_instance_id() else c.current()
	var event: String = page.get("id","")
	match event:
		"register":
			if h.arrival_identity_resolved:
				return _speaker(day,isle,nearby,"reception")
		"stabilize":
			if not c.examined("scanner_brief"):
				return _speaker(day,isle,nearby,"clinic")
			return _fixture(day,isle,nearby,feet,"clinic","reader")
		"badge","allot","uniform_claim","key_claim","pass_claim":
			if not c.completed("allot"):
				return _speaker(day,isle,nearby,"reception")
			if not c.completed("badge") and not day.pilot.remaining().is_empty():
				return _fixture(day,isle,nearby,feet,"reception","pass_tray")
		"settle":
			if c.completed("badge") and day.pilot.has_key(day.admission._plate):
				return _door(day,isle,feet,"dorm")
		"reach":
			return _door(day,isle,feet,"academy")
		"scan","handoff":
			return _lab(day,isle,nearby,feet)
		"clearance","hull","match_hull","helm","graduate":
			return _yard(day,isle,nearby,event)
		_:
			match page.get("chapter",""):
				"suit","arms":
					var row := Practice.resolve(day,isle,page,feet,nearby)
					if not row.is_empty():
						return _point(row.place,row.phase,row.stand,row.look,row.available)
				"pilot":
					# A pilot may have disembarked between manoeuvres. Once
					# aboard, Deck and Trial own the seat, gate and berth.
					return _yard(day,isle,nearby,event)
	return {}


static func _point(stop: String, id: String, at: Vector3, look: Vector3, ready: bool) -> Dictionary:
	if not at.is_finite() or not look.is_finite():
		return {}
	return {"stop":stop, "id":id, "target":at, "landmark":look, "available":ready}


static func _speaker(day, isle, nearby: String, id: String, stand := Vector3.INF) -> Dictionary:
	# The company retires distant rigs. Its surveyed post survives culling,
	# and only the actor staged for this visit can actually answer.
	var roster = isle.company.rounds
	if not roster or not roster.posts.has(id):
		return {}
	var post: Vector3 = roster.posts[id]
	var who = day._cast.get(id)
	var live: bool = is_instance_valid(who) and not who.is_queued_for_deletion() \
			and who == isle.company.actor(id) and who.is_visible_in_tree() and isle.origin.is_ancestor_of(who)
	if live:
		post = isle.origin.to_local(who.global_position)
	if not stand.is_finite():
		# Leave room for the speaker's capsule on the public aisle side.
		var aisle: Vector3 = roster.centers[id]
		stand = post.move_toward(aisle,day.TALK_RANGE*.55)
		stand.y = aisle.y
	var ready: bool = live and nearby == day.PREFIX+id
	if ready:
		var gap: Vector3 = who.global_position-day.h.walker.global_position
		ready = absf(gap.y) < 1. and gap.length_squared() < day.TALK_RANGE*day.TALK_RANGE
	return _point(id,id,stand,post+Vector3.UP*.86,ready)


static func _fixture(day, isle, nearby: String, feet: Vector3, stop: String, id: String) -> Dictionary:
	var room: Node3D = isle.rooms.get(stop)
	if not is_instance_valid(room) or room.is_queued_for_deletion() or room.get_parent() != isle.origin \
			or not day.fixtures.objects.has(id):
		return {}
	var at: Vector3 = day.fixtures.objects[id].at
	if id == "pass_tray":
		var tray: Node3D = day.admission.tray._display
		if not is_instance_valid(tray) or tray.is_queued_for_deletion() or tray.get_parent() != room \
				or not room.transform.is_equal_approx(day.fixtures._reception):
			return {}
	elif not is_instance_valid(isle.centre.get("root")) or isle.centre.root.get_parent() != isle.origin \
			or isle.centre.root.is_queued_for_deletion() or isle.centre.points.stabilize != at:
		return {}
	var ready: bool = nearby == day.PREFIX+id and day.fixtures.reaches(id,feet)
	if ready and id == "reader":
		ready = day.can_examine(isle)
	return _point(stop,id,at,day.fixtures.focus(id),ready)


static func _door(day, isle, feet: Vector3, stop: String) -> Dictionary:
	var lock: Lock = day.admission.locks.get(stop)
	var room: Node3D = isle.rooms.get(stop)
	if not lock or not day.admission.granted(stop) or not is_instance_valid(room) \
			or room.get_parent() != isle.origin or lock._room != room:
		return {}
	var at := lock.approach(feet)
	if not at.is_finite():
		return {}
	var local := room.transform.affine_inverse()*at
	var door := lock._entry.doors[1 if local.x > local.z else 0]
	# The number plate sits beside the opening, outside the walking line.
	var look := room.transform*door.root.transform*(Vector3.UP*Lock.Leaves.LOCK_Y)
	return _point(stop,stop+"_door",at,look,day.h.walker.is_on_floor() and lock.inside(feet))


static func _lab(day, isle, nearby: String, feet: Vector3) -> Dictionary:
	var study = day.h.study
	var row: Dictionary = study.lab_target()
	if row.is_empty() or not day.admission.granted(row.place):
		return {}
	if row.phase == "locker":
		var key: String = day.Recess.LOCKER
		return _point(row.place,key,row.stand,row.look,nearby == day.PREFIX+key and is_finite(day.Recess.distance(key,feet)))
	if not is_instance_valid(isle.bench.get("root")) or isle.bench.root.is_queued_for_deletion() \
			or isle.bench.root.get_parent() != isle.origin:
		return {}
	# Study has its own higher-priority station and a serial on every ray.
	# Read its live decision. "near" is not a handoff and either unexamined
	# pane can offer a scan. Never expose the identity of the correct pane.
	var station: String = study.station() if study.isle == isle and study.room == "lab" else ""
	if row.phase == "fenlo":
		return _speaker(day,isle,nearby if station.is_empty() else "","lab",row.stand)
	var face := station.get_slice("/",1)
	var action := station.get_slice("/",2)
	var ready := face == "tray" and action == "tray"
	if row.phase == "bench":
		ready = face in ["lamp","loose"] and action in ["read","equip"]
	return _point(row.place,row.phase,row.stand,row.look,ready)


static func _yard(day, isle, nearby: String, event: String) -> Dictionary:
	var p = day.pilot
	var meeting := event in ["clearance","hull","graduate"]
	if not day.parked() or not (day.deck.assigned_at_yard(p) if meeting else day.deck.assigned(p)):
		return {}
	var h = day.h
	var car = h.studio.dock_gate
	var serial: String = isle.slip.gangway_order()
	if not day.boarding.bound(day,car,serial):
		return {}
	if meeting:
		if event == "graduate" and not p.course.ready_to_graduate():
			return {}
		var at_desk: bool = day._in(isle,"yard") and h.walker.is_on_floor()
		var brin := _speaker(day,isle,nearby if at_desk else "","yard")
		if event == "clearance" and not brin.is_empty() and nearby.is_empty() \
				and is_instance_valid(day._cast.get("yard")) and day._cast.yard == isle.company.actor("yard") \
				and day._at_call_box():
			brin.available = true
		return brin
	if not day.yard_lift():
		return {}
	var platform: Vector3 = car.platform.position
	var landing := Vector3(platform.x,car.lower,platform.z)
	var w = h.walker
	var ready: bool = nearby.is_empty() and h.lift_passage.available(car,w.position) \
			and day.deck.at_gangway(p) and day.boarding._reachable(h,car)
	# Calling an empty car from below requires the annulus outside the
	# shaft. Re-evaluate after it descends, without changing the stop.
	if h.lift_passage.call_needed(car,landing):
		ready = ready and (w.position-landing).slide(Vector3.UP).length() >= car.radius+.23
		landing.z += car.radius+.35
	return _point("deck","dock_lift",isle.origin.to_local(h.to_global(landing)),
			isle.origin.to_local(day.boarding.number.global_position),ready)
