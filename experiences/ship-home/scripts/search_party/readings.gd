# SPDX-License-Identifier: GPL-3.0-or-later
extends RefCounted
const Traits = preload("res://scripts/pilot_traits/effects.gd")
## Live field signs. Never create animals or restore a transient print from
## a journal entry. Only a player's dated reading survives the visit.
const Trail = preload("trail.gd")
const Case = preload("case.gd")

static func scanner(h) -> bool:
	return h.kit.slot == 1 and h.kit.available() and h.walker.equipment.definition == h.kit.Scanner

static func _clear(h, point: Vector3) -> bool:
	var eye: Vector3 = h.walker.global_position + Vector3.UP * 1.15
	var hit: Dictionary = h.kit.obstruction(eye, point, true)
	return hit.is_empty() or point.distance_to(hit.position) <= .18

static func _mark(land, point: Vector3, forward: Vector3, age: int, kind: String) -> Dictionary:
	var direction := (forward.slide(Vector3.UP)).normalized()
	return {"point":point, "direction":direction, "age":age, "kind":kind,
		"bearing":Trail.bearing(land.global_basis.inverse() * direction)}

static func boots(h, land, route: Trail, entered: int) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	var a = h.flight.avionics
	var elapsed: int = a.world.now - entered
	if elapsed < 0 or elapsed >= Case.PRINT_LIFE: return out
	for step in route.prints:
		var age: int = elapsed + step.before
		if not route.readable(land.weather, a.orbit_time, age, Case.PRINT_LIFE): continue
		var p: Vector3 = step.point
		# Interpolating two valid samples can put a sole under a triangle.
		p.y = land.plan.floor_height(Vector2(p.x, p.z))
		if not p.is_finite(): continue
		out.append(_mark(land, land.to_global(p + Vector3.UP * .024),
			land.global_basis * step.direction, age, "boot"))
	return out

static func animals(h, land, route: Trail) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	var sky: float = h.flight.avionics.orbit_time
	var tracks = land.tracks
	for line in tracks.lines:
		for sign in line:
			if not is_instance_valid(sign) or not sign.is_visible_in_tree(): continue
			var age: float = tracks.clock - sign.stamp
			if not route.readable(land.weather, sky, age, tracks.LIFE): continue
			out.append(_mark(land, sign.mark.global_position, sign.global_basis.z, floori(age), sign.species))
	var hare = h.hare
	if hare.SITE == h.visit_berth() and hare.trail.is_visible_in_tree():
		for mark in hare.tracks.values():
			if not mark.is_visible_in_tree(): continue
			var age: float = hare.track_age(mark)
			if not route.readable(land.weather, sky, age, hare.TRACK_LIFE): continue
			out.append(_mark(land, mark.global_position, hare.global_basis * mark.heading, floori(age), hare.SKU))
	return out

# A scanner reading uses the normal reticle, reach and occlusion. Standing
# beside the same print works with no scanner or lens. Return the actual sign.
static func nearest(h, land, signs: Array[Dictionary]) -> Dictionary:
	var answer := {}
	var reach := INF
	var equipped := scanner(h)
	for mark in signs:
		var p: Vector3 = mark.point + Vector3.UP * .045
		var distance: float = h.walker.global_position.distance_to(p)
		if distance >= reach or distance > h.kit.RANGE: continue
		if distance > 1.9 and (not equipped or h.kit.aim(mark.kind, p, land) == ""): continue
		if not _clear(h, p): continue
		reach = distance
		answer = mark
	return answer

static func _near(h, body: Node3D, spring: Vector3) -> bool:
	if not actor_visible(h, body): return false
	var p := body.global_position + Vector3.UP * .26
	return p.distance_to(spring) <= 7. and p.distance_to(h.walker.global_position) <= Traits.value(Traits.current(h), "biology", "motion_range", 9.) and _clear(h, p)

static func subject(h, land, spring: Vector3) -> String:
	var young := false
	var adult := false
	for animal in land.herd:
		if not animal.has_meta("adult") or not _near(h, animal, spring): continue
		if animal.get_meta("adult", false): adult = true
		else: young = true
	if adult and young: return "family"
	for member in land.flock.members:
		if _near(h, member, spring): return "migrant"
	return "herd-spring"

static func actor_visible(h, actor: Node3D) -> bool:
	return is_instance_valid(actor) and not actor.is_queued_for_deletion() and actor.is_visible_in_tree() and h.is_ancestor_of(actor)

static func observation(h, land, water: bool) -> Array:
	var idx: int = land.rhythm.spring if water else land.rhythm.bower
	var place = land.refuges.sites.get(idx)
	if not actor_visible(h, place) or place.water != water: return []
	var p: Vector3 = place.global_position + Vector3.UP * (.16 if water else 1.92)
	if h.walker.global_position.distance_to(p) > 5.5 or not _clear(h, p): return []
	var what := subject(h, land, p) if water else "rain-bower"
	return [floori(land.rhythm.hour * 60.) % 1440, roundi(land.rhythm.rain * 100.), what]

static func conversation(h, land, route: Trail, actor: Node3D) -> bool:
	if not actor_visible(h, actor) or not land.is_ancestor_of(actor): return false
	if actor.get_meta("traveller", "") != Case.PERSON: return false
	var feet := actor.global_position
	if feet.distance_to(land.to_global(route.person)) > .85: return false
	return h.walker.global_position.distance_to(feet) <= 2.4 and _clear(h, feet + Vector3.UP * 1.05)
