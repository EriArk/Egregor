# SPDX-License-Identifier: GPL-3.0-or-later
extends RefCounted
const Cue = preload("cue.gd")
const Labels = preload("../deck_labels.gd")

# The existing flight glass, approach selector and EVA tool own these phases.
static func occupied(f) -> bool:
	var a = f.avionics
	if f.mode not in [f.Mode.BERTH, f.Mode.FLYING] or f.autopilot.active() or a.transit > 0 or a.charge > 0:
		return true
	if a.incoming > 0 or a.retaliation > 0 or a.flare_time > 0 or a.raid.pulling or a.hull <= 0:
		return true
	if a.deployed and a.hostile_id >= 0 and a.target == a.hostile_id:
		return true
	return (f.landing.radio and f.landing.radio.visible) or \
		(f.mode == f.Mode.FLYING and f.guiding_to_pad() and f.in_approach(f.destination))

static func _aid(h) -> Dictionary:
	var f = h.flight
	var a = f.avionics
	if a.assisting >= 0:
		if a.assisting == a.target and a.blocker("rescue") == "":
			return Cue.line(h, "rescue", "brake", "Keep the target within 90 m", "Keep the same ship selected for five seconds.", true)
		return {}
	var intent: String = f.guidance.contact_intent(f)
	if intent not in ["rescue", "crew"] or h.day.trial.active():
		return {}
	var reason: String = a.blocker("board" if intent == "crew" else "rescue")
	match reason:
		"Normal flight required":
			if a.cruise:
				return Cue.line(h, "rescue", "cruise", "Exit cruise to assist", "Approach in normal flight. Slow down near the target.", true)
		"Power comms":
			return Cue.line(h, "rescue", "systems", "Components → Comms", "Enable communications to answer the call.", true)
		"Match speed below 5 m/s":
			return Cue.line(h, "rescue", "brake", "Slow to 5 m/s or less", "Stay within 50 m of the escape pod.", true)
		"Close to 90 m":
			if a.received_from != a.target and a.blocker("hail") == "" and a.world.record.count("aid") == 0:
				return Cue.line(h, "rescue", "land", "Hail · assist within 90 m", "Stay in normal flight. Save two fuel units for their drive.", true)
		"Need 2 fuel":
			if a.received_from != a.target and a.blocker("hail") == "":
				return Cue.line(h, "rescue", "land", "Hail only · fuel below 2", "It takes two units of fuel to power their drive.", true)
		"":
			if intent == "crew":
				return Cue.line(h, "rescue", "land", "Take both survivors aboard", "They’ll need two seats for the trip to the clinic.", true)
			return Cue.line(h, "rescue", "land", "Aid · 2 fuel · 5 s", "Send power within 90 m. Keep their ship selected.", true)
	return {}

static func _helm(h, weak: String) -> Dictionary:
	var f = h.flight
	var a = f.avionics
	var slots = a.world.devices
	var grounded: bool = f.mode == f.Mode.BERTH
	if grounded and not slots.missing_power().is_empty():
		return {} # The preflight selector takes the helm action.
	if a.heat >= 80 and a.pips[0] < 4:
		return Cue.line(h, "heat", "power", "Heat high · Power to Systems", "Divert power to Systems to cool the reactor faster.", true)
	if not a.enabled[0] and slots.circuit_fault(a, 0) == "":
		return Cue.line(h, "thrust", "systems", "Components → Thrusters", "Switch the thrusters back on to manoeuvre.", true)
	var critical: bool = a.hull < 35 or a.fuel < 1 or a.plant.health.get(weak, 100.0) < a.plant.FIELD_LIMIT
	if grounded:
		if critical and a.blocker("service") == "" and h.computer.freight_port() >= 0 \
				and h.store.writable and not h.computer.wallet.pending():
			return Cue.line(h, "service", "services", "Check repair & fuel costs", "Review the station quote before paying.", true)
		return {}
	if weak != "" and a.plant.health[weak] < a.plant.FIELD_LIMIT and a.heat < 80 \
			and slots.fault(a, weak) == "" and a.blocker("bypass") == "":
		if h.prompts.touch and not h.prompts.gamepad:
			return Cue.line(h, "bypass", "power", "Power → Bypass", "Full power for 10 s. Heat rises. The damage remains.", true)
		return Cue.line(h, "bypass", "power", "Bypass · %s", "Full power for 10 s. Heat rises. The damage remains.", true, Labels.name_for(weak))
	# Let the glass take over once the pilot has selected a local station.
	if (a.hull < 35 or a.fuel < 1) and a.route < 0 and a.CATALOG[a.target].kind == "station":
		return {}
	if a.hull < 35:
		return Cue.line(h, "return", "chart", "Hull repair · Chart → station", "Dock at a local station for a hull repair quote.", true)
	if a.fuel < 1:
		return Cue.line(h, "return", "chart", "Low fuel · Chart → station", "Normal thrust will get you to a local station on an empty tank.", true)
	return _aid(h)

static func _deck(h, station: String, weak: String) -> Dictionary:
	var f = h.flight
	var a = f.avionics
	var plant = a.plant
	var slots = a.world.devices
	if not h.store.writable:
		return {}
	if weak != "" and plant.health[weak] < plant.FIELD_LIMIT and h.training.lesson == "repair":
		return {} # Operations already guides the pilot to that exact unit.
	if plant.health.get(station, 100.0) < plant.FIELD_LIMIT and slots.online(station):
		return Cue.line(h, "repair", "use", "Patch to 75%", "Equip the repair tool here. Hold its beam on the fault for up to 2 s.", true)
	if weak != "" and plant.health[weak] < plant.FIELD_LIMIT and slots.online(weak):
		var action := "" if station == "switchboard" else "quick_ship"
		return Cue.line(h, "repair", action, "%s · lower deck", "Open the damaged unit’s panel in Engineering on the lower deck.", true, Labels.name_for(weak))
	if a.fuel < 1 and not h.computer.wallet.pending() and not f.expedition.moving():
		if station == "splitter":
			if not h.store.splitter_trial_used:
				return Cue.line(h, "fuel", "use", "How it works → free offcut", "The splitter has its own power. The offcut yields two fuel units.", true)
			return Cue.line(h, "fuel", "use", "Check local supplies", "Check how much fuel the item gives before you use it.", true)
		return Cue.line(h, "fuel", "quick_ship", "Stations → Splitter", "Beside the fuel gauge. Works even with an empty tank.", true)
	return {}

static func offer(h, station: String) -> Dictionary:
	var weak: String = h.flight.avionics.plant.weakest()
	return _helm(h, weak) if h.walker.seated else _deck(h, station, weak)
