# SPDX-License-Identifier: GPL-3.0-or-later
extends RefCounted
## Supplement to the existing regional sale. Only the buyer's original
## purchase belongs in Receipt. No new salary or freight rate for NPCs.
const Haul = preload("../haul/tariff.gd")
const Fleet = preload("../fleet.gd")
const Receipt = preload("receipt.gd")
const Words = preload("../game_language.gd")
const VERSION := 1
const HOURS := 80.0
const BUFFER := 24
const FULL_SHIFT := 180
const HALF_SHIFT := 150
# Both private yard catalogues wrote income v1. Public build 88 had no
# supplement. Only the save reader may match the complete earlier schedule.
const YARD_V2 := {Fleet.HOME: 210_000, Fleet.INDUSTRIAL: Fleet.Rates.V2_BISON.price}


static func t(source: String) -> String:
	return Words.t(source, "wharf-income")


# Net additions to the native price. A normal launch must fit the existing
# spending cap. Price one productive round trip, never the number of recalls,
# actual damage, a distant parking spot or the length of a player's wait.
static func rates(home: int, dest: int, units: int, base: int, outside: bool) -> Dictionary:
	return _rates(home, dest, units, base, outside, false)


static func _rates(home: int, dest: int, units: int, base: int, outside: bool, previous: bool) -> Dictionary:
	var leg := Haul.price({"source":home, "dest":dest, "units":units, "fee":0}, home)
	var shift := FULL_SHIFT if units == 2 else HALF_SHIFT
	if outside:
		# V1 company_fee includes 8 per unit for the wharf, on top of freight.
		return {"v":VERSION, "pack":shift - Receipt.SHIFT, "own":leg.fee - (base - 8 * units)}
	var floor_pay := int(Receipt.LIMITS.back()) + BUFFER
	var row := {"v":VERSION, "pack":shift, "own":leg.fee + BUFFER}
	for hull: String in [Fleet.HOME, Fleet.INDUSTRIAL]:
		var capital: int = YARD_V2[hull] if previous else Fleet.MODELS[hull].price
		var use := ceili(capital * float(leg.duration) / (3600.0 * HOURS))
		row[hull] = use + floor_pay
	return row


# One shipment, one carrier. Retain the more expensive option until the
# handover so a recall, stop or transfer back to the locker cannot strand it.
static func reserve(row: Dictionary, packed_by_owner: bool) -> int:
	if row.is_empty(): return 0
	var pilot := maxi(row.get(Fleet.HOME, 0), row.get(Fleet.INDUSTRIAL, 0))
	return maxi(row.own, pilot) + (int(row.pack) if packed_by_owner else 0)


static func escrow(b: Dictionary) -> int:
	var order: Dictionary = b.get("order", {})
	var total := reserve(order.get("income", {}), order.get("expenses", {}).get("packing") == 0)
	var a: Dictionary = b.get("agreement", {})
	if a.has("income"):
		total += (int(a.left) - int(not order.is_empty())) * reserve(a.income, false)
	return total


static func extra(row: Dictionary, packing: int, hull := "") -> int:
	if row.is_empty(): return 0
	return (int(row.pack) if not packing else 0) + int(row.get("own" if hull.is_empty() else hull, 0))


static func owner(order: Dictionary, hull := "") -> int:
	return int(order.pay) + extra(order.get("income", {}), order.get("expenses", {}).get("packing", 0), hull)


static func refund(w, site: int, amount: int) -> void:
	if amount <= 0: return
	# Other traffic may have refilled the fund since booking. A surplus
	# stays in its region, never in either workshop or the captain's purse.
	var returned: int = w.authority.recycle(amount)
	w.ports[str(site)].credits += amount - returned


# Called once at the physical sale. The wharf has already paid the shift.
static func finish(w, b: Dictionary, delegated: bool, outside: bool) -> int:
	b.erase("last_income")
	var lot: Dictionary = b.order
	if not lot.has("income"): return 0
	var row: Dictionary = lot.income
	var cost: Dictionary = lot.expenses
	var paid := extra(row, cost.packing, cost.hull if delegated else "")
	refund(w, b.home, reserve(row, cost.packing == 0) - paid)
	b.last_income = row.duplicate()
	if outside:
		w.captain_credits += paid
		return 0
	return paid


# Read an old or new completed sale without retroactively awarding it.
static func result(b: Dictionary, outside: bool) -> int:
	var bill: Dictionary = b.receipt
	var costs: Dictionary = bill.expenses
	var row: Dictionary = b.get("last_income", {})
	var paid := extra(row, costs.packing, costs.hull if bill.delegated else "")
	if outside:
		return costs.packing + int(row.get("pack", 0)) + int(costs.get("delivery", 0)) + paid
	return bill.pay + paid - bill.spent


static func normalize(b: Dictionary) -> void:
	for row: Dictionary in [b.order.get("income", {}), b.get("agreement", {}).get("income", {}), b.get("last_income", {})]:
		for key in row:
			row[key] = int(row[key])


static func _matches(row: Variant, expected: Dictionary) -> bool:
	if not row is Dictionary: return false
	if expected.size() != row.size(): return false
	for key: String in expected:
		if not Haul.Fund.whole(row.get(key), expected[key], expected[key]): return false
	return true


static func _valid_rate(row: Variant, home: int, dest: int, units: int, base: int, outside: bool) -> bool:
	if _matches(row, rates(home, dest, units, base, outside)): return true
	return not outside and _matches(row, _rates(home, dest, units, base, false, true))


# Use only after validating the underlying order, receipt and agreement.
static func valid(b: Dictionary, outside: bool) -> bool:
	var lot: Dictionary = b.order
	if lot.has("income"):
		if not lot.has("expenses") or not _valid_rate(lot.income, b.home, lot.dest, lot.units, lot.pay, outside): return false
	if b.has("last_income"):
		if not b.has("receipt"): return false
		var r: Dictionary = b.receipt
		if not _valid_rate(b.last_income, b.home, r.dest, r.units, r.pay, outside): return false
	if not b.has("agreement"): return true
	var a: Dictionary = b.agreement
	if outside: return false
	if not lot.is_empty() and a.get("income") != lot.get("income"): return false
	if not a.has("income"): return true
	return _valid_rate(a.income, b.home, a.dest, 2, 0, false)
