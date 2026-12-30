# SPDX-License-Identifier: GPL-3.0-or-later
extends RefCounted
## The kitchen owns preparation. This receipt covers one delivery to both seats.
const Orders = preload("../field_meals/orders.gd")


static func sample(h, scope: String, subject: Variant) -> Dictionary:
	if scope != "camp_meal" or not subject is Dictionary or not Orders.problem(h, subject).is_empty():
		return {}
	var w = h.flight.avionics.world
	var lab: int = w.Trip.LAB
	var left: Dictionary = w.life.meals.duplicate()
	# Deduct once per seat, including two portions of the same dish.
	for sku: String in subject.dishes:
		left[sku] -= 1
	return {"shown": subject.duplicate(true), "at": w.now, "left": left,
			"cash": w.captain_credits + Orders.FEE, "till": w.ports[str(lab)].credits - Orders.FEE,
			"free": w.available_credits(lab) - Orders.FEE}


static func collect(h, scope: String, subject: Variant, old: Dictionary, out) -> bool:
	if scope != "camp_meal" or not subject is Dictionary or subject != old.get("shown"):
		return false
	var w = h.flight.avionics.world
	var lab: int = w.Trip.LAB
	var book = Orders.Duty.current(w)
	if not book or book != h.store.pilot.career or w.captain_duty.get_ref() != h.store.pilot \
			or not book.can_lead("craft", "ration_prepared") or w.now != old.at \
			or w.captain_credits != old.cash or w.ports[str(lab)].credits != old.till \
			or w.available_credits(lab) != old.free or w.life.meals != old.left:
		return false
	# Re-quote at the desk. Only the issued rations and portion counts may
	# differ. The same two actors must still occupy the same traveller seats.
	var expected: Dictionary = old.shown.duplicate(true)
	expected.trip.rations = expected.dishes
	for row: Array in expected.stock:
		if not w.life.meals.get(row[0]) is int:
			return false
		row[1] = old.left[row[0]]
	var issued := Orders.quote(h, expected.dishes)
	if issued != expected:
		return false
	out.earn("camp_supplied", "meal/" + issued.team)
	return true
