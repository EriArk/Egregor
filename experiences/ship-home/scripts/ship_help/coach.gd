# SPDX-License-Identifier: GPL-3.0-or-later
extends RefCounted
## Optional teaching belongs to one pilot. Safety is always recomputed from
## the live ship, never from training flags or dismissed notifications.
const Deck = preload("deck.gd")
const Safety = preload("safety.gd")
const Slots = preload("../device_slots.gd")
const OPTIONAL := ["cargo", "instrument", "module", "splitter", "repair"]

var _seen := {}
var _owner := ""
var _hull := ""
var _sockets := 0
var _empty := {}
var _in := 0.0
var _offered := ""
var _requested := false
var _replaying := ""
var _cargo_before := 0

func read(saved: Variant) -> void:
	_seen.clear()
	_owner = ""
	_hull = ""
	_sockets = 0
	_empty.clear()
	_in = 0.0
	_offered = ""
	_requested = false
	_replaying = ""
	_cargo_before = 0
	if saved is Dictionary and saved.get("seen") is Array:
		for value in saved.seen:
			if value is String and value in OPTIONAL:
				_seen[value] = true

func snapshot() -> Dictionary:
	return {"seen": _seen.keys()}

func _local(h) -> bool:
	return h.cabin_ready and h.profile != "" and h.profile == h.store.owner and h.training.pilot == h.profile \
		and (_owner == "" or _owner == h.profile) and not h.crew.bridge.guest and not h.flight.remote_helm

func _learn(id: String) -> void:
	_seen[id] = true
	if _offered == id:
		_offered = ""
	if _replaying == id:
		_replaying = ""

# An installed factory board alone proves nothing. A successful exchange
# fills an empty socket and consumes exactly one board on this same hull.
func _boards(h) -> void:
	var slots = h.flight.avionics.world.devices
	if _sockets != slots.get_instance_id() or _hull != h.store.model:
		_empty.clear()
		_sockets = slots.get_instance_id()
		_hull = h.store.model
	for id: String in Slots.FACTORY:
		var count: int = h.store.personal_modules.get(Slots.FACTORY[id], 0)
		if not slots.online(id):
			_empty[id] = count
		elif _empty.has(id):
			var before: int = _empty[id]
			_empty.erase(id)
			if before == count + 1:
				_learn("module")
				_empty.clear()
				return

# Observe behind sheets, including the actual open device. No transaction,
# profile serialisation, campaign snapshot or simulated input here.
func tick(ship, dt: float) -> bool:
	_in -= dt
	if _in > 0.0:
		return false
	_in = 0.15
	if not _local(ship):
		_empty.clear()
		_offered = ""
		return false
	_owner = ship.profile
	var previous := _seen.size()
	if not _seen.has("module") or _replaying == "module":
		_boards(ship)
	if not _seen.has("cargo") and not ship.store.locker.held.is_empty():
		_learn("cargo")
	elif _replaying == "cargo" and _cargo_units(ship) > _cargo_before:
		_learn("cargo")
	if not _seen.has("instrument") or not _seen.has("repair") or _replaying in ["instrument", "repair"]:
		var opened := Deck.opened(ship)
		if opened != "" and (not _seen.has(opened) or _replaying == opened):
			_learn(opened)
	if (not _seen.has("splitter") or _replaying == "splitter") and (ship.store.splitter_trial_used or \
			(ship.computer.splitter.visible and not ship.computer.splitter.last_batch.is_empty())):
		_learn("splitter")
	if not _seen.has("repair") and "repair" in ship.training.done:
		_learn("repair")
	return _seen.size() != previous

# A recalled cargo tip may start with an occupied locker.
func _cargo_units(ship) -> int:
	var units := 0
	var held: Dictionary = ship.store.locker.held
	for item in held:
		units += int(held[item])
	return units

func dismiss(id: String) -> bool:
	if id != _offered or id not in OPTIONAL:
		return false
	var fresh := not _seen.has(id)
	_learn(id)
	return fresh

func recall() -> void:
	# Replay one relevant line. Do not erase the saved mastery of other devices.
	_requested = true
	_replaying = ""

func hint(ship) -> Dictionary:
	_offered = ""
	if not _local(ship) or ship.training._covered() or ship.outside or ship.eva.active \
			or ship.fighter.active or ship.rover.driving or ship.flight.expedition.away():
		return {}
	if Safety.occupied(ship.flight) or ship.module_hold != "" or ship.pressing != "":
		return {}
	var station := ""
	if not ship.walker.seated:
		if not ship._on_deck() or ship.foot.wheel:
			return {}
		# Reuse the resolved physical focus. No second search or virtual station.
		if ship.prompts.bubble.is_visible_in_tree():
			station = ship.prompts.station
	var warning := Safety.offer(ship, station)
	if not warning.is_empty():
		return warning
	if ship.walker.seated or ship.training.lesson != "" or ship.training.timer > 0 \
			or ship.training.trip.story.preview > 0 or ship.message_time > 0 \
			or ship.day.in_school() or (ship.store.pilot and not ship.day.ready()):
		return {}
	if station == "":
		_replaying = ""
		return {}
	var row := Deck.offer(ship, station, _seen, _requested or _replaying != "")
	if _replaying != "" and row.get("id", "") != _replaying:
		_replaying = ""
		row = Deck.offer(ship, station, _seen, false)
	if not row.is_empty():
		_offered = row.id
		if _requested:
			_requested = false
			_replaying = row.id
			if _replaying == "cargo":
				_cargo_before = _cargo_units(ship)
	return row
