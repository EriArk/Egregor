# SPDX-License-Identifier: GPL-3.0-or-later
extends RefCounted
## Spoken replies to a direct hail. The chart and log keep the original
## transmission format. No text here is a contact ID or a flight order.
const L = preload("game_language.gd")
const Harbour = preload("broadcast/harbour.gd")


static func t(source: String) -> String:
	return L.t(source, "ship-call")


static func rescue(world, id: int) -> String:
	var tender: Dictionary = world.vessel(id)
	match tender.phase:
		"standby": return t("Station rescue. Standing by.")
		"return": return t("Station rescue. Heading back to base.")
		"supply": return t("We’re taking fuel to %s.") % Harbour.place(world.R.CONTACTS[tender.to].name)
		"outbound", "repair":
			var ship: String = world.R.CONTACTS[tender.patient].name
			var site := Harbour.place(world.R.CONTACTS[tender.to].name)
			if tender.phase == "outbound":
				return t("%s called for help. Bound for %s.") % [ship, site]
			return t("We’re here to help %s · %s") % [ship, site]
	return world.transmission(id)


static func freighter(world, id: int) -> String:
	var ship: Dictionary = world.ships[str(id)]
	var reply: String
	match ship.phase:
		"idle": reply = t("Standing by. Go ahead.")
		"fuel_stop": reply = t("Off to refuel.")
		"flight": reply = t("Drive hit. Still flying.") if ship.raided else t("We’re under way.")
		"queue": reply = t("Still no berth.")
		"service": reply = t("Moving cargo. Go ahead.")
		"distress": reply = t("Drive’s out. Can you send power?")
		_: return world.transmission(id) + " · " + t("Fix sent")
	# A job can start with an empty leg. Keep the commodity as a label.
	var parts := PackedStringArray([reply])
	if world.jobs.has(ship.job):
		parts.append(Harbour.goods(world.GOODS[world.jobs[ship.job].good]))
	parts.append(Harbour.place(world.R.CONTACTS[world.destination(id)].name))
	parts.append(Harbour.t("Fuel %d/%d") % [ship.fuel, world.HAULER_TANK])
	parts.append(t("Fix sent"))
	return " · ".join(parts)
