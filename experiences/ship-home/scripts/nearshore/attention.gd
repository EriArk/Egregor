# SPDX-License-Identifier: GPL-3.0-or-later
extends RefCounted
## Day owns the visit, input and station prefix. Keep no selection between
## the prompt and the second read on use, even at the same pair of feet.
const Recess = preload("../campus_break/recess.gd")
const Passing = preload("../threshold_life/people/passing.gd")
const EYE := Vector3.UP * 1.12
const CENTRE := .990268 # cos(8 degrees)
const TIE := .00137 # about three degrees next to the optical axis


class Choice:
	var id: String
	var stand: Vector3
	var focus: Vector3
	var speaker: Node3D
	var score: float

	func _init(key: String, at: Vector3, look: Vector3, squared: float, who: Node3D = null) -> void:
		id = key
		stand = at
		focus = look
		speaker = who
		score = -squared


static func pick(day: RefCounted, isle, feet: Vector3, towards: String = "") -> String:
	if not day or not day.pilot or not is_instance_valid(isle) or day._ward != isle.get_instance_id() \
			or not feet.is_finite():
		return ""
	var shore: Node3D = isle.origin
	if not is_instance_valid(shore) or not shore.is_inside_tree() or shore.is_queued_for_deletion():
		return ""
	var local := shore.to_local(feet)
	var course = day.pilot.course
	var fixtures = day.fixtures
	var admission = day.get("admission")
	var choices: Array[Choice] = []
	for id: String in day._cast:
		var who: Node3D = day._cast[id]
		if not is_instance_valid(who) or who.is_queued_for_deletion() or not who.is_visible_in_tree() \
				or not shore.is_ancestor_of(who):
			continue
		var at := who.global_position
		var d := feet.distance_squared_to(at)
		if not is_finite(d) or d >= day.TALK_RANGE * day.TALK_RANGE or absf(feet.y-at.y) >= 1. or _locked(admission,id):
			continue
		if id in Recess.STUDENTS and (not Recess._open(id,course) or not isle.trail \
				or who.get_meta("wanderer",false) != true or who.get_meta("traveller","") != Recess.Roster.local(id).identity \
				or shore.to_local(at).distance_squared_to(isle.trail.staff(id)) >= .8 * .8):
			continue
		choices.append(Choice.new(id,at,at+Vector3.UP*.86,d,who))
	for id: String in fixtures.objects:
		if not fixtures.available(id,local,course):
			continue
		if (id == "mirror" and _locked(admission,"dorm")) \
				or (_locked(admission,"smith") and fixtures.Tryout.PANELS.has(id)):
			continue
		var at: Vector3 = fixtures.objects[id].at
		choices.append(Choice.new(id,shore.to_global(at),shore.to_global(fixtures.focus(id)),local.distance_squared_to(at)))
	for id: String in Recess.SPOTS:
		var d := Recess.distance(id,local)
		if not is_finite(d) or not Recess._open(id,course):
			continue
		var spot: Dictionary = Recess.SPOTS[id]
		if _locked(admission,spot.place):
			continue
		var at: Vector3 = Recess.Site.frame(spot.place) * spot.feet
		choices.append(Choice.new(id,shore.to_global(at),shore.to_global(Recess.focus(id)),d))
	if choices.is_empty():
		return ""
	var walker = day.h.walker
	if not walker:
		return ""
	if choices.size() > 1:
		_rank(choices,feet,towards,walker.get("camera") as Camera3D)
	return _visible(choices,shore,feet,walker)


static func _locked(admission, place: String) -> bool:
	return admission != null and admission.locks.has(place) and not admission.granted(place)


static func _rank(choices: Array[Choice], feet: Vector3, towards: String, camera: Camera3D) -> void:
	var live := is_instance_valid(camera) and camera.is_inside_tree() and camera.is_current()
	var view := camera.get_camera_transform() if live else Transform3D.IDENTITY
	var forward := -view.basis.z
	for item in choices:
		var preferred := item.id == towards
		if preferred:
			item.score = 1.
		# A chase camera can see neighbours between its boom and the walker.
		if not live or (item.focus-feet).dot(forward.slide(Vector3.UP)) < -.05:
			continue
		var aim := forward.dot(view.origin.direction_to(item.focus))
		if item.speaker and item.speaker.has_method("portrait_height"):
			var height: float = item.speaker.call("portrait_height")
			var eyes := item.stand + Vector3.UP * height
			aim = maxf(aim,forward.dot(view.origin.direction_to(eyes)))
		if aim >= CENTRE:
			item.score = 2. + aim + (TIE if preferred else 0.)


static func _visible(choices: Array[Choice], shore: Node3D, feet: Vector3, walker) -> String:
	var space := shore.get_world_3d().direct_space_state
	var ray := PhysicsRayQueryParameters3D.new()
	ray.from = feet + EYE
	ray.collision_mask = 7 | Passing.SOLIDS # As at the gangway, without the crowd layer.
	ray.hit_from_inside = true
	if walker is CollisionObject3D:
		ray.exclude = [walker.get_rid()]
	while not choices.is_empty():
		# Most visits need just the first choice. Keep the old order on
		# exact ties (staff, fixtures, then break spots), including retries.
		var best := 0
		for i in range(1,choices.size()):
			if choices[i].score > choices[best].score:
				best = i
		var item: Choice = choices.pop_at(best)
		# Reach the public side as well as the handle. The spring arm may
		# see over a partition that the walker cannot operate through.
		var side := item.stand + EYE
		if not item.speaker and not side.is_equal_approx(item.focus) and not side.is_equal_approx(ray.from):
			ray.to = side
			if not space.intersect_ray(ray).is_empty():
				continue
		ray.to = item.focus
		if ray.from.is_equal_approx(ray.to):
			return item.id
		var hit := space.intersect_ray(ray)
		if hit.is_empty() or (item.speaker and hit.collider == item.speaker):
			return item.id
		if not item.speaker and _face(hit,item.focus,side):
			return item.id
	return ""


# A locker handle, the clothes rail and industrial displays are inset in
# their collision boxes. Only the hit shape may contain the focus. The same
# static body can also own the entire wall and every other counter.
static func _face(hit: Dictionary, focus: Vector3, side: Vector3) -> bool:
	var body := hit.collider as StaticBody3D
	if not body or (side-hit.position).dot(hit.normal) <= 0.:
		return false
	var part := body.shape_owner_get_owner(body.shape_find_owner(hit.shape)) as CollisionShape3D
	if not part or not part.shape is BoxShape3D:
		return false
	var extent := (part.shape as BoxShape3D).size * .5
	var outside := part.to_local(focus).abs() - extent
	return outside[outside.max_axis_index()] <= .001
