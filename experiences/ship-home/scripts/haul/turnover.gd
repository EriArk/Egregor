# SPDX-License-Identifier: GPL-3.0-or-later
extends RefCounted
## Share a completed sale inside the purchase's existing save. Never sweep
## a standing till, process old receipts or create a second source of cash.
const Fund = preload("transport_fund.gd")
const Income = preload("../workrooms/income.gd")
const DriftRate = preload("../drift_pay/rate.gd")


# These supplements have already left the authority. Leave room to return
# them to the same payer. Freight and live holds are still IN cash().
static func _room(w, cash: int) -> int:
	var room := Fund.CAPITAL - cash
	var orbit = w.get("orbital")
	if orbit != null and not orbit.job.is_empty():
		var active: Dictionary = orbit.save().active
		# Old assignments and signal jobs were paid entirely by the station.
		if active.has("pay"):
			var pay: Dictionary = active.pay
			if not DriftRate.has_escrow(pay.get("v")) or not Fund.whole(pay.get("fee"), 1) \
					or not Fund.whole(pay.get("station"), 0, int(pay.fee)) or pay.fee != orbit.job.fee:
				return 0
			room -= int(pay.fee) - int(pay.station)
	# Includes the unused trips in a signed agreement, with its current
	# shipment counted once. Completed receipts cannot reserve money again.
	for shop in [w.get("company"), w.get("workshop")]:
		if shop == null:
			continue
		var outstanding := Income.escrow(shop.book)
		if outstanding < 0:
			return 0
		room -= outstanding
	return maxi(0, room)


# Call only after delivery and crediting the FULL price at the selling port.
# The caller owns rollback of the port, purchase and player balances. The
# returned snapshot is only for restoring the same authority on save failure.
static func sale(w, site: int, prior_till: int, price: int, personal: int) -> Dictionary:
	if personal < 2 or personal > price or prior_till < 0 or not w.get("authority") is Fund:
		return {}
	var fund: Fund = w.authority
	var cash := Fund.balance(fund.book)
	if cash < 0 or cash >= Fund.CAPITAL:
		return {}
	var port: Dictionary = w.ports.get(str(site), {})
	if port.get("credits") != prior_till + price:
		return {}
	# new_work_budget already protects the next wage, meal and open orders.
	var excess: int = w.new_work_budget(site) - w.STATION_FLOAT
	if excess <= 0:
		return {}
	@warning_ignore("integer_division")
	var share := mini(personal / 2, mini(excess, _room(w, cash)))
	if share <= 0:
		return {}
	var prior := fund.book.duplicate()
	var returned := fund.recycle(share)
	port.credits -= returned
	return prior


static func rollback(w, prior: Dictionary) -> void:
	if not prior.is_empty():
		w.authority.restore(prior)
