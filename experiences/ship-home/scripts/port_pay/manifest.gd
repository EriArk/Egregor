# SPDX-License-Identifier: GPL-3.0-or-later
extends RefCounted
## The SDK authenticates the transport. A manifest must also describe the
## current pilot, and all monetary fields must survive JSON without rounding.
const Money = preload("settlement.gd")
const STARTER := 1000
const LOT_COST := 100
const LOT_SPARKS := 10
const MAX_LOTS := 10

static func owner(pilot, profile: String, actor: String) -> bool:
	return not profile.is_empty() and not actor.is_empty() and pilot != null \
		and pilot.profile == profile and pilot.actor == actor and pilot.active()

static func read(data: Dictionary, pilot, profile: String, actor: String, last_cursor := -1) -> Dictionary:
	if data.get("player_id") != actor or not owner(pilot, profile, actor):
		return {}
	if not Money.whole(data.get("balance")):
		return {}
	var balance := int(data.balance)
	for key in ["spending", "outfitting", "vessels"]:
		if not data.get(key, false) is bool:
			return {}
	var version: Variant = data.get("payment_version", 1)
	if not Money.whole(version, 1, 2):
		return {}
	if version == 2 and not data.has_all(["starter_remaining", "freight_support"]):
		return {}
	var starter: Variant = null
	if data.has("starter_remaining"):
		if not Money.whole(data.starter_remaining, 0, mini(STARTER, balance)):
			return {}
		starter = int(data.starter_remaining)
	# Lifetime income is not the remaining balance. Do not subtract spent
	# credits from these counters or reconstruct them from the current cash.
	if not data.get("income", {}) is Dictionary or not Money.whole(data.get("freight_support", 0)):
		return {}
	var support := int(data.get("freight_support", 0))
	if version == 2 and support > balance - int(starter):
		return {}
	var totals := {}
	var room := Money.MAX_SAFE
	for key in data.get("income", {}):
		if not key is String or not Money.whole(data.income[key], 0, room):
			return {}
		totals[key] = int(data.income[key])
		room -= int(data.income[key])
	var result := {"version": int(version), "support": support, "balance": balance, "starter": starter, "income": totals, "exchange": {},
		"spending": false, "outfitting": data.get("outfitting", false), "vessels": data.get("vessels", false)}
	# Older read-only SDKs had no quote. A plain cursor enables purchases
	# but cannot authorize an exchange, even if the balance is positive.
	if not data.has("exchange"):
		return {} if data.get("spending", false) else result
	var raw: Variant = data.exchange
	if not raw is Dictionary or not Money.whole(raw.get("cursor"), maxi(0, last_cursor)):
		return {}
	result.spending = data.get("spending", false)
	result.exchange = {"cursor": int(raw.cursor)}
	if raw.size() == 1:
		return result
	if raw.get("policy") != "carrier-v1" \
			or not Money.whole(raw.get("cost"), LOT_COST, LOT_COST) \
			or not Money.whole(raw.get("sparks"), LOT_SPARKS, LOT_SPARKS) \
			or not Money.whole(raw.get("limit"), 0, MAX_LOTS):
		return {}
	# A legacy quote without eligible is usable for purchases only. Never
	# presume that an absent eligibility figure means the entire balance.
	if not raw.has("eligible"):
		return result
	var maximum := balance - int(data.get("starter_remaining", 0))
	maximum = maxi(0, maximum - support)
	if not Money.whole(raw.eligible, 0, maximum) or int(raw.limit) * LOT_COST > int(raw.eligible):
		return {}
	result.exchange.merge({"policy": "carrier-v1", "cost": LOT_COST, "sparks": LOT_SPARKS,
		"limit": int(raw.limit), "eligible": int(raw.eligible)})
	return result
