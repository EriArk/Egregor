# SPDX-License-Identifier: GPL-3.0-or-later
extends RefCounted
## A paper slip from Rusk, scoped to a single visit. Only the model is
## remembered. Quotes, money, items and permits stay with their owners.
const Drill = preload("drill.gd")
const Catalog = preload("../armory/catalog.gd")
const PANELS := {
	"steel_case":{"family":"melee","example":"greatsword","title":"Inspect the blade rack",
			"at":Vector3(-.656,0,-2.28),"face":Vector3(-.737,1.994,-3.676)},
	"gun_case":{"family":"ranged","example":"rifle","title":"Inspect the gun rack",
			"at":Vector3(.688,0,-2.28),"face":Vector3(.729,2.067,-3.671)}
}
const REACH := .82

var _day: WeakRef
var _owner := ""
var _model := ""
var _place := ""
var _page := -1
var _index := -1
var _tried := false


# Day keeps the slip across profile changes. Never cache its pilot or
# a course snapshot, which can be replaced while the desk is open.
func bind(day) -> void:
	_day = weakref(day)


func reset() -> void:
	_owner = ""
	_model = ""
	_place = ""
	_page = -1
	_index = -1
	_tried = false


func can_request(actor: String, sku: String) -> bool:
	var day = _day.get_ref() if _day else null
	return day and day.ready() and day.ashore() and day.pilot.actor == actor \
			and not day.pilot.gear.in_range() and allowed(day.pilot.course,sku)


func request(actor: String, sku: String) -> String:
	if not can_request(actor,sku):
		return ""
	for page in Drill.RACKS.size():
		var i: int = Drill.RACKS[page].find(sku)
		if i == -1:
			continue
		_owner = actor
		_model = sku
		_place = "ring" if Catalog.profile(sku).family == "melee" else "range"
		_page = page
		_index = i
		_tried = false
		return _place
	return ""


func display(actor: String, panel: String) -> String:
	var active := not actor.is_empty() and _owner == actor and not _model.is_empty()
	if not PANELS.has(panel):
		return _model if active else ""
	var side: Dictionary = PANELS[panel]
	return _model if active and Catalog.profile(_model).family == side.family else side.example


func choice(actor: String, at: String) -> Dictionary:
	if _model.is_empty() or _owner != actor or _tried or _place != at:
		return {}
	return {"page":_page,"index":_index,"sku":_model}


# The desk can check this before offering a route. A fitting is optional
# and must never displace the instructor's first loan on either ground.
static func allowed(course, sku: String) -> bool:
	if sku not in Catalog.IDS or sku == Drill.Loadout.FREE:
		return false
	var at := "ring" if Catalog.profile(sku).family == "melee" else "range"
	return Drill.Lessons.free_practice(course,at)


static func suggested(day, at: String) -> Dictionary:
	var slip = day.get("tryout")
	if not slip or day.get("chosen") != at or not day.ready() or day.pilot.gear.in_range():
		return {}
	var sample: Dictionary = slip.choice(day.pilot.actor,at)
	return sample if not sample.is_empty() and allowed(day.pilot.course,sample.sku) else {}


func shown(actor: String, at: String, page: int, item: Dictionary) -> void:
	if _owner == actor and _place == at and _page == page and item.get("source") == "loan" \
			and item.get("sku") == _model:
		_tried = true


func leads(actor: String, at: String) -> bool:
	return _owner == actor and _place == at and not _model.is_empty()


func return_due(actor: String, at: String) -> bool:
	return _tried and leads(actor,at)


func recalled(actor: String, sku: String) -> void:
	if _owner == actor and sku == _model:
		reset()
