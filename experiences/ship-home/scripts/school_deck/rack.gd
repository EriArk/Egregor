# SPDX-License-Identifier: GPL-3.0-or-later
extends RefCounted
## A physical selector over the personal Loadout. No copies of equipment
## are issued here. The rails preview only items already on the wall.
const Fit = preload("fittings.gd")
const Kit = preload("../armory/loadout.gd")
const Art = Fit.Weapon
var _ids: Array[String] = []
var _chosen := ""
var _index := -1
var _name := ""
var _stored := false
var _gear: Kit
var version := 0
var _epoch := -1
var _wall: Array = []

func clear() -> void:
	_ids.clear()
	_wall.clear()
	_chosen = ""
	_index = -1
	_gear = null
	_name = ""
	_stored = false
	version += 1

func needs_sync(kit: Kit) -> bool:
	return _gear != kit or _epoch != kit.generation()

# A direct Loadout.take removes a wall entry without advancing generation.
# Compare only on physical approach, not once per frame across the entire game.
func wall_changed() -> bool:
	return _gear != null and _wall != _gear.wall()

func sync(kit: Kit, fit: Fit) -> void:
	if _gear != kit:
		clear()
		_gear = kit
	_ids.clear()
	_epoch = kit.generation()
	_wall = kit.wall()
	for entry: Dictionary in kit.inventory():
		if entry.source != "loan" and entry.id != Kit.FREE and Art.supports(entry.sku):
			_ids.append(entry.id)
	# Prefer the item actually in hand. On return, show the last weapon
	# left out. The default Pulse and Prism need no purchase or range loan.
	if _chosen not in _ids:
		_chosen = kit.hand()
		if _chosen not in _ids:
			_chosen = _ids.front() if not _ids.is_empty() else ""
			for id: String in _wall:
				if id in _ids:
					_chosen = id
	_index = _ids.find(_chosen)
	var item := kit.item(_chosen)
	_stored = not item.is_empty() and item.on_wall
	_name = Kit.Catalog.card(item.sku).name if not item.is_empty() else ""
	var shown := item if _stored else {}
	if shown.is_empty():
		for i in range(_wall.size()-1, -1, -1):
			if _wall[i] in _ids:
				shown = kit.item(_wall[i])
				break
	fit.exhibit(shown)
	var text := Fit.t("Weapon rack")
	if _index >= 0:
		text = "%d / %d   ·   %s" % [_index+1, _ids.size(), _name]
	Fit.letter(fit.legend, text, 1.206, .107, Fit.K.CYAN if _stored else Fit.K.MILK)
	version += 1

func turn(step: int, fit: Fit) -> void:
	if _ids.size() > 1:
		_chosen = _ids[posmod(_index+step, _ids.size())]
		sync(_gear, fit)

func action() -> String:
	if _chosen.is_empty() or _gear.in_range():
		return "armory"
	return "take" if _stored else "stow"

func caption(key: String) -> String:
	match key:
		"prev": return Fit.t("Previous weapon")
		"next": return Fit.t("Next weapon")
		"take": return Fit.t("Take down %s") % _name
		"stow": return Fit.t("Hang up %s") % _name
	return Fit.t("Inspect the rack")

func status() -> String:
	if _gear.in_range():
		return Fit.t("Return loan gear at the range first.")
	return Fit.t("On the wall · %d   /   Personal weapons · %d") % [_wall.filter(func(id): return id in _ids).size(), _ids.size()]

# The rack is personal equipment after handover. Skipping the guided
# tour must neither lock a rack nor create a visit later in the history.
static func first_lesson(p) -> bool:
	return not p.course.graduated and not p.course.completed("stow")


func move(p, serial: String, putting: bool) -> bool:
	# Recheck the exact item when the hand reaches the catch. An open wheel,
	# a new loan or an intervening change must not transfer another item.
	if not p.active() or _gear != p.gear or _gear.in_range() or _chosen.is_empty() \
			or (not p.course.graduated and not p.course.completed("armory")) or p.course.serial() != serial:
		return false
	var item := _gear.item(_chosen)
	if item.is_empty() or item.source == "loan" or item.on_wall == putting \
			or not Art.supports(item.sku) or item.id == Kit.FREE:
		return false
	var before := _gear.snapshot()
	if before.get("owner", "") != p.actor:
		return false
	if putting:
		if not _gear.hang(_chosen):
			return false
	else:
		if not _gear.take(_chosen):
			return false
		# Restore an empty factory quick slot, never displace a later choice.
		var slot := Kit.START.find(_chosen)
		if slot >= 0 and _gear.slots()[slot].is_empty():
			_gear.assign(slot, _chosen)
	var changed := _gear.item(_chosen)
	var ok: bool = changed.get("on_wall") == putting and (_chosen in _gear.wall()) == putting
	# The first hang and the lesson share ONE profile write. Keep the same
	# Loadout instance for Action, gestures, the wheel and loadout observers.
	if ok and putting and first_lesson(p):
		ok = p.witness("stow", "deck", "item_stored", serial)
	elif ok:
		ok = p.active() and p.commit.call()
	if not ok:
		_gear.restore(before, p.actor)
	return ok

func result(putting: bool) -> String:
	return (Fit.t("On the rack · %s") if putting else Fit.t("Back in your kit · %s")) % _name
