# SPDX-License-Identifier: GPL-3.0-or-later
extends RefCounted
## Only the local share leaves the ship at reservation. The other share is
## outside the regional money supply until a matching delivery is saved.
const MAX_SAFE := 9007199254740991
const MAX_INFLOW := 2147483647
const VERSION := 1

static func whole(value: Variant, low := 0, high := MAX_SAFE) -> bool:
	return (value is int or value is float) and is_finite(float(value)) \
		and value >= low and value <= high and int(value) == value

static func split(price: int, cash: int) -> Dictionary:
	var local := mini(price, cash)
	return {"local": local, "account": price - local}

# RegionDirector includes this amount once in its conservation check. Orders
# predating split_v (including armory) never took money out of captain_credits.
static func escrow(order: Variant) -> int:
	if not order is Dictionary:
		return -1
	if not order.has("split_v"):
		return -1 if order.has("local") or order.has("refund") else 0
	if order.split_v != VERSION or order.get("purpose") == "armory" \
			or not whole(order.get("price"), 1) or not whole(order.get("amount"), 1, int(order.price)) \
			or not whole(order.get("local")) or order.local + order.amount != order.price \
			or not order.get("profile") is String or order.profile.is_empty() \
			or not order.get("model") is String or order.model.is_empty() \
			or not order.get("refund", false) is bool:
		return -1
	return 0 if order.get("refund", false) else int(order.local)

static func receipt(order: Dictionary, data: Dictionary, refund := false) -> bool:
	# A retry can report a later cursor. A stale one cannot cover this debit.
	return data.get("player_id") == order.pilot and data.get("operation_id") == order.operation_id \
		and whole(data.get("amount"), int(order.amount), int(order.amount)) \
		and whole(data.get("balance")) and data.get("refunded", false) == refund \
		and whole(data.get("cursor"), int(order.cursor) + int(order.amount))
