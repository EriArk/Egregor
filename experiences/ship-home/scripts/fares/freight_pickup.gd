# SPDX-License-Identifier: GPL-3.0-or-later
extends RefCounted
## An outlying exchange can commission collection at one of its own open
## villages. Keep the signed one-way rate intact, then seal the round trip.
const Fares = preload("frontier_fares.gd")
const Plan = Fares.Trip.Plan
const PICKUP := "pier/pickup/1"
const BASE := Fares.Slip.SIZE


static func _round_trip(book, direct: Dictionary) -> Dictionary:
	if direct.is_empty() or direct.route.jumps != 1 or direct.route.collect:
		return {}
	var chart = book.catalogue()
	var route: Dictionary = direct.route.duplicate()
	var village := Plan.new(chart, floori(route.source / 6.))
	var port := Plan.new(chart, floori(route.receiver / 6.))
	var slot: int = route.source % 6
	var outward := Fares._leg(chart, port, 0, village, slot)
	for key in outward:
		route[key] += outward[key]
	# Price the combined flight once, including a single loading operation.
	for key in ["seconds", "jump_fuel", "cruise_fuel", "missing_charts"]:
		route.erase(key)
	route.island = village.echoes[slot]
	route.collect = true
	route.jumps = 2
	var inputs: Array = direct.inputs + [direct.total, PICKUP]
	return Fares._calculate(route, inputs)


static func quote(book, a, source: int, collect: bool) -> Dictionary:
	if collect and book.catalogue().zones[floori(source / 6.)] < 0:
		return _round_trip(book, Fares.quote(book, a, source, "freight"))
	return Fares.quote(book, a, source, "freight", {"collect": collect})


static func agree(book, a, shown: Dictionary, budget: int) -> Array:
	var q: Dictionary = shown.rate
	if q.route.jumps != 2:
		return Fares.agree(book, a, shown.source, "freight", q, budget, {"collect": q.route.collect})
	if budget < q.pay or not Fares._amount(a.world.captain_credits, Fares.LIMIT - q.pay):
		return []
	var direct := Fares.read(book, shown.source, "freight", q.inputs.slice(0, BASE))
	if direct.is_empty() or Fares.agree(book, a, shown.source, "freight", direct, budget).is_empty():
		return []
	# Caller also restores the complete slip and compares it with the live
	# offer before reserving a single credit.
	return q.inputs + [q.total]


static func read(book, id: int, slip: Variant) -> Dictionary:
	if not slip is Array or slip.size() != BASE + 2:
		return Fares.read(book, id, "freight", slip)
	if slip[BASE] != PICKUP or not Fares._amount(slip.back()):
		return {}
	var direct := Fares.read(book, id, "freight", slip.slice(0, BASE))
	var q := _round_trip(book, direct)
	return q if not q.is_empty() and q.total == slip.back() else {}
