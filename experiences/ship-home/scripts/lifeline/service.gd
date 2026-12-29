# SPDX-License-Identifier: GPL-3.0-or-later
extends RefCounted
## The pier, instrument and current cast live for one visit. Only completed
## observations are durable. No inventory, contracts or fare requests here.
const Deeds = preload("../pilot_deeds/deeds.gd")
const Proof = preload("proof.gd")
const Routes = Proof.Routes
const Station = preload("station.gd")
var berth := -1
var step := ""
var station: Station
var _stamp := []
var _splash := {}
var _taking := false
var _released := ""


func enter(h) -> void:
	berth = h.visit_berth()
	_stamp = Proof.context(h, berth)


func present(h) -> bool:
	return not _stamp.is_empty() and Proof.context(h, berth) == _stamp


func cancel(h) -> void:
	if station:
		station.stow(h.fishing)
		station = null
	step = ""
	_splash = {}


func leave(h) -> void:
	cancel(h)
	_stamp = []
	berth = -1


func begin(h, id: String) -> bool:
	var rod = h.fishing
	if not present(h) or step != "" or rod.phase not in [rod.Phase.READY, rod.Phase.MISSED]:
		return false
	var pilot = h.store.pilot
	if not Routes.admitted(pilot.career, id):
		return false
	var next := Routes.current(pilot.world.record.marks, id)
	if next == "" or Routes.site(next) != berth:
		return false
	step = next
	if Routes.BUOYS.has(step):
		station = Station.new()
		station.deploy(h, step)
	return true


# Called only when the physical cast reaches the water, before the bite.
# The actual splash and the new specimen must survive until the release choice.
func splash(rod, destination: Vector3) -> void:
	_splash = {}
	if not Routes.BANDS.has(step) or rod.phase != rod.Phase.CAST or not present(rod.home):
		return
	var foot: Vector3 = rod.walker.global_position
	var hit: Vector3 = rod.to_global(destination)
	var front: Vector3 = rod.direction
	var local := Vector3((hit - foot).dot(Vector3.UP.cross(front)), hit.y - rod.water_y, (hit - foot).dot(front))
	if Routes.hit(step, local, rod.reach, rod.specimen.species):
		_splash = {"fish": rod.specimen.duplicate(), "point": local, "reach": rod.reach, "foot": foot}


func matches(rod) -> bool:
	return not _splash.is_empty() and rod.specimen == _splash.fish and rod.reach == _splash.reach \
			and rod.walker.global_position.distance_to(_splash.foot) < 0.15 \
			and Routes.hit(step, _splash.point, rod.reach, rod.specimen.species)


func landed(h, key: String, stamp: Array) -> bool:
	return _taking and key == step and stamp == _stamp and matches(h.fishing)


func released(key: String, fish: String, stamp: Array) -> bool:
	return _taking and key == step and stamp == _stamp and fish == _released and fish == _splash.fish.id


func reading(h, key: String, stamp: Array) -> bool:
	var rod = h.fishing
	return _taking and key == step and stamp == _stamp and station != null \
			and rod.phase in [rod.Phase.READY, rod.Phase.MISSED] and station.verified(h, key)


# One synchronous write. On rejection restore just this step, the original
# district value (including an absent town) and the still-landed specimen.
func finish(h) -> Dictionary:
	if _taking or step == "" or not present(h):
		return {}
	_taking = true
	var deed = Deeds.watch(h, "lifeline", step)
	if not deed.watching():
		_taking = false
		return {}
	var w = h.flight.avionics.world
	var marks: Dictionary = w.record.marks
	var stream := Routes.PREFIX + step
	var effect := Routes.benefit(step)
	var town := {}
	var existed := false
	var before := -1
	var after := -1
	if not effect.is_empty():
		existed = w.life.towns.has(str(effect.site))
		town = w.life.town(effect.site)
		before = town[effect.field]
		after = mini(100, before + effect.gain)
		town[effect.field] = after
	var fish: Dictionary = h.fishing.specimen
	if Routes.BANDS.has(step):
		_released = fish.id
		h.fishing.specimen = {}
	marks[stream] = w.now
	var ok: bool = deed.save()
	_taking = false
	_released = ""
	if not ok:
		marks.erase(stream)
		if not effect.is_empty():
			if existed:
				town[effect.field] = before
			else:
				w.life.towns.erase(str(effect.site))
		if Routes.BANDS.has(step):
			h.fishing.specimen = fish
		return {}
	var id := Routes.job(step)
	var result := {"job": id, "next": Routes.current(marks, id), "before": before, "after": after,
			"changes": deed.changes, "step": step}
	cancel(h)
	return result
