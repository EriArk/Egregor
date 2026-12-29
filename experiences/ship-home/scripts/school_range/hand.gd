# SPDX-License-Identifier: GPL-3.0-or-later
extends RefCounted
## FieldKit is the SDK presenter, not a second source of combat ammunition.
## The live Loadout is already captured in Profile.snapshot by Store.saving.
const Gear = preload("../armory/loadout.gd")
const Traits = preload("../pilot_traits/effects.gd")
const SDK := {"hands":0,"scanner":1,"rod":2,"pulse":3,"prism":4,"wand":5}
var gear: Gear
var _owner := ""
var _prior := {}
var _slot := -1
var _version := -1
var _generation := -1
var _delay := 0.


func bind(kit: Gear, actor: String) -> void:
	gear = kit
	_owner = actor if not actor.is_empty() and kit.snapshot().get("owner","") == actor else ""
	_slot = -1
	_version = kit.profile_revision()
	_generation = -1
	_prior = {}


func valid(pilot) -> bool:
	return gear and pilot and gear == pilot.gear and not _owner.is_empty() and _owner == pilot.actor \
			and _version == gear.profile_revision()


func checkpoint() -> void:
	if _prior.is_empty() and not gear.in_range():
		_prior = gear.snapshot()


func forget() -> void:
	_prior = {}


func _rollback(h, spent: float) -> void:
	if valid(h.day.pilot) and not _prior.is_empty():
		gear.restore(_prior,_owner)
		if spent > 0.:
			h.walker.vitals.restore(&"energy",spent)
			h.walker.energy_delay = _delay
			h.store.suit = h.walker.suit_state()
	forget()


# Commit *before* applying any world effect. Reload, misses and the first
# queued strike that keeps the temporary blade are persistent actions too.
func publish(h, cost := 0.) -> bool:
	var p = h.day.pilot
	if not valid(p) or not p.active():
		_rollback(h,0.)
		return false
	if gear.in_range():
		return true
	if _prior.is_empty():
		return false
	if cost > 0.:
		_delay = h.walker.energy_delay
		if not h.walker.vitals.try_spend(&"energy",cost):
			_rollback(h,0.)
			return false
		h.walker.energy_delay = Traits.value(p.career,"rescue","strain_time",1.5)
	if not p.commit.is_valid() or not p.commit.call():
		_rollback(h,cost)
		return false
	forget()
	return true


func settle(h, events: Array) -> bool:
	if gear.in_range():
		return true
	var cost := 0.
	var changed: bool = not _prior.is_empty() and gear.pair() != _prior.pair
	for e: Dictionary in events:
		if e.kind in ["reload","stay"]:
			changed = true
		if e.kind == "release":
			changed = changed or e.sku != "hands"
			cost += e.energy
	if changed or cost > 0.:
		return publish(h,cost)
	return true


func sdk_slot() -> int:
	# Hide the original SDK item and its reticle for the whole quick strike.
	# The remembered IDs, wand form and element still belong to their owners.
	return 0 if gear.in_range() or gear.hand() != gear.pair()[0] else SDK.get(gear.current().sku,0)


func show_item(h, force := false) -> void:
	var slot := sdk_slot()
	if force or _slot != slot or _generation != gear.generation() or gear.in_range() and h.kit.slot != slot:
		_slot = slot
		_generation = gear.generation()
		if h.kit.slot != slot:
			h.kit.select_slot(slot)
	if slot == 3 and h.kit.slot == 3:
		h.kit.pulses = gear.item(gear.pair()[0]).ammo
		h.kit.recharge = 0.


func restore_slot(h, index: int) -> void:
	_slot = -1
	if index >= 0 and h.kit.available() and h.kit.slot != index:
		h.kit.select_slot(index)


func arrived() -> void:
	_slot = -1


# A fresh campaign model (including an approved Desk draft) wins over the
# stale SDK slot. During play, a change from the stock tools ring is deliberate.
# Outside combat the fauna interaction belongs to the equipped SDK sidearm.
func sync_sdk(h, fauna := false) -> bool:
	if gear.in_range() or (_slot < 0 and not fauna) \
			or (_slot >= 0 and _generation != gear.generation()):
		show_item(h,true)
		return true
	if h.kit.slot == _slot:
		return true
	var key: String = SDK.find_key(h.kit.slot) if h.kit.slot in SDK.values() else ""
	var id := gear.first(key)
	if id.is_empty():
		show_item(h,true)
		return true
	if id == gear.pair()[0]:
		show_item(h,true)
		return true
	checkpoint()
	if gear.choose(id) and not publish(h):
		return false
	forget()
	show_item(h,true)
	return true
