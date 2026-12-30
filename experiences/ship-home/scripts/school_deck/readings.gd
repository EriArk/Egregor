# SPDX-License-Identifier: GPL-3.0-or-later
extends RefCounted
## Live checks at the instrument. Empty means there was no valid reading.
## Reading a disconnected socket is useful. It must never fit a spare board.
const Fit = preload("fittings.gd")
const DeckText = preload("../deck_labels.gd")
const Parts = preload("../yard_catalog.gd")
const Route = preload("../school_flight/route.gd")

static func t(source: String) -> String:
	return Fit.t(source)

static func fuel(f) -> String:
	var a = f.avionics
	if not is_finite(a.fuel) or a.fuel < 0. or a.fuel > a.TANK:
		return ""
	var contact: int = a.Regions.GATE_CONTACT[Route.LANTERN]
	var quote := Route.quote(f, contact)
	if quote.is_empty() or quote.jumps < 2 or quote.need <= 0 or not is_finite(quote.cruise):
		return ""
	var line := t("Tank %.1f / %d · Lantern Reach and back with reserve · %d") % [a.fuel, int(a.TANK), quote.need]
	if not quote.enough:
		line += "\n"+t("Short for a round trip with reserve. The splitter’s beside the gauge.")
	return line

static func _systems(h) -> String:
	var a = h.flight.avionics
	var rack = h.studio.service
	var slots = a.world.devices
	var fitted := PackedStringArray()
	for key: String in Parts.KITS:
		var module: Node3D = rack.payloads.get(key)
		if not is_instance_valid(module) or not module.is_inside_tree() or module.visible != (key in a.installed):
			return ""
		if module.visible:
			fitted.append(DeckText.t(Parts.FITTINGS[key].name))
	var radio := t("fitted") if slots.online("radio-scanner") else t("empty")
	var nav := t("fitted") if slots.online("computer") else t("empty")
	var sensors := t("Sensors on") if a.enabled[2] else t("Sensors off")
	var status := t("Receiver · %s   /   Computer · %s") % [radio, nav] + "   /   " + sensors
	var equipment := t("No optional modules fitted.") if fitted.is_empty() else " · ".join(fitted)
	return status+"\n"+equipment

static func _rescue(h) -> String:
	# Listen to the local duty roster without hailing, retargeting, starting
	# an aid job or spending the splitter's sample. The chamber is independent
	# of both the cargo board and the radio-scanner upgrade.
	var a = h.flight.avionics
	var chamber = h.studio.machines.chamber
	if not is_instance_valid(chamber) or not chamber.is_inside_tree() or a.sector != Route.SECTOR:
		return ""
	if a.sector >= a.Director.RESPONDERS.size():
		return ""
	var id: int = a.Director.RESPONDERS[a.sector]
	var status: Dictionary = a.world.tenders.get(str(id), {})
	if id < 0 or id >= a.CATALOG.size() or status.is_empty() or a.CATALOG[id].kind != "responder" or a.CATALOG[id].sector != a.sector:
		return ""
	var tender := t("Rescue boat on standby.") if status.phase == "standby" else t("Rescue boat busy.")
	var comms := t("Comms on") if a.enabled[3] else t("Comms off")
	return tender+"  "+comms+"\n"+t("Even with the tank dry, the emergency splitter can turn supplies into fuel.")

static func read(h, key: String) -> String:
	var a = h.flight.avionics
	match key:
		"hold":
			if not is_instance_valid(h.studio.service.reader.slot):
				return ""
			if not a.world.devices.online():
				return t("These shelves take hand cargo. The compression module slot is empty.")
			return t("Compression module fitted · Stacks in hold · %d") % h.store.locker.held.size()
		"locker":
			var kit = h.store.pilot.gear
			var slots: Array = kit.slots()
			if not kit.in_range() and slots.size() == kit.SLOTS.size():
				return t("Personal gear · %d items   /   Free quick slots · %d") % [kit.inventory().size(), slots.count("")]
		"fuel":
			return fuel(h.flight)
		"rescue":
			return _rescue(h)
		"systems":
			return _systems(h)
	return ""
