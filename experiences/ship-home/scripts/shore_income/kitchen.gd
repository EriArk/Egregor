# SPDX-License-Identifier: GPL-3.0-or-later
extends RefCounted
## The same cooked dish can either stay aboard or be handed over once.
## Never sell stored rations. They may already have been paid for.
const Buyer = preload("kitchen/buyer.gd")
const Hold = Buyer.Hold
const Words = preload("kitchen/serving.gd")


static func clear(g) -> void:
	Hold.release(g)
	g.field_terms = {}


static func read(g) -> void:
	if not g.field_terms.is_empty() or g.step != g.Step.MENU or g.rations or not g.local \
			or g.takeaway(g.selected) or not g.stocked(): return
	var row := Hold.stamp(g.ship, g.special[0])
	if row.is_empty(): return
	row.merge(Buyer.offer(g.ship, g.special[0]))
	g.field_terms = row
	if row.fee and not Hold.reserve(g, row):
		row.merge({"fee":0, "kind":"home", "payer":-1}, true)


static func review(g) -> bool:
	read(g)
	if not Hold.same_cook(g, g.field_terms):
		g.workshop.notice = Words.t("Start this dish again.")
		return false
	if g.field_terms.fee and not booked(g):
		clear(g)
		read(g)
		g.workshop.notice = Words.t("The order changed. Take another look.")
		return false
	return true


static func booked(g) -> bool:
	if g.field_terms.get("fee", 0) <= 0: return false
	var w = g.ship.flight.avionics.world
	return Hold.current(w) == g.field_terms and w.kitchen_held(g.field_terms.payer) == g.field_terms.fee


static func _ready_plate(g) -> bool:
	if g.field_saving or not g.local or g.takeaway(g.selected) or g.rations or g.served or g.practice \
			or g.step != g.Step.RESULT or g.cook_player != g.ship.profile or not g.visible \
			or not g.stocked() or g.ship.galley != g:
		return false
	if g.field_terms.is_empty():
		# No signed commercial offer. Only a personal portion is possible.
		g.field_terms = Hold.stamp(g.ship, g.special[0])
		if not g.field_terms.is_empty(): g.field_terms.merge({"kind":"home", "fee":0, "payer":-1})
	return Hold.same_cook(g, g.field_terms)


static func _cooked(g) -> bool:
	if g.score.is_empty() or g.score.size() != g.recipe.steps.size(): return false
	for value: float in g.score:
		if not is_finite(value) or value < 0.0 or value > 1.0: return false
	return true


static func _save(g, deed) -> bool:
	# Unlinked local homes can save without a pilot. Keep their cached
	# snapshots just as PilotDeeds does for a registered character.
	var store = g.ship.store
	var region = store.region_state
	var systems = store.systems
	var suit = store.suit
	var meadows = store.meadows
	var territories = store.territories
	if deed.save(): return true
	store.region_state = region
	store.systems = systems
	store.suit = suit
	store.meadows = meadows
	store.territories = territories
	g.workshop.notice = Words.t("Could not save. Try again.")
	return false


static func pack(g, deed) -> bool:
	if not _ready_plate(g): return false
	var dish: String = g.special[0]
	var life = g.life
	var count: int = life.meals.get(dish, 0)
	if count >= life.CAP: return false
	var had: bool = life.meals.has(dish)
	g.field_saving = true
	life.pantry[dish] -= 1
	life.meals[dish] = count + 1
	var ok := _save(g, deed)
	if ok:
		Hold.release(g)
		g.served = true
		g.field_fee = 0
		g.workshop.notice = ""
	else:
		life.pantry[dish] += 1
		if had: life.meals[dish] = count
		else: life.meals.erase(dish)
	g.field_saving = false
	return ok


static func serve(g, deed) -> bool:
	if not _ready_plate(g) or not _cooked(g): return false
	if not booked(g):
		g.workshop.notice = Words.t("That order has gone. The dish is yours.")
		return false
	var row: Dictionary = g.field_terms.duplicate()
	var w = g.ship.flight.avionics.world
	# Lift only our claim for this synchronous exchange. No await or UI
	# callback between checking the real recipient and moving both sides.
	Hold.release(g)
	if not Buyer.accepts(g.ship, row) or w.pay_local(row.payer, row.fee) != row.fee:
		g.workshop.notice = Words.t("That order has gone. The dish is yours.")
		return false
	g.field_saving = true
	var had_town: bool = w.life.towns.has(str(row.payer))
	w.life.pantry[row.dish] -= 1
	Buyer.give(w, row)
	var ok := _save(g, deed)
	if ok:
		g.field_fee = row.fee
		g.served = true
		g.workshop.notice = ""
	else:
		Buyer.undo(w, row, had_town)
		w.life.pantry[row.dish] += 1
		w.undo_local_payment(row.payer, row.fee)
		Hold.reserve(g, row)
	g.field_saving = false
	return ok
