# SPDX-License-Identifier: GPL-3.0-or-later
extends RefCounted
## Paid replays only. The first correspondence and its original ending
## remain personal. No payment, reservation or world changes on inspection.
const Post = preload("../personal_post.gd")
const Tariff = preload("../haul/tariff.gd")
const Bill = Tariff.Bill
const R = Post.R
const Pilot = preload("../passage_pilot.gd")
const Relay = preload("../residents/relay_route.gd")
const LEGACY := 12
const KEY := "mail_v1"
const PREFIX := "letter/"

# Standard drive, no optional bypass or purchased upgrade. ShipAvionics
# depends on the director, so use its fixed entry point without loading it.
const ENTRY_OFFSET := Vector3(0, 6, 700)


static func _leg(origin: int, dest: int) -> Dictionary:
	var a: Dictionary = R.CONTACTS[origin]
	var b: Dictionary = R.CONTACTS[dest]
	var hops := R.passage(a.sector, b.sector).size()
	if a.sector != b.sector and hops == 0:
		return {}
	var start: Vector3 = a.p if hops == 0 else ENTRY_OFFSET
	var delta: Vector3 = b.p - start
	var seconds := Tariff.CruiseLaw.seconds(Vector2(delta.x, delta.z).length()) if delta.length() >= 180.0 else 0.0
	return {"seconds": seconds + hops * (Relay.CHARGE + Relay.SHIFT) + Tariff.BERTH_SECONDS,
			"fuel": seconds * Tariff.CruiseLaw.FULL + hops * Relay.JUMP}


static func _circuit(stops: Array) -> Dictionary:
	var spent := 0.0
	var seconds := 0.0
	var tank := float(Bill.CAPACITY)
	var cost := 0
	for i in range(1, stops.size()):
		var origin: int = stops[i - 1]
		var dest: int = stops[i]
		if origin == dest:
			continue
		var leg := _leg(origin, dest)
		if leg.is_empty():
			return {}
		if R.services_hulls(origin):
			cost += Bill.fuel_price(tank, Bill.CAPACITY)
			tank = Bill.CAPACITY
		tank -= leg.fuel
		if tank < Pilot.RESERVE:
			return {}
		spent += leg.fuel
		seconds += leg.seconds
	cost += Bill.fuel_price(tank, Bill.CAPACITY)
	return {"seconds": ceili(seconds), "fuel": spent, "cost": cost, "stops": stops}


# If the direct circuit cannot fit in the tank, use actual service ports
# on the same atlas path. The three correspondence stops stay unchanged.
static func route(tale: Array, choice: int) -> Dictionary:
	if choice not in [0, 1] or tale.size() < 8:
		return {}
	var stops := [tale[2], tale[4], tale[6 + choice][2], tale[2]]
	for id in stops:
		if id not in R.PORT_CONTACT:
			return {}
	# Include an empty exit from an island, so returning the letter never
	# relies on an imaginary pump. No speculative return order.
	var refill := Tariff.service_from(stops.back())
	if refill < 0:
		return {}
	if refill != stops.back():
		stops.append(refill)
	var direct := _circuit(stops)
	if not direct.is_empty():
		return direct
	# Try one stop first. Passing a gate does not require docking there.
	var best := {}
	var via := [stops.front()]
	var optional: Array[int] = []
	for i in range(1, stops.size()):
		var origin: int = stops[i - 1]
		var dest: int = stops[i]
		var pumps := [Tariff.service_from(origin)]
		for sector: int in R.passage(R.CONTACTS[origin].sector, R.CONTACTS[dest].sector):
			pumps.append(R.GATE_CONTACT[sector])
		for pump: int in pumps:
			if pump in [origin, dest, via.back()] or not R.services_hulls(pump):
				continue
			optional.append(via.size())
			via.append(pump)
			var single := stops.duplicate()
			single.insert(i, pump)
			var candidate := _circuit(single)
			if not candidate.is_empty() and (best.is_empty() or candidate.seconds < best.seconds):
				best = candidate
		via.append(dest)
	if not best.is_empty():
		return best
	# Distant generated letters may need several stops. Only remove service
	# visits. The sender, both destinations and the empty exit are fixed.
	optional.reverse()
	for at in optional:
		var shorter := via.duplicate()
		shorter.remove_at(at)
		if not _circuit(shorter).is_empty():
			via = shorter
	return _circuit(via)


# One price before the reply. Cover either route without paying labour
# for a longer optional branch. Detours, waiting and replays do not stack.
static func quote(posts: Dictionary, key: String) -> Dictionary:
	if not key.begins_with(PREFIX):
		return {}
	var id := key.trim_prefix(PREFIX)
	if posts.get(id, {}).get("step") != 4:
		return {}
	var tale := Post.story(posts, id)
	var a := route(tale, 0)
	var b := route(tale, 1)
	if a.is_empty() or b.is_empty():
		return {}
	var reward := maxi(a.cost, b.cost) + ceili(mini(a.seconds, b.seconds) * Tariff.STANDARD_RATE)
	return {"fee": reward, "payer": int(tale[2])}


# Only a newly opened run receives KEY. It is a flat integer like step
# and at, so the existing replay restore path also handles JSON numbers.
static func fee(w, key: String) -> int:
	if w.replays.has(key):
		return int(w.replays[key].get(KEY, LEGACY))
	return int(quote(w.record.post, key).get("fee", 0))


static func escrow(snapshot: Dictionary, key: String, run: Dictionary) -> int:
	if not key.begins_with(PREFIX) or snapshot.record.post.get(key.trim_prefix(PREFIX), {}).get("step") != 4:
		return -1
	var now: int = snapshot.now
	if not Post.integer(run.get("step"), 1, 3) or not Post.integer(run.get("at"), 0, now):
		return -1
	var fields := 2 if run.step == 1 else 3
	if run.step != 1 and not Post.integer(run.get("path"), 0, 1):
		return -1
	if not run.has(KEY):
		return LEGACY if run.size() == fields else -1
	if run.size() != fields + 1 or not Post.integer(run[KEY], 1, 2147483647):
		return -1
	var firm := quote(snapshot.record.post, key)
	return int(run[KEY]) if firm.get("fee") == run[KEY] else -1
