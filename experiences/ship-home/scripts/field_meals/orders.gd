# SPDX-License-Identifier: GPL-3.0-or-later
extends RefCounted
## One optional service for the two researchers. The lab grant stays intact.
const Orders = preload("../expedition_duty/orders.gd")
const Duty = Orders.Duty
const FEE := 6


static func quote(h, dishes: Array) -> Dictionary:
	var stamp := Orders.stamp(h)
	if stamp.is_empty() or not h.store.recall.is_empty():
		return {}
	var w = h.flight.avionics.world
	var e: Dictionary = w.expedition
	if e.get("phase") != "field" or not w.Trip.valid(e, w.now, w.guest_parties, w.passage) \
			or w.record.marks.get("field", -1) >= e.slot:
		return {}
	var people := []
	if is_instance_valid(h.get("field_camp")) and (not e.has("rover") or e.rover.cargo in ["sampling", "camped"]) \
			and Orders.at_camp(h, w):
		for seat in w.Trip.PEOPLE:
			people.append(h.field_camp.people.get_child(seat).get_instance_id())
	# Bind the order as well as the counts, even when the two stocks match.
	var stock := []
	if w.Trip.valid_rations(dishes):
		for sku: String in dishes:
			stock.append([sku, w.life.meals.get(sku, 0)])
	return {"team": w.Trip.team_id(e), "stamp": stamp, "career": h.store.pilot.career.get_instance_id(),
			"trip": e.duplicate(true), "people": people, "dishes": dishes.duplicate(), "stock": stock, "fee": FEE}


static func problem(h, shown: Dictionary) -> String:
	if not shown.get("dishes") is Array:
		return "changed"
	var live := quote(h, shown.dishes)
	if live.is_empty() or shown.get("stamp") != live.stamp or shown.get("team") != live.team:
		return "changed"
	if live.trip.has("rations"):
		return "served"
	if live.people.is_empty():
		return "camp"
	var w = h.flight.avionics.world
	var book = Duty.current(w)
	if not book or book != h.store.pilot.career or w.captain_duty.get_ref() != h.store.pilot:
		return "changed"
	if not book.can_lead("craft", "ration_prepared"):
		return "chef"
	if live.stock.is_empty():
		return "portions"
	if not shown.get("fee") is int or shown != live:
		return "changed"
	for row: Array in live.stock:
		if not row[1] is int or row[1] < live.dishes.count(row[0]) or row[1] > w.Life.CAP:
			return "portions"
	return "" if w.available_credits(w.Trip.LAB) >= FEE else "budget"


static func commit(h, shown: Dictionary) -> String:
	var issue := problem(h, shown)
	if issue != "":
		return issue
	var w = h.flight.avionics.world
	var e: Dictionary = w.expedition
	var meals: Dictionary = w.life.meals
	var dishes: Array = shown.dishes.duplicate()
	var deed = h.Deeds.watch(h, "camp_meal", shown)
	if w.pay_local(w.Trip.LAB, FEE) != FEE:
		return "budget"
	for sku: String in dishes:
		meals[sku] -= 1
	e.rations = dishes
	if h.computer.save_order(-1, deed):
		return ""
	# PilotDeeds restores the pilot and save caches. Undo our changes in place
	# so the island simulation and its live inventory references stay intact.
	e.erase("rations")
	for sku: String in dishes:
		meals[sku] += 1
	w.undo_local_payment(w.Trip.LAB, FEE)
	return "save"
