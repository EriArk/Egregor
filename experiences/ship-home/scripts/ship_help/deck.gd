# SPDX-License-Identifier: GPL-3.0-or-later
extends RefCounted
const Cue = preload("cue.gd")
const Labels = preload("../deck_labels.gd")
const Slots = preload("../device_slots.gd")
const Locker = preload("../cargo_locker.gd")
const INSTRUMENTS := ["workbench", "refinery", "radio-scanner", "sorter"]

# Only personal possessions. Freight contracts, upgrades and stock already
# stowed on this or another hull are not candidates for Move to cargo.
static func _room(locker, kind: String, sku: String) -> bool:
	return Locker.allowed(kind, sku) and locker.count(kind, sku) < Locker.limit(kind)

static func can_stow(h) -> bool:
	var locker = h.store.locker
	for i in h.store.bloom_pack.size():
		if h.store.bloom_pack[i] > 0 and _room(locker, "bloom", str(i)):
			return true
	for sku: String in h.galley.life.meals:
		if h.galley.life.meals[sku] > 0 and _room(locker, "meal", sku):
			return true
	if h.sample_player() == "" or h.avatar_client.busy:
		return false
	for row: Dictionary in h.avatar_client.inventory.get("stock", []):
		if row.kind in Locker.STOCK and _room(locker, row.kind, row.sku) and locker.pocket_units(h, row) > 0:
			return true
	return false

static func opened(h) -> String:
	if h.fabricator.visible:
		var id := "refinery" if h.fabricator.processor else "workbench"
		if h.flight.avionics.world.devices.online(id) and h._station() == id:
			return "instrument"
	var pc = h.computer
	if not pc.visible:
		return ""
	var unit: String = pc.access.device
	var a = h.flight.avionics
	if unit in ["radio-scanner", "sorter"] or (unit in Labels.Parts.KITS and unit in a.installed):
		return "instrument" if pc.access.valid(h) else ""
	if a.plant.health.get(unit, 100.0) < 100.0 and pc.access.valid(h):
		return "repair"
	return ""

static func _instrument(h, id: String) -> Dictionary:
	match id:
		"workbench":
			return Cue.line(h, "instrument", "use", "Pick a blueprint", "Check the parts list before printing.")
		"refinery":
			return Cue.line(h, "instrument", "use", "Ore or plants?", "Check how many cartridges or how much pigment you’ll get.")
		"radio-scanner":
			if h.flight.avionics.world.calls.download == null:
				return Cue.line(h, "instrument", "use", "Look for new signals", "Tune the receiver to the right of the bridge console.")
		"sorter":
			if h.store.model == h.store.Fleet.INDUSTRIAL and h.flight.avionics.world.devices.online():
				return Cue.line(h, "instrument", "use", "Check the ore bonus", "Bison’s sorter brings in extra ore when the hold is online.")
	return {}

static func offer(h, station: String, seen: Dictionary, requested: bool) -> Dictionary:
	var a = h.flight.avionics
	var slots = a.world.devices
	if station == "splitter" and (requested or not seen.has("splitter")):
		if h.store.writable and not h.store.splitter_trial_used and a.fuel <= a.TANK - 2.0 \
				and not h.computer.wallet.pending() and not h.flight.expedition.moving():
			return Cue.line(h, "splitter", "use", "Try the offcut · +2 fuel", "Open How it works. The training offcut is single-use.")
	if station == "switchboard" and requested and h.store.writable and a.plant.weakest() == "" and slots.online(station):
		return Cue.line(h, "repair", "pause_ship", "Training → Field repairs", "Practise with the test tool at the reactor.")
	if station in Labels.Parts.KITS and station in a.installed and (requested or not seen.has("instrument")):
		var fitting: Dictionary = Labels.Parts.FITTINGS[station]
		return Cue.line(h, "instrument", "use", "Check the upgrade", Labels.t(fitting.effect))
	var id := Slots.CARGO if station == "cargo-slot" else station
	if not Slots.FACTORY.has(id) or (id != Slots.CARGO and not h.studio.readers.has(id)):
		return {}
	if not slots.online(id):
		if (seen.has("module") and not requested) or slots.blocked(h, id) != "":
			return {}
		if id == Slots.CARGO:
			return Cue.line(h, "module", "use", "Enable the hold", "Fit the compression board in the slot on the right of the middle shelf.")
		if id == "wardrobe":
			return Cue.line(h, "module", "use", "Hold to enable dyeing", "A short press keeps the current function.")
		if id == "radio-scanner" and h.training.trip.story.available():
			return Cue.line(h, "module", "use", "Hold for new signals", "A short press keeps the current function.")
		return Cue.line(h, "module", "use", "Reconnect this device", "Press once to fit the matching board from your inventory.")
	if id == Slots.CARGO and (requested or not seen.has("cargo")) and h.store.writable and can_stow(h):
		return Cue.line(h, "cargo", "inventory", "Inventory → Move to cargo", "Choose a personal item to stow. It stays aboard this ship.")
	if a.plant.health.get(id, 100.0) < 100.0 and (requested or not seen.has("repair")):
		return Cue.line(h, "repair", "use", "Inspect wear · %s", "For full repairs, dock at a station or go on a spacewalk.", false, Labels.name_for(id))
	if id in INSTRUMENTS and (requested or not seen.has("instrument")):
		return _instrument(h, id)
	# Never invite ordinary passers-by to pull a working board.
	if requested and station != Slots.CARGO and slots.blocked(h, id) == "" \
			and h.store.personal_modules.get(Slots.FACTORY[id], 0) < 999:
		return Cue.line(h, "module", "use", "Hold to return the board", "The device stays off until you fit a matching board.")
	return {}
