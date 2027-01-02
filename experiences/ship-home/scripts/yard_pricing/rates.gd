# SPDX-License-Identifier: GPL-3.0-or-later
extends RefCounted
## Yard prices in whole credits. Only new, fully serviced ships are quoted.
## A market value is neither an offer to buy back a ship nor a starter debit.
const Bill = preload("../ship_service/bill.gd")
const VERSION := 3
const SELLABLE := ["bison"]
const NEW_CONDITION := 100
const FUEL := Bill.CAPACITY * Bill.FUEL_PRICE
const MISSILES := Bill.MAGAZINE * Bill.MISSILE_PRICE
const STOCK := FUEL + MISSILES

# A pressure frame with fixed bays, then its factory systems. Bison's
# industrial frame handles six assay units and carries a powered ore sorter.
# The six optional upgrades below are NOT fitted to a new hull.
const STANDARD := 28_950
const SORTER := 10_000
# Calibrate a working hull from net proceeds, never the customer's balance.
# Threshold – Long Window, unmodified first ship, no return load. Reserve one
# full tank and a first fitting. No boost, advance, startup cash or rare jobs.
const NET_ROUND := 950 - 117
const ROUNDS_PER_HOUR := 5
const SECOND_SHIP_HOURS := 20
# First recorded delivery, incl. filling the starter's tank. Keep a dock wage.
const ECONOMISER := floori((965 - 249 - 200) / 50.0) * 50
const HULL_BUDGET := NET_ROUND * ROUNDS_PER_HOUR * SECOND_SHIP_HOURS - FUEL - ECONOMISER
# Preserve the two-to-one frame ratio, after pricing the actual kit and stock.
const FRAME := floori((HULL_BUDGET - STANDARD - SORTER - STOCK) / 10_000.0) * 5_000
const HULLS := {
	"saucer": {"frame": FRAME, "modules": STANDARD},
	"bison": {"frame": 2 * FRAME, "modules": STANDARD + SORTER},
}
const MARKET := {
	"saucer": HULLS.saucer.frame + HULLS.saucer.modules + STOCK,
	"bison": HULLS.bison.frame + HULLS.bison.modules + STOCK,
}

# Entry choices trade cooling, cruise fuel or boost energy against the
# captain's remaining cash. An inductor improves recharge, not engine thrust.
const KITS := {
	"radiator": 450, "economiser": ECONOMISER, "capacitor": 850,
	"scanner": 2_500, "inductor": 3_600, "regulator": 4_800,
}

# Settlement only. No old amount is offered to a new customer.
const LEGACY := {
	"bison": 460, "economiser": 180, "capacitor": 220, "scanner": 90,
	"radiator": 160, "inductor": 190, "regulator": 240,
}


static func quote(sku: String) -> Dictionary:
	if sku in KITS:
		return {"v": VERSION, "sku": sku, "kind": "module", "price": KITS[sku]}
	if sku not in HULLS:
		return {}
	var hull: Dictionary = HULLS[sku]
	return {"v": VERSION, "sku": sku, "kind": "vessel", "price": MARKET[sku],
			"frame": hull.frame, "condition": NEW_CONDITION, "modules": hull.modules,
			"fuel": Bill.CAPACITY, "fuel_cost": FUEL, "missiles": Bill.MAGAZINE,
			"missile_cost": MISSILES}


# A reserved v2 purchase can finish or be refunded after a catalogue change.
# Keep the entire specification fixed, including the stock and unmodified SKUs.
const V2_KITS := {"radiator": 450, "economiser": 650, "capacitor": 850,
		"scanner": 2_500, "inductor": 3_600, "regulator": 4_800}
const V2_BISON := {"v": 2, "sku": "bison", "kind": "vessel", "price": 400_000,
		"frame": 360_000, "condition": 100, "modules": 38_950,
		"fuel": 100, "fuel_cost": 300, "missiles": 3, "missile_cost": 750}


# Validates price only, for both new orders and restored debits. Identity,
# site, ownership, receipt and funds are checked separately by the wallet.
static func matches_debit_price(order: Dictionary) -> bool:
	var sku: Variant = order.get("purpose")
	if not sku is String or (sku not in SELLABLE and sku not in KITS):
		return false
	if not order.has("yard_quote"):
		return not order.has("split_v") and sku in LEGACY and _same(order.get("price"), LEGACY[sku])
	var saved: Variant = order.yard_quote
	if not saved is Dictionary:
		return false
	var expected := quote(sku)
	if _same(saved.get("v"), 2):
		if sku == "bison":
			expected = V2_BISON
		elif sku in V2_KITS:
			expected = {"v": 2, "sku": sku, "kind": "module", "price": V2_KITS[sku]}
		else:
			return false
	if saved.size() != expected.size() or not _same(order.get("price"), expected.price):
		return false
	# JSON turns whole numbers into floats. Compare each field without
	# rounding fractional amounts or accepting a string in place of a count.
	for key in expected:
		if not _same(saved.get(key), expected[key]):
			return false
	return true


static func _same(value: Variant, expected: Variant) -> bool:
	if expected is int:
		return (value is int or value is float) and value == expected
	return value is String and value == expected


# available is wallet.total(), which already includes local cash and only
# spendable account funds. Reserve is advice, never an extra debit or a loan.
static func compare(price: int, cash: int, available: int, reserve := 0) -> Dictionary:
	if price < 0 or cash < 0 or available < cash or reserve < 0:
		return {}
	var left := available - price
	return {"price": price, "cash": cash, "available": available,
			"cash_due": mini(cash, price), "account_due": mini(available - cash, maxi(0, price - cash)),
			"left": maxi(0, left), "missing": maxi(0, -left),
			"reserve": reserve, "shortfall": maxi(0, reserve - left),
			"can_pay": left >= 0, "can_return": left >= reserve}
