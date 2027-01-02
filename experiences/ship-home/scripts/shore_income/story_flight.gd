# SPDX-License-Identifier: GPL-3.0-or-later
extends RefCounted
## Solo repeats use the ordinary ship and a single closed circuit.
## The captain can already be elsewhere when the journal opens.
const Rescue = preload("../derelict_rescue.gd")
const LARK := "call/lark"
const Cat = preload("../black_cat.gd")
const Sella = preload("../orchard_passage.gd")
const Postage = preload("postage.gd")
const Haul = Postage.Tariff
const Work = Haul.Work
const CAT := "call/cat"
const KEY := "flight_v1"
const LEGACY := 24


# V1 uses the same jump entry, braking, reserve and pump rounding as mail.
# A contact is a rendezvous, never a landing. Transfer the cat at both
# ends. Sella has one passenger manifest, just like a one-seat charter.
static func estimate(key: String) -> Dictionary:
	var first: int
	var last: int
	var handling: int
	match key:
		LARK:
			first = Rescue.POD
			last = Rescue.INFIRMARY
			handling = Haul.handling(2)
		CAT:
			first = Cat.CACHE
			last = Cat.CALLER
			handling = 2 * Haul.handling(1)
		Sella.CASE:
			first = Sella.ORCHARD
			last = Sella.ATOLL
			handling = Haul.handling(1)
		_:
			return {}
	var pump := Haul.service_from(first)
	if pump < 0:
		return {}
	var stops := [pump, first, last, pump]
	var trip := Postage._circuit(stops)
	if trip.is_empty():
		return {}
	# Mail includes berth time on every leg. Count it only at real pads.
	var travel := int(trip.seconds) - (stops.size() - 1) * Haul.BERTH_SECONDS
	var berths := 0
	for stop: int in stops.slice(1):
		if stop in Haul.R.BERTH_CONTACT:
			berths += Haul.BERTH_SECONDS
	# Replaying the capsule still needs a real pickup and evacuation,
	# but no independent EVA, missiles or long patrol on the way in.
	var terms := Work.commission(travel, berths, handling, 0, 0, trip.cost, 0, key == LARK)
	terms.stops = stops
	terms.burn = trip.fuel
	terms.berths = berths
	return terms


static func quote(key: String) -> int:
	return int(estimate(key).get("fee", 0))


# Flat integer fields survive the existing JSON restore. Validate this
# edition separately from settlement. Keep V1 readable when adding rates.
static func held(key: String, run: Dictionary) -> int:
	if not run.has(KEY):
		return LEGACY
	var amount: Variant = run[KEY]
	if not Postage.Post.integer(amount, 1, 2147483647):
		return -1
	var expected := LEGACY if key == Sella.CASE and run.has("arranged") else quote(key)
	return int(amount) if amount == expected else -1
