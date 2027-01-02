# SPDX-License-Identifier: GPL-3.0-or-later
extends RefCounted
## A pair of plates replaces the sample input of one real assembly batch.
## No extra buyer, wage or stock account. Called again before pay_local.
const Yard = preload("../yard_production.gd")
const SAMPLES := 2
const FOOD := 0


static func parts(w, site: int) -> Dictionary:
	var port: Dictionary = w.ports[str(site)]
	var stock: int = port.stock[Yard.COMPONENTS]
	# An outbound promise does not make physical space. An incoming one takes it.
	var capacity: int = stock + w.stock_room(site, Yard.COMPONENTS)
	if Yard.output_slots(port, capacity, Yard.SHIPYARD) < 1:
		return {"reason": "Yard full · waiting for collection."}
	if w.supply_gap(site, SAMPLES) < Yard.INPUTS[SAMPLES]:
		return {"reason": "The yard has enough material for now."}
	if port.stock[FOOD] - w.reserved_exports(site, FOOD) < Yard.INPUTS[FOOD]:
		return {"reason": "Yard needs provisions."}
	# Preserve the existing two-plate tariff and the caller's whole-lot quote.
	var price: int = Yard.PLATES * w.goods_unit_price(Yard.COMPONENTS, stock)
	if w.new_work_budget(site) < price:
		return {"reason": "The yard can't pay for plates right now."}
	return {"kind": "parts", "site": site, "cr": price}
