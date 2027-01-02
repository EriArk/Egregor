# SPDX-License-Identifier: GPL-3.0-or-later
extends RefCounted
## One open kitchen per local world. A claim follows the actual plate until
## the cook hands it over, packs it or leaves. It never enters a snapshot.
const KEY := &"galley_counter_order"


static func stamp(h, dish: String) -> Dictionary:
	if h.profile == "" or h.store.owner != h.profile or not h.store.writable:
		return {}
	var w = h.flight.avionics.world
	return {"dish":dish, "pilot":h.profile, "store":h.store.get_instance_id(),
			"session":h.store.pilot.get_instance_id() if h.store.pilot else 0,
			"world":w.get_instance_id(), "model":h.store.model, "home":h.get_instance_id()}


static func same_cook(g, row: Dictionary) -> bool:
	if not g.local or g.takeaway(g.selected) or row.is_empty():
		return false
	var live := stamp(g.ship, g.special[0])
	if live.is_empty(): return false
	for key in live:
		if row.get(key) != live[key]: return false
	return true


static func captain(h) -> bool:
	if h.crew.bridge.guest or h.crew.seat or h.flight.remote_helm or not h.store.recall.is_empty():
		return false
	var pilot = h.store.pilot
	return not pilot or (pilot.active() and pilot.profile == h.profile and pilot.world == h.flight.avionics.world)


static func _owns(w, claim: Dictionary) -> bool:
	var g = claim.reader.get_ref()
	if not g or not g.visible or not is_instance_valid(g.ship) or g.rations or g.served or g.practice:
		return false
	var row: Dictionary = claim.order
	if g.ship.galley != g or g.field_terms != row or not same_cook(g, row) or not captain(g.ship):
		return false
	if g.ship.flight.avionics.world != w or not is_same(w.ports.get(str(row.payer)), claim.port):
		return false
	if row.kind == "seat":
		return not g.ship.outside and is_same(w.guest_parties.get(row.party), claim.party) \
				and g.ship.passengers.world == w and g.ship.passengers.guests.has(row.person) \
				and not w.eaten.has(row.person)
	return g.ship.passage_site() == row.payer and (g.ship.outside or g.ship.visit_berth() == g.ship.flight.berth)


static func current(w) -> Dictionary:
	if not w.has_meta(KEY): return {}
	var claim: Dictionary = w.get_meta(KEY)
	if _owns(w, claim): return claim.order
	w.remove_meta(KEY)
	return {}


static func cash(w, site: int) -> int:
	var row := current(w)
	return row.fee if row.get("payer") == site else 0


# Leave exactly one physical place free when the crew orders provisions.
static func incoming(w, site: int, good: int) -> int:
	if good != 0: return 0
	var row := current(w)
	return int(row.get("kind") == "supplies" and row.payer == site)


static func waiting(w, person: String) -> bool:
	return current(w).get("person") == person


static func reserve(g, row: Dictionary) -> bool:
	var w = g.ship.flight.avionics.world
	if not current(w).is_empty(): return false
	var claim := {"reader":weakref(g), "order":row.duplicate(), "port":w.ports[str(row.payer)]}
	if row.kind == "seat": claim.party = w.guest_parties[row.party]
	if not _owns(w, claim): return false
	w.set_meta(KEY, claim)
	g.field_world = weakref(w)
	return true


static func release(g) -> void:
	var w = g.field_world.get_ref() if g.field_world else null
	if w and w.has_meta(KEY) and w.get_meta(KEY).reader.get_ref() == g:
		w.remove_meta(KEY)
	g.field_world = null
