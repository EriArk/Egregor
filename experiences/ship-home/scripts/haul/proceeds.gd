# SPDX-License-Identifier: GPL-3.0-or-later
extends RefCounted
## A carrier's displayed deposit is not a quote for fuel or profit.
## Never rewrite the signed fee, shipment, bank ledger or approval packet.
const Sheet = preload("sheet.gd")
const Board = preload("../contract_board.gd")
const Bill = Sheet.Pump


static func paid(row: Dictionary) -> int:
	var gross := int(row.get("paid", 0))
	if row.get("family") != "freight":
		return gross
	return gross - Sheet.withheld(gross, row.get("statement", {}))


# The first job has its own small record that outlives the rolling district log.
static func received(w, lot: Dictionary) -> int:
	var gross := int(lot.fee)
	if lot.get("shared", false):
		return gross - Sheet.withheld(gross, lot.get("reading", {}))
	if w != null and lot.has("id"):
		for row: Dictionary in w.deliveries:
			if row.get("family") == "freight" and row.get("id") == lot.id and row.get("paid") == gross \
					and row.get("source") == lot.source and row.get("dest") == lot.dest and row.get("units") == lot.units:
				return paid(row)
	var saved = lot.get("credited", gross)
	return saved if saved is int and saved >= 0 and saved <= gross else gross


static func amount(w, lot: Dictionary, route: Dictionary = {}, reserve := -1) -> int:
	var gross := int(lot.fee)
	if lot.get("stage") == 3:
		return received(w, lot)
	if lot.get("shared", false) or w == null or w.get("finance") == null or w.finance.remaining() <= 0:
		return gross
	if lot.get("stage", 0) == 0:
		if not route.get("funded", false) or route.get("fee") != gross:
			return gross
		return gross - int(w.finance.forecast_payment(route.net))
	var job: Dictionary = w.jobs.get(str(lot.dest), {})
	var hire: Dictionary = job.get("hire", {})
	if hire.is_empty() or hire.fee != gross or Board.freight_id(job) != lot.id \
			or hire.at < w.finance.contract().at or hire.forecast.is_empty():
		return gross
	# While en route use the signed cost, never today's open offer.
	# On arrival the actual meter and protected return are known.
	var billed := ceili((int(hire.meter) + int(hire.forecast.back)) / float(Bill.METER))
	var cost := billed if reserve >= 0 else maxi(billed, int(hire.forecast.costs))
	var deduction: int = w.finance.forecast_payment(gross - cost)
	if reserve >= 0:
		deduction = mini(deduction, maxi(0, w.captain_credits + gross - reserve))
	return gross - deduction


static func quote(pc, lot: Dictionary, route: Dictionary = {}) -> int:
	if not lot.has("id"):return int(lot.fee)
	var w = pc.ship.flight.avionics.get("world")
	if lot.get("stage") == 3:
		return received(w, lot)
	if w == null or w.get("finance") == null or lot.get("shared", false) or w.finance.remaining() <= 0:
		return int(lot.fee)
	var reserve := -1
	if lot.get("stage", 0) == 0 and route.is_empty():
		route = pc.freight.estimate(lot)
	elif lot.get("stage") == 2 and pc.freight_port() == lot.dest:
		var job: Dictionary = w.jobs.get(str(lot.dest), {})
		if not job.is_empty():
			reserve = pc.YardSale.reserve(pc, job)
			if reserve < 0:return int(lot.fee)
	return amount(w, lot, route, reserve)


static func cash(pc, lot: Dictionary, route: Dictionary = {}) -> String:
	var value := quote(pc, lot, route)
	var approximate: bool = value != lot.fee and lot.get("stage", 0) != 3 \
			and (lot.get("stage") != 2 or pc.freight_port() != lot.dest)
	return ("≈" if approximate else "") + Sheet.cash(value)
