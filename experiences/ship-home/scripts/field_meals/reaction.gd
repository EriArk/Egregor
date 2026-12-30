# SPDX-License-Identifier: GPL-3.0-or-later
extends RefCounted
## Transient presentation of one confirmed transfer. No inventory or save hooks.
const Pose := preload("pose.gd")
const Serving := preload("../cookware/serving.gd")
const Food := preload("../galley_food.gd")
const DELAY := .34
var _owner: WeakRef
var _profile: Variant
var _trip: Dictionary
var _slot: int
var _team: String
var _people: Array[Pose] = []
var _dishes: Array[String] = []
var _started := false
var _reduced := false
var _time := 0.


func prepare(camp, home, team: String, dishes: Array) -> bool:
	if not home is Object or not is_instance_valid(home) or team.is_empty() or camp.crew != team \
			or not is_instance_valid(camp.people) or camp.people.get_child_count() != camp.Trip.PEOPLE \
			or not camp.Trip.valid_rations(dishes):
		return false
	if not home.get("flight") or not home.flight.get("avionics") or not home.flight.avionics.get("world"):
		return false
	var expedition = home.flight.avionics.world.get("expedition")
	if not expedition is Dictionary or not expedition.has("slot") or camp.Trip.team_id(expedition) != team:
		return false
	# An isolated desk can have the correct traveller IDs but no SDK models.
	for i in dishes.size():
		var actor := camp.people.get_child(i) as Node3D
		var pose := Pose.new()
		if not actor or not pose.bind(actor, camp.Trip.Plan.member(expedition, i), i):
			return false
		_people.append(pose)
		_dishes.append(dishes[i])
	_owner = weakref(home)
	_profile = home.get("profile")
	_trip = expedition
	_slot = expedition.slot
	_team = team
	return current(camp, home)


func current(camp, home) -> bool:
	if not is_instance_valid(home) or home != _owner.get_ref() or home.get("profile") != _profile \
			or not home.get("outside") or not camp.is_visible_in_tree() or camp.crew != _team \
			or not is_instance_valid(camp.people) or camp.people.get_child_count() != _people.size():
		return false
	# Restoring even the same slot replaces the expedition dictionary.
	if not home.flight or not home.flight.avionics or not home.flight.avionics.world \
			or not is_same(home.flight.avionics.world.expedition, _trip) \
			or _trip.get("phase") not in ["field", "packed"] or _trip.get("slot") != _slot:
		return false
	for i in _people.size():
		if not _people[i].present(camp.people.get_child(i)):
			return false
	return true


func _start(home) -> bool:
	var walker = home.get("walker")
	if not walker is Node3D or not is_instance_valid(walker) or not walker.is_inside_tree():
		return false
	var recipes := {}
	for sku in _dishes:
		if not recipes.has(sku):
			recipes[sku] = Serving.recipe(sku)
			if recipes[sku].is_empty():
				return false
	var prefs = home.get("preferences")
	_reduced = prefs != null and prefs.get("values") is Dictionary and prefs.values.get("Effect intensity", 100) <= 35
	var food := Food.new()
	for i in _people.size():
		var recipe: Dictionary = recipes[_dishes[i]]
		var dish := Serving.new()
		dish.plate(food, _dishes[i], recipe)
		_people[i].start(dish, recipe.id == "salad", walker.global_position)
	_started = true
	return true


func step(camp, dt: float) -> bool:
	var home = _owner.get_ref()
	if not current(camp, home):
		return false
	# The field desk suppresses 3D. Wait there without touching either player.
	# Reopening a menu during the gesture ends it instead of replaying it.
	var desk = home.get("computer")
	if camp.get_viewport().disable_3d or home.get("paused") or (desk is CanvasItem and desk.is_visible_in_tree()):
		return not _started
	if not _started and not _start(home):
		return false
	var delta := minf(dt, .1)
	_time += delta
	for i in _people.size():
		_people[i].step(_time - i * DELAY, delta, _reduced)
	return _time < Pose.END + DELAY


func clear() -> void:
	for pose in _people:
		pose.finish()
	_people.clear()
