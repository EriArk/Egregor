# SPDX-License-Identifier: GPL-3.0-or-later
extends RefCounted
## Only the account travels in the regional simulation. Keep the route
## calculator, ship interface and passenger record out of this dependency.
const LIMIT := 2_147_483_647
const VERSION := 1
const BINDING := &"_settler_launch_fund"
# #45 §8, three passage budgets of 18,000. Freeze the opening balance even
# if a later price list changes the project example or the mobilisation rate.
const CAPITAL := 54_000


static func _number(n: Variant, upper := LIMIT) -> bool:
	return (n is int or n is float) and n >= 0 and n <= upper and n == int(n)


# RegionDirector's structural check. A missing account cannot initialise one.
# The independent log check below is also required before accepting a home.
static func money(account: Variant, now: Variant) -> int:
	if not _number(now) or not account is Dictionary or account.size() != 7:
		return -1
	if not _number(account.get("version")) or account.version != VERSION:
		return -1
	if not _number(account.get("opening")) or account.opening != CAPITAL:
		return -1
	if not _number(account.get("serial")) or not _number(account.get("at"), int(now)):
		return -1
	if not _number(account.get("held")) or not _number(account.get("cash"), LIMIT - int(account.held)):
		return -1
	if not account.get("seal") is String or account.seal.length() != 64 or not account.seal.is_valid_hex_number():
		return -1
	if account.serial == 0 and (account.at != 0 or account.held != 0 or account.cash != CAPITAL):
		return -1
	return int(account.cash) + int(account.held)
