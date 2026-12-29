# SPDX-License-Identifier: GPL-3.0-or-later
extends RefCounted
## The cabinets are two entry points to the same optional, isolated exercises
## as the captain's Training menu. Only the yard can accept a real flight.
const PROGRAMS := {
	"flight_pod": ["rings_sim", "route_sim", "dock_sim", "sortie_sim"],
	"service_pod": ["power_sim", "rescue_sim", "duel_sim"]
}
const NAMES := {"flight_pod":"Flight simulator", "service_pod":"Emergency simulator"}


static func available(ship, id: String) -> bool:
	if not PROGRAMS.has(id) or ship.transit_locked or ship.closing or ship.suspended_for_focus:
		return false
	var day = ship.day
	return day.ready() and ship.training.pilot == ship.profile and day.pilot.profile == ship.profile \
			and day.ashore() and day.nearby() == day.PREFIX + id
