# SPDX-License-Identifier: GPL-3.0-or-later
extends RefCounted
## The personal ticket and the lab's three return seats have different payers.

static func keep_reed(w, flight = null) -> bool:
	var e: Dictionary = w.expedition
	if not w.Trip.on_reed(e) or e.phase not in ["field", "packed"]:
		return false
	# A consignment in the called hull must not strand even a civilian
	# party. Keep their prepaid return instead of promising a second hold.
	if w.get("trade_office") and w.trade_office.aboard():
		return true
	if not e.has("duty"):
		return false
	if not w.devices.online() or w.seat_limit - w.passengers() < w.Trip.PEOPLE or w.devices.launch_blocker() != "":
		return true
	return flight != null and (flight.avionics.fuel < 1.0 or flight.launch_blocker() != "")


# Home calls this once inside tick_recall's existing world/berth rollback.
static func arrive(w, flight, contact: int) -> int:
	var prior: int = w.Line.escrow(w.expedition.get("prior", {}))
	var kept: bool = w.Trip.recall(w, flight)
	w.Ticket.land(w, contact, true)
	if kept:
		return prior
	var refund: int = w.Line.escrow(w.passage)
	w.passage = {}
	w.captain_credits += refund
	return refund
