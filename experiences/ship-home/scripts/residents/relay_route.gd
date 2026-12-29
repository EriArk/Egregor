# SPDX-License-Identifier: GPL-3.0-or-later
extends RefCounted
## One home berth, two possible calls. Compute both directions in the
## director's seconds. No new contact, second clock or saved world vectors.
const HUB := 19
const TOWN := 14
const GARDEN := 12
const PASTURE := 13
const CARRIER := "meridian-rift/relay"
const SPEED := 64.0
# ship_avionics.gd depends on the director. Mirror its ordinary shift here
# without pulling the cockpit into the simulation.
const CHARGE := 3
const SHIFT := 4
const JUMP := 22


static func plan(w, source: int, check_passage := true) -> Dictionary:
	if source not in [GARDEN, PASTURE]:
		return {}
	var home: int = w.R.CONTACTS[HUB].sector
	var farm: int = w.R.CONTACTS[source].sector
	if w.R.CONTACTS[TOWN].sector != home or home == farm:
		return {}
	if check_passage and (w.R.passage(home, farm) != [farm] or w.R.passage(farm, home) != [home]):
		return {}
	var a: int = w.R.GATE_CONTACT[home]
	var b: int = w.R.GATE_CONTACT[farm]
	if not w.ports.has(str(a)) or not w.ports.has(str(b)) or w.R.CONTACTS[a].sector != home \
			or w.R.CONTACTS[b].sector != farm:
		return {}
	var first: float = w.distance_between(HUB, a)
	var last: float = w.distance_between(b, source)
	var outbound := maxi(12, ceili(first / SPEED))
	var inbound := maxi(12, ceili(last / SPEED))
	var burn: int = w.leg_fuel(HUB, a) + JUMP + w.leg_fuel(b, source)
	if burn > w.HAULER_TANK:
		return {}
	return {"a": a, "b": b, "first": outbound, "last": inbound, "burn": burn,
			"seconds": outbound + CHARGE + SHIFT + inbound, "metres": first + last}


# Buy a full crossing at the island if possible. A small shortfall (pumps
# restock in whole canisters) may be bunkered at the departure gate only.
# Fuel sealed there is not aboard the ship approaching that gate.
static func pumps(w, source: int, path: Dictionary) -> Dictionary:
	var result := {}
	for port: int in [HUB, source]:
		var gate: int = path.a if port == HUB else path.b
		var take := mini(path.burn, w.pump_stock(port))
		var topup: int = path.burn - take
		if take < w.leg_fuel(port, gate) or topup > maxi(0, w.pump_stock(gate) - w.PLATFORM_FLIGHT_RESERVE):
			return {}
		for site: int in [port, gate]:
			var pump: Dictionary = w.ports[str(site)]
			result[str(site)] = {"units": take if site == port else topup, "price": pump.pump_price}
	return result


# For the named manifest packer only. These exact pallets were bought
# above Meridian's own stores. Never grant ordinary exportable stock.
static func onward(source: int, dest: int, c: Dictionary) -> bool:
	return source == HUB and dest == TOWN and c.get("source") == HUB and c.get("phase") == "ready" \
			and c.get("origin") in [GARDEN, PASTURE] and not c.get("reserved", false) \
			and c.get("relay_id") is String and c.relay_id.begins_with(CARRIER + "/" + str(c.origin) + "/") \
			and c.get("sku") == ("flour" if c.origin == GARDEN else "milk")


static func _hold(w, site: int) -> Vector3:
	return w.R.contact_position(site, 0) + w.MOORING + Vector3(-42, 24, 31)


static func _pose(w, phase: String, site: int, to: int, start: int, end: int, at: float) -> Dictionary:
	var pos := _hold(w, site)
	var velocity := Vector3.ZERO
	var duration := float(maxi(1, end - start))
	var t := clampf((at - start) / duration, 0.0, 1.0)
	if phase == "flight":
		var delta := _hold(w, to) - pos
		var u := smoothstep(0.0, 1.0, t)
		pos += delta * u + Vector3.UP * 440.0 * u * (1.0 - u)
		velocity = (delta + Vector3.UP * 440.0 * (1.0 - 2.0 * u)) * 6.0 * t * (1.0 - t) / duration
	elif phase in ["loading", "unloading"]:
		var travel := minf(t, 1.0 - t) * duration
		var u := clampf(travel / w.APPROACH_TIME, 0.0, 1.0)
		var delta: Vector3 = w.R.contact_position(site, 0) + w.MOORING - pos
		pos += delta * smoothstep(0.0, 1.0, u)
		velocity = delta * 6.0 * u * (1.0 - u) / w.APPROACH_TIME * (1.0 if t < 0.5 else -1.0)
	# The gate handover is hidden. Never fly across the translation between
	# two unrelated local coordinate frames.
	var sector: int = w.R.CONTACTS[site].sector
	return {"carrier": CARRIER, "phase": phase, "site": site, "to": to, "sector": sector,
			"start": start, "until": end, "position": pos, "velocity": velocity,
			"speed": velocity.length(), "visible": phase != "shift"}


static func sample(w, trip: Dictionary, offset := 0.0) -> Dictionary:
	var at: float = w.now + w.fraction + offset
	if trip.is_empty():
		return _pose(w, "idle", HUB, HUB, 0, 0, at).merged({"units": 0, "fuel": 0, "sealed": 0})
	# The writer checked both passages. Rendering never runs a route search.
	var path := plan(w, trip.source, false)
	if path.is_empty():
		return {}
	var loaded: bool = trip.loaded > 0
	var origin: int = trip.source if loaded else HUB
	var dest: int = HUB if loaded else trip.source
	var gate: int = path.b if loaded else path.a
	var exit_gate: int = path.a if loaded else path.b
	var start: int = trip.loaded if loaded else trip.born
	var charge: int = start + (path.last if loaded else path.first)
	var jump := charge + CHARGE
	var exit_at := jump + SHIFT
	var arrive: int = start + path.seconds
	var pose: Dictionary
	if at < charge:
		pose = _pose(w, "flight", origin, gate, start, charge, at)
	elif at < jump:
		pose = _pose(w, "charge", gate, exit_gate, charge, jump, at)
	elif at < exit_at:
		pose = _pose(w, "shift", gate, exit_gate, jump, exit_at, at)
	elif at < arrive:
		pose = _pose(w, "flight", exit_gate, dest, exit_at, arrive, at)
	elif trip.dock > 0 and at < trip.dock + w.SERVICE_TIME:
		pose = _pose(w, "unloading" if loaded else "loading", dest, dest, trip.dock, trip.dock + w.SERVICE_TIME, at)
	else:
		pose = _pose(w, "queue", dest, dest, arrive, 0, at)
	# Charge each ordinary leg at departure, like Director.next_step.
	# A sealed purchase at the next gate or farm is never a second tank.
	var fuel: int = trip.pumps[str(origin)].units - w.leg_fuel(origin, gate)
	var sealed: int = 0 if loaded else path.burn
	if at < charge:
		sealed += trip.pumps[str(gate)].units
	else:
		fuel += trip.pumps[str(gate)].units
	if at >= jump:
		fuel -= JUMP
	if at >= exit_at:
		fuel -= w.leg_fuel(exit_gate, dest)
	pose.fuel = fuel
	pose.sealed = sealed
	pose.id = trip.id
	pose.source = trip.source
	pose.destination = dest
	pose.units = trip.units if loaded else 0
	return pose
