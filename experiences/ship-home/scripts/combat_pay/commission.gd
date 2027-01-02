# SPDX-License-Identifier: GPL-3.0-or-later
extends RefCounted
## A watch lasts one session. Its hold stays in the authority until the
## owning save has succeeded (clear/reset), including a failed-save retry.
## Regional restore rolls back both balances without discarding the hold.
const Rates = preload("rates.gd")
var rate := {}
var _fund
var _key := ""
var _world := 0


static func available(w, key: String, offer: Dictionary) -> bool:
	var fund = w.get("authority")
	return not offer.is_empty() and fund != null and fund.has_method("can_hold") \
			and fund.has_method("hold") and fund.has_method("pay_held") and fund.has_method("release") \
			and fund.can_hold(key, offer.max)


func reserve(w, key: String, offer: Dictionary) -> bool:
	if _fund != null or not available(w, key, offer) or not w.authority.hold(key, offer.max):
		return false
	_fund = w.authority
	_world = w.get_instance_id()
	_key = key
	rate = offer.duplicate()
	return true


func release() -> void:
	if _fund != null:
		_fund.release(_key)
		_fund = null
	_world = 0
	_key = ""
	rate = {}


func amount(bonus: bool) -> int:
	if rate.is_empty():
		return 0
	return rate.max if bonus else rate.base


# Only the caller with the verified physical return may claim. Its
# serial/mark guards the same return across callbacks and save retries.
func transfer(w, bonus: bool) -> int:
	if _fund == null or _world != w.get_instance_id() or w.authority != _fund:
		return 0
	var paid := amount(bonus)
	if paid <= 0 or not _fund.pay_held(_key, paid):
		return 0
	w.captain_credits += paid
	return paid


func _notification(what: int) -> void:
	if what == NOTIFICATION_PREDELETE and is_instance_valid(_fund):
		_fund.release(_key)
