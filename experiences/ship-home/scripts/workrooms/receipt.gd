# SPDX-License-Identifier: GPL-3.0-or-later
extends RefCounted
## A single running cost sheet and the last signed delivery. Historical
## prices never use today's pump or a later pilot assignment. These are
## receipts, not money held in addition to the order or either cashbox.
const Fleet = preload("../fleet.gd")
const R = preload("../egregore_regions.gd")
const SHIFT := 4
const PILOT := 5
const LIMITS := [0, 12, 24, 48, 96]


static func number(v: Variant, low: int, high: int) -> bool:
	return (v is int or v is float) and v >= low and v <= high and v == int(v)


static func begin(w, shop, packing: int) -> void:
	shop.book.order.expenses = {"opened": w.now, "packing": packing, "wages": 0, "fuel": 0,
		"fuel_units": 0, "recalled": 0, "hull": ""}


static func launch(shop, plan: Dictionary) -> void:
	var charge: Dictionary = shop.book.order.get("expenses", {})
	if charge.is_empty(): return # no breakdown for a lot packed before receipts
	charge.wages += PILOT
	charge.fuel += plan.cost - PILOT
	charge.fuel_units += plan.fuel
	charge.hull = plan.hull


static func recall(order: Dictionary) -> void:
	if order.has("expenses"): order.expenses.recalled += 1


static func sign(w, shop, delegated: bool) -> void:
	var b: Dictionary = shop.book
	var order: Dictionary = b.order
	if not order.has("expenses"):
		b.erase("receipt")
		return
	b.receipt = {"at": w.now, "dest": order.dest, "units": order.units, "raw": order.raw,
		"pay": order.pay, "spent": order.spent, "sold": b.sold, "delegated": delegated,
		"expenses": order.expenses.duplicate()}


static func normalize(b: Dictionary) -> void:
	var active: Dictionary = b.get("order", {})
	var finished: Dictionary = b.get("receipt", {})
	for row: Dictionary in [finished, active.get("expenses", {}), finished.get("expenses", {})]:
		for key in row:
			if row[key] is float: row[key] = int(row[key])


static func _valid(b: Dictionary, order: Dictionary, now: int, signed_off: bool) -> bool:
	var e: Variant = order.get("expenses")
	if not e is Dictionary or e.size() != (8 if e.has("delivery") else 7): return false
	if e.has("delivery") and (not signed_off or order.delegated or not number(e.delivery, 1, order.pay)): return false
	if not number(e.get("opened"), 0, now) or not number(e.get("packing"), 0, SHIFT): return false
	if int(e.packing) not in [0, SHIFT]: return false
	if e.packing and not b.hand: return false
	var spent: int = order.spent
	if not number(e.get("wages"), 0, spent) or int(e.wages) % PILOT: return false
	if not number(e.get("fuel"), 0, spent) or int(e.fuel) + int(e.wages) + int(e.packing) + int(e.get("delivery", 0)) != spent: return false
	if not number(e.get("fuel_units"), 0, int(e.fuel)): return false
	@warning_ignore("integer_division")
	var attempts: int = int(e.wages) / PILOT
	if not number(e.get("recalled"), 0, attempts): return false
	if attempts == 0:
		if e.get("hull") != "" or e.fuel != 0 or e.fuel_units != 0: return false
	elif not b.pilot or not e.get("hull") is String or not Fleet.MODELS.has(e.hull) or e.fuel_units < attempts:
		return false
	if signed_off:
		return attempts == int(e.recalled) + int(order.delegated)
	if b.flight.get("phase") in ["pickup", "outbound"]:
		if not b.flight.has("hull"): return false
		return attempts == int(e.recalled) + 1 and e.hull == b.flight.hull
	if order.stage == "packing" and (attempts or e.packing != SHIFT): return false
	return attempts == int(e.recalled)


static func valid(b: Dictionary, now: int, ports: Dictionary, prices: Array) -> bool:
	if b.order.has("expenses"):
		if b.order.is_empty() or not _valid(b, b.order, now, false): return false
	if not b.has("receipt"): return true
	var r: Variant = b.receipt
	if not r is Dictionary or r.size() != 9 or not r.get("delegated") is bool: return false
	if not number(r.get("at"), 0, now) or not number(r.get("dest"), 0, R.CONTACTS.size()-1): return false
	if not ports.has(int(r.dest)): return false
	if not number(r.get("units"), 1, 2) or not number(r.get("sold"), int(r.units), int(b.sold)) or r.sold != b.sold: return false
	if not number(r.get("spent"), 0, LIMITS.back()) or not number(r.get("pay"), 1, 1000): return false
	if r.delegated and b.runs == 0: return false
	var raw: int = prices[ports[int(b.home)][0]] * int(r.units)
	if not number(r.get("raw"), raw, raw*2): return false
	if b.order.has("expenses") and b.order.expenses.opened < r.at: return false
	return _valid(b, r, int(r.at), true)
