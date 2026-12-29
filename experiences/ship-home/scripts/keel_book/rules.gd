# SPDX-License-Identifier: GPL-3.0-or-later
extends RefCounted
## All amounts are existing regional credits. One reservation per private world.
const Channel = preload("../nearshore/channel.gd")
const Yard = preload("../yard_production.gd")
const Catalog = preload("../registry/catalog.gd")
const HOME := Channel.HOME
const VERSION := 1
const OPENING := 384
const CEILING := 512
const SHARE_DIVISOR := 4
const SERVICE_FLOOR := 3072
const COMPONENT := Yard.COMPONENTS
const SAMPLE := 2
const PIECES := 1
const FOUNDING_PRICE := 6 # RegionDirector.goods_unit_price(COMPONENT, opening free stock)
const RECEPTION := 4
const LESSONS := 8
const FLIGHT := 4
const ACTIONS := ["reserve", "frame", "paint", "trial", "issue"]
const STAGES := ["", "reserved", "framed", "painted", "trial", "issued"]
const WORKERS := ["Idra", "Brin", "Brin", "Idra", "Brin"]
const WAGES := [2, 8, 4, 3, 1]
const GENERAL := [6, 8, 10, 12, 14, 16]
const SPECIAL := [2, 3, 4, 5]
const KEEP := 12
const LIMIT := 2_147_483_647
const MAX_TOTAL := 9_007_199_254_740_991
const MAX_BYTES := 16384

static func exact(value: Variant, fields: Array) -> bool:
	return value is Dictionary and value.size() == fields.size() and value.has_all(fields)

static func whole(n: Variant, low: int = 0, high: int = LIMIT) -> bool:
	return (n is int or n is float) and n >= low and n <= high and n == int(n)

static func uuid(actor: String) -> String:
	if actor.length() not in [36, 43]:
		return ""
	var id := actor.to_lower().trim_prefix("player-")
	if id.length() != 36 or id == "00000000-0000-0000-0000-000000000000":
		return ""
	for i: int in id.length():
		if i in [8, 13, 18, 23]:
			if id[i] != "-":
				return ""
		elif id[i] not in "0123456789abcdef":
			return ""
	return id

static func serial(id: String) -> String:
	return "WF-" + ("nearshore/wayfarer/1/" + id).sha256_text().left(12).to_upper()

static func valid_key(key: String) -> bool:
	if key.length() != 32:
		return false
	for letter: String in key:
		if letter not in "0123456789abcdef":
			return false
	return true

static func price(index: int) -> int:
	var support := 0
	if index == 0:
		support = RECEPTION + LESSONS + FOUNDING_PRICE
	elif index == 3:
		support = FLIGHT
	return WAGES[index] + support

static func general_cost(applied: int, target: int) -> int:
	var cost := 0
	for i: int in range(applied, target):
		cost += GENERAL[i]
	return cost

static func maximum_support() -> int:
	var total := general_cost(0, GENERAL.size())
	for cost: int in SPECIAL:
		total += cost * Catalog.IDS.size()
	for i: int in ACTIONS.size():
		total += price(i)
	return total

# The game has a single till for residents and services at this port. Payments
# return there, outside the fund, exactly as for other local service charges.
static func spend(w, book: Dictionary, amount: int) -> void:
	book["cash"] -= amount
	w.ports[str(HOME)].credits += amount
