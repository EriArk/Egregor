# SPDX-License-Identifier: GPL-3.0-or-later
extends RefCounted
## PilotDeeds probe. Read the local instruments again at the point of use.
## Never accept a catch, a district, a reward or a completion flag from UI.
const Routes = preload("routes.gd")
const Identity = preload("../pilot_deeds/identity.gd")
const Duty = preload("../registry/duty.gd")
const Catch = preload("../shore_catch.gd")


static func context(h, berth: int) -> Array:
	if not Routes.CONTACT.has(berth) or not h.outside or h.paused or h.riding or h.transit_locked \
			or h.suspended_for_focus or not h.walker.stationary or h.walker.seated or not h.store.recall.is_empty() \
			or h.training.lesson != "" or h.training.voyage or h.day.trial.active() \
			or h.flight.mode != h.flight.Mode.BERTH or h.visit_berth() != berth \
			or h.flight.Regions.BERTH_CONTACT[berth] != Routes.CONTACT[berth] \
			or not h.flight.fishing_spots.has(berth):
		return []
	var pier: Vector3 = h.flight.to_global(h.flight.fishing_spots[berth])
	var foot: Vector3 = h.walker.global_position
	if not foot.is_finite() or not pier.is_finite() or foot.distance_to(pier) >= 2.6:
		return []
	var stamp := Identity.local(h)
	if stamp.is_empty():
		return []
	var p = h.store.pilot
	if not p.course.graduated or p.gear.in_range() or Duty.current(p.world) != p.career \
			or not p.world.districts.has(Routes.CONTACT[berth]):
		return []
	return stamp


static func fresh(fish: Dictionary, berth: int, reach: float, distance: float, owned: Array) -> bool:
	if not is_finite(distance) or distance < 0.0 or distance >= 1.2 or not Catch.valid_stock([fish]) \
			or fish.site != berth or fish.place != "bag" or fish.species != Catch.species_at(berth, reach):
		return false
	for kept: Dictionary in owned:
		if kept.id == fish.id:
			return false
	return true


static func sample(h, scope: String, subject: Variant) -> Dictionary:
	if scope != "lifeline" or not subject is String:
		return {}
	var id := Routes.job(subject)
	if id.is_empty():
		return {}
	var berth := Routes.site(subject)
	var stamp := context(h, berth)
	if stamp.is_empty():
		return {}
	var p = h.store.pilot
	var w = p.world
	if Routes.current(w.record.marks, id) != subject or not Routes.admitted(p.career, id) \
			or not Routes.ordered(w.record.marks):
		return {}
	var fish := ""
	if Routes.BANDS.has(subject):
		var cast = h.fishing
		if cast.phase != cast.Phase.LANDED or cast.choice != cast.Choice.RELEASE \
				or not fresh(cast.specimen, berth, cast.reach, cast.fight.distance, h.store.fish) \
				or not h.lifeline.landed(h, subject, stamp):
			return {}
		fish = cast.specimen.id
	elif not h.lifeline.reading(h, subject, stamp):
		return {}
	var benefit := Routes.benefit(subject)
	var prior := -1
	if not benefit.is_empty():
		var town: Dictionary = w.life.towns.get(str(benefit.site), {"habitat": 90, "comfort": 70})
		prior = town[benefit.field]
	return {"at": w.now, "prior": prior, "fish": fish, "stamp": stamp, "step": subject}


static func collect(h, scope: String, subject: Variant, old: Dictionary, out) -> bool:
	if scope != "lifeline" or not subject is String or old.get("step") != subject:
		return false
	var effect := Routes.benefit(subject)
	if context(h, Routes.site(subject)) != old.stamp:
		return false
	var w = h.flight.avionics.world
	var id := Routes.job(subject)
	var marks: Dictionary = w.record.marks
	if w.now != old.at or marks.get(Routes.PREFIX + subject, -1) != old.at \
			or not Routes.ordered(marks) or not Routes.admitted(h.store.pilot.career, id):
		return false
	var steps: Array = Routes.CASES[id][2]
	var next := steps.find(subject) + 1
	if Routes.current(marks, id) != (steps[next] if next < steps.size() else ""):
		return false
	if Routes.BANDS.has(subject):
		if old.fish.is_empty() or not h.fishing.specimen.is_empty() \
				or h.fishing.phase != h.fishing.Phase.LANDED or h.fishing.choice != h.fishing.Choice.RELEASE \
				or not h.lifeline.released(subject, old.fish, old.stamp):
			return false
	elif not h.lifeline.reading(h, subject, old.stamp):
		return false
	if effect.is_empty():
		return true
	var town: Dictionary = w.life.towns.get(str(effect.site), {})
	if town.get(effect.field, -1) != mini(100, old.prior + effect.gain):
		return false
	out.earn(Routes.CASES[id][1], Routes.PREFIX + id)
	return true
