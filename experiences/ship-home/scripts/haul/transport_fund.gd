# SPDX-License-Identifier: GPL-3.0-or-later
extends RefCounted
## The regional transport authority contracts independent ships. The port
## still funds the goods and domestic carriage. Only the difference is
## underwritten, out of finite working capital, never a per-tick grant.
## Book entries are in local credits, never account money or Sparks.
const CAPITAL := 1200000
const LIMIT := 2147483647
const VERSION := 1
var book: Dictionary = {}

func cash() -> int:
	return CAPITAL + int(book.get("returned", 0)) - int(book.get("spent", 0))

# Rebuilt from the captain's one signed freight job. Other commissions
# cannot spend its promised supplement, even after a restart.
var freight := 0

# Session only. Keep holds through restore(book) on a failed save.
var _holds: Dictionary = {}

func covers(amount: int) -> bool:
	if amount < 0 or amount > cash():
		return false
	var total := amount + freight
	for cap in _holds.values():
		total += int(cap)
	return total <= cash() and int(book.get("spent", 0)) + total <= LIMIT

func can_hold(key: String, ceiling: int) -> bool:
	return not key.is_empty() and not _holds.has(key) and ceiling > 0 and covers(ceiling)

func hold(key: String, ceiling: int) -> bool:
	if not can_hold(key, ceiling):
		return false
	_holds[key] = ceiling
	return true

# A workshop can keep its exclusive order key while a port pays, or
# while its wage is already deducted during the synchronous save.
func reservation(key: String) -> int:
	return _holds.get(key, -1)

func exchange_hold(key: String, before: int, after: int) -> bool:
	if key.is_empty() or before < -1 or after < 0 or reservation(key) != before:
		return false
	var increase := after - maxi(before, 0)
	if increase > 0 and not covers(increase):
		return false
	_holds[key] = after
	return true

func release(key: String) -> void:
	_holds.erase(key)

func pay_held(key: String, amount: int) -> bool:
	if amount <= 0 or amount > _holds.get(key, 0):
		return false
	var cap: int = _holds[key]
	_holds.erase(key)
	var ok := spend(amount)
	# Synchronous save owns the result. Only release() ends its hold.
	_holds[key] = cap
	return ok

func spend(amount: int) -> bool:
	if not covers(amount):
		return false
	if amount > 0:
		if book.is_empty():
			book = {"v": VERSION, "spent": 0, "returned": 0}
		book.spent += amount
	return true

# Only recycle real takings, up to outstanding expenditure. Never sweep a
# standing port balance or an order's escrow, never turn waiting into cash.
func recycle(amount: int) -> int:
	var paid := mini(maxi(0, amount), CAPITAL - cash())
	if paid > 0:
		book.returned += paid
	return paid

static func whole(n: Variant, low: int = 0, high: int = LIMIT) -> bool:
	return (n is int or n is float) and n >= low and n <= high and int(n) == n

static func balance(raw: Variant) -> int:
	if not raw is Dictionary:
		return -1
	if raw.is_empty():
		return CAPITAL
	if raw.size() != 3 or raw.get("v") != VERSION or not whole(raw.get("spent")) \
			or not whole(raw.get("returned"), 0, int(raw.spent)):
		return -1
	var left := CAPITAL + int(raw.returned) - int(raw.spent)
	return left if left >= 0 else -1

func restore(raw: Dictionary) -> void:
	book = raw.duplicate()
	for key: String in book:
		book[key] = int(book[key])
