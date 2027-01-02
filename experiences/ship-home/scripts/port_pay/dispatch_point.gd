# SPDX-License-Identifier: GPL-3.0-or-later
extends RefCounted
## A traveller brings a wiring diagram back over the radio. The sockets
## still belong to a working loader in the shipping network. An echo ID
## is never a port ID, even when both happen to be the same integer.
const R = preload("../egregore_regions.gd")

static func address(pc, field: bool) -> Dictionary:
	var h = pc.ship
	var visit = h.get("frontier")
	if field:
		if not visit or not visit.active or not visit.visiting or visit.ship != h or visit.id < 0 \
				or not is_instance_valid(visit.panel) or visit.ride or visit.film or visit.descent.aiming \
				or visit.descent.rising or visit.waterfront.busy() or visit.commission.busy() \
				or visit.recording.watching or not h.store.frontier.available(h):
			return {}
		return {"kind": "echo", "address": visit.id, "landing": visit.panel.get_instance_id()}
	if (visit and visit.active) or pc.access.local_only():
		return {}
	var walking := bool(h.get("outside"))
	var here: int = h.passage_site() if walking else pc.freight_port()
	if here in R.PORT_CONTACT:
		if pc.visiting():
			if not walking or pc.local_port() != here:
				return {}
			return {"kind": "passenger", "address": here}
		if pc.freight_port() == here:
			return {"kind": "port", "address": here}
	if walking and here in R.BERTH_CONTACT and R.CONTACTS[here].kind == "relic" and h.island_trail():
		return {"kind": "ark", "address": here}
	return {}

static func commercial(job: Dictionary) -> bool:
	return not (job.has("lines") or job.has("manifest") or job.has("facility"))

# Prefer ships arriving now, then keep spares distributed across quays.
# The chosen berth stays put while the crew uses other parts of its stock.
static func destination(w, where: Dictionary, key: String, limit: int) -> int:
	var demand := {}
	for vessel: Dictionary in w.ships.values():
		if vessel.phase not in ["queue", "flight"] or not w.jobs.has(vessel.job) or not commercial(w.jobs[vessel.job]):
			continue
		var port: int = vessel.site if vessel.phase == "queue" else vessel.to
		demand[port] = int(demand.get(port, 0)) + 1
	var best := -1
	var priority := -limit - 1
	for i in R.PORT_CONTACT.size():
		var site: int = R.PORT_CONTACT[(where.address + i) % R.PORT_CONTACT.size()]
		if not w.ports.has(str(site)):
			continue
		var history: Dictionary = w.ports[str(site)].get(key, {})
		var made := int(history.get("made", 0))
		if made >= limit:
			continue
		var due := int(demand.get(site, 0)) - (made - int(history.get("fitted", 0)))
		if due > priority:
			priority = due
			best = site
	return best
