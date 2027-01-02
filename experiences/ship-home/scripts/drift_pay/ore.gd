# SPDX-License-Identifier: GPL-3.0-or-later
extends RefCounted
## Smelter v1. Only requested() reads the live books. A signed route can be
## rebuilt from the yard, watch and lot even after the warehouse has filled.
const Haul = preload("../haul/tariff.gd")
const R = Haul.R
const Price = preload("../haul/stock_price.gd")
const Yard = preload("../yard_production.gd")
const YardParts = preload("../yard_catalog.gd")
const SAMPLES := 2
const BATCH: int = Yard.INPUTS[SAMPLES]
const MAX_UNITS := 6
const SHIFT := 1800
# Same airlocks and rated EVA speed as drift_pay/rate.gd.
const AIRLOCK_SECONDS := Haul.Work.AIRLOCK_SECONDS
const EVA_SPEED := Haul.Work.EVA_SPEED
const PAY_STEP := 5


static func is_yard(port: int) -> bool:
	if not R.services_hulls(port):
		return false
	var site: Dictionary = R.CONTACTS[port]
	return site.get("shipyard", false) and Yard.recipe_at(site).get("inputs", {}).get(SAMPLES) == BATCH


static func _lot(units: Variant) -> bool:
	return Haul.Fund.whole(units, BATCH, MAX_UNITS) and int(units) % BATCH == 0


static func requested(w, port: int) -> int:
	if not is_yard(port) or w == null or not w.ports.has(str(port)) or not w.orbital.job.is_empty():
		return 0
	var slot := floori(float(w.now) / SHIFT)
	if w.orbital.paid({"port": port, "family": "mining", "slot": slot}):
		return 0
	var recipe: Dictionary = w.port_service(port)
	if recipe.get("inputs", {}).get(SAMPLES) != w.Yard.INPUTS[SAMPLES]:
		return 0
	var shop: Dictionary = w.ports[str(port)]
	var room: int = w.stock_room(port, SAMPLES)
	var gap: int = w.supply_gap(port, SAMPLES)
	# Dispatch may anticipate exports. Wait for physical space, including
	# inbound components, the running batch and a reserved plate casting.
	var capacity: int = shop.stock[recipe.good] + w.stock_room(port, recipe.good)
	var slots := Yard.output_slots(shop, capacity, recipe)
	var covered: int = w.MAX_STOCK - room
	var need := BATCH * mini(slots, Yard.BUFFER_BATCHES) - covered
	# Both estimates already include inbound ore. Never deduct it twice.
	var units := clampi(mini(gap, mini(room, need)), 0, MAX_UNITS)
	return units - units % BATCH


static func station(order: Dictionary) -> int:
	if order.get("sku") not in YardParts.VEINS or not _lot(order.get("units")):
		return 0
	# Quote against the last missing units of the standard buffer. This
	# remains reconstructible after the shipyard has used the delivery.
	var target := mini(Price.MAX_STOCK, BATCH * Yard.BUFFER_BATCHES)
	var total := 0
	for stock in range(target - int(order.units), target):
		total += Price.unit(SAMPLES, stock) + YardParts.premium(order.sku)
	return total


static func _nearer(a: Dictionary, b: Dictionary) -> bool:
	if a.distance != b.distance:
		return a.distance < b.distance
	if a.target != b.target:
		return a.target < b.target
	return a.sku < b.sku


static func _choices(port: int, units: int) -> Array:
	var origin: Dictionary = R.CONTACTS[port]
	var best := {}
	for target: int in R.DRIFT_CONTACT:
		var belt: Dictionary = R.CONTACTS[target]
		if belt.sector != origin.sector or belt.kind != "belt":
			continue
		var groups := {}
		for node: Dictionary in belt.plan.nodes:
			if node.sku not in YardParts.VEINS:
				continue
			if not groups.has(node.sku):
				groups[node.sku] = []
			groups[node.sku].append(node)
		for sku: String in groups:
			if groups[sku].size() < units:
				continue
			var row := {"sku": sku, "nodes": groups[sku], "target": target,
					"distance": origin.p.distance_to(belt.p)}
			if not best.has(sku) or _nearer(row, best[sku]):
				best[sku] = row
	# Rotate materials. Each uses its nearest viable belt, even on a tie.
	var choices := best.values()
	choices.sort_custom(_nearer)
	return choices


static func _route(choice: Dictionary, units: int) -> Array:
	# Private bucket of references. Never reorder the catalogue or mark it mined.
	var pool: Array = choice.nodes
	var steps := []
	var here := Vector3.ZERO
	for i in units:
		var nearest := 0
		for j in range(1, pool.size()):
			if here.distance_squared_to(pool[j].at) < here.distance_squared_to(pool[nearest].at):
				nearest = j
		var node: Dictionary = pool.pop_at(nearest)
		here = node.at
		steps.append({"point": here, "radius": node.radius, "label": YardParts.NAMES[choice.sku],
				"rock": node.key})
	return steps


static func _price(port: int, target: int, units: int, steps: Array) -> int:
	# A buyer-side round trip already prices both legs, handling, risk and
	# equipment. Replace the belt's fictitious berth with one ordinary EVA.
	var trip := Haul.price({"source": target, "dest": port, "units": units, "fee": 0}, port)
	var here := Vector3.ZERO
	var metres := 0.0
	for step: Dictionary in steps:
		metres += here.distance_to(step.point)
		here = step.point
	var outside := AIRLOCK_SECONDS + ceili((metres + here.length()) / EVA_SPEED)
	var seconds: int = trip.duration - Haul.BERTH_SECONDS + outside
	var ask: int = trip.costs + trip.equipment + trip.risk + Haul.Work.ordinary(seconds)
	return maxi(Haul.MIN_LOCAL, PAY_STEP * ceili(float(ask) / PAY_STEP))


static func plan(port: int, watch: int, units: int) -> Dictionary:
	if not is_yard(port) or not _lot(units) or watch < 0 or watch > floori(2147483647.0 / SHIFT):
		return {}
	var choices := _choices(port, units)
	if choices.is_empty():
		return {}
	var choice: Dictionary = choices[watch % choices.size()]
	var steps := _route(choice, units)
	return {"id": "smelter/v1/%d/%d/%d" % [port, watch, units], "family": "mining",
			"title": "Ore for the yard", "symbol": "ore", "slot": watch, "port": port,
			"target": choice.target, "distance": choice.distance, "seats": 0,
			"fee": _price(port, choice.target, units, steps), "sku": choice.sku,
			"units": units, "steps": steps}
