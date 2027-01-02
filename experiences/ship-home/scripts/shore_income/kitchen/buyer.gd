# SPDX-License-Identifier: GPL-3.0-or-later
extends RefCounted
## Only a fresh plate can be sold. A stored ration may be an old paid
## portion, a personal gift or supper for Reed. Never inspect it for sale.
const Hold = preload("hold.gd")
# Local gathering, preparation and handover, in ordinary seconds of work.
# A basket takes 120 s to renew. No bonus for waiting or a longer voyage.
const SECONDS := {"fillet":75, "greens":120, "milk":130, "game":150}
const FOOD := 0
const CARE := 12 # two short shifts at -6 comfort each


static func fee(dish: String) -> int:
	return ceili(SECONDS.get(dish, 0) * 1.6 / 5.0) * 5


static func _seat(h, party: String, seat: int) -> Dictionary:
	var w = h.flight.avionics.world
	var group: Dictionary = w.guest_parties.get(party, {})
	var ticket: Dictionary = group.get("ticket", {})
	if not ticket.get("shift", false) or not ticket.has("fare") or seat < 0 or seat >= group.seats:
		return {}
	if not w.Service.matches(party, group, w.now) or not w.Service.Order.aboard(w, party, ticket):
		return {}
	var id := "%s/%d" % [party, seat]
	if h.outside or h.passengers.world != w or not h.passengers.guests.has(id) or w.eaten.has(id):
		return {}
	if h.passengers.traveller == id and h.passengers.stop == "meal":
		return {}
	var roster: Array = w.travellers()
	var index := roster.find_custom(func(person): return person.id == id)
	if index < 0 or index >= w.Deck.BOARDING_ORDER.size(): return {}
	return {"kind":"seat", "payer":int(ticket.dest), "party":party, "seat":seat, "person":id,
			"chair":w.Deck.BOARDING_ORDER[index] + 1}


static func _ashore(h) -> Dictionary:
	var w = h.flight.avionics.world
	var site: int = h.passage_site()
	if site not in w.PORTS or not w.ports.has(str(site)): return {}
	# The galley is either aboard the berthed ship or at Lantern's stove.
	if h.outside and site != 0: return {}
	if not h.outside and h.visit_berth() != h.flight.berth: return {}
	if w.districts.has(site):
		var town: Dictionary = w.life.read_town(site)
		if w.districts[site].people > 0 and int(town.comfort) + CARE <= 100:
			return {"kind":"crew", "payer":site}
		return {}
	# The office must actually consume provisions. An uncovered buffer
	# for an unrelated commodity is not a kitchen order.
	var recipe: Dictionary = w.port_service(site)
	if recipe.is_empty() or not recipe.inputs.has(FOOD): return {}
	if w.stock_room(site, FOOD) < 1 or w.supply_gap(site, FOOD) < 1: return {}
	return {"kind":"supplies", "payer":site}


static func offer(h, dish: String) -> Dictionary:
	var w = h.flight.avionics.world
	var price := fee(dish)
	var home := {"kind":"home", "fee":0, "payer":-1}
	if price <= 0 or not w.has_method("kitchen_held") or not Hold.captain(h):
		return home
	var parties: Array = w.guest_parties.keys()
	parties.sort()
	for id: String in parties:
		var group: Dictionary = w.guest_parties[id]
		if not group.get("ticket", {}).get("shift", false): continue
		for i in int(group.seats):
			var row := _seat(h, id, i)
			if row.is_empty(): continue
			if w.new_work_budget(row.payer) >= price:
				row.fee = price
				return row
			home.short = true
			break
	var counter := _ashore(h)
	if not counter.is_empty():
		if w.new_work_budget(counter.payer) >= price:
			counter.fee = price
			return counter
		home.short = true
	return home


# Recheck the exact customer with our own claim removed. Never silently
# substitute a different seat or a different port at the same price.
static func accepts(h, row: Dictionary) -> bool:
	var bid := _seat(h, row.party, row.seat) if row.kind == "seat" else _ashore(h)
	if bid.is_empty() or bid.kind != row.kind or bid.payer != row.payer: return false
	if row.kind == "seat" and (bid.person != row.person or bid.chair != row.chair): return false
	return row.fee > 0 and row.fee == fee(row.dish)


# The station receives one physical unit, the same conversion a basket
# makes in the opposite direction. Island workers eat on the spot.
static func give(w, row: Dictionary) -> void:
	match row.kind:
		"seat": w.eaten[row.person] = true
		"crew": w.life.town(row.payer).comfort += CARE
		"supplies": w.ports[str(row.payer)].stock[FOOD] += 1


static func undo(w, row: Dictionary, had_town: bool) -> void:
	match row.kind:
		"seat": w.eaten.erase(row.person)
		"crew":
			if had_town: w.life.town(row.payer).comfort -= CARE
			else: w.life.towns.erase(str(row.payer))
		"supplies": w.ports[str(row.payer)].stock[FOOD] -= 1


# PilotDeeds reads these values before and after the same synchronous save.
static func witness(g) -> Dictionary:
	var order = g.get("field_terms")
	if not order is Dictionary or order.get("fee", 0) <= 0 or not Hold.same_cook(g, order):
		return {}
	var w = g.ship.flight.avionics.world
	if not g.field_saving and Hold.current(w) != order: return {}
	var port: Dictionary = w.ports.get(str(order.payer), {})
	if port.is_empty(): return {}
	var units: int
	match order.kind:
		"seat": units = int(w.eaten.has(order.person))
		"crew": units = w.life.read_town(order.payer).comfort
		"supplies": units = port.stock[FOOD]
		_: return {}
	return {"terms":order.duplicate(), "cash":port.credits, "units":units}


static func delivered(old: Dictionary, now: Dictionary) -> bool:
	var before: Dictionary = old.order
	var after: Dictionary = now.order
	if before.is_empty() or after.is_empty() or before.terms != after.terms: return false
	var row: Dictionary = before.terms
	return row.dish == old.id and row.fee == fee(old.id) and now.cash == old.cash + row.fee \
			and after.cash == before.cash - row.fee and now.ready == old.ready \
			and after.units == before.units + (CARE if row.kind == "crew" else 1)
