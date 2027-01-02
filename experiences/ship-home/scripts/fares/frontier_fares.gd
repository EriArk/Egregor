# SPDX-License-Identifier: GPL-3.0-or-later
extends RefCounted
## Quotes in personal campaign credits. No reservations, receipts of payment,
## fuel grants or changes to the captain's log. Only the contract owns those.
const Trip = preload("../atlas_expedition.gd")
const Needs = preload("../firstshift/need.gd")
const Jobs = preload("../vocations/roles.gd")
const Wallet = preload("../credit_wallet.gd")

const LIMIT := 2_147_483_647 # Regional ledger limit, exact on a JSON round trip.
const VERSION := 1
# V2 is a commissioned move. Same route, same total. The operator of
# the towing ship now earns the ship rate. Former pilot-only slips stay V1.
const COMMISSION := 2
# Packed agreement. All fields before TOTAL are pricing inputs.
enum Slip { VERSION, SITE, KIND, LINKS, BURN, JUMP, TANK, PRICE, RISK, VALUE, COLLECT, TOTAL, SIZE }
const KINDS := ["kit", "charter", "escort", "freight"]
# #45 §§6–8. The starter figure is a reference, never an endowment.
const REFERENCE := {"bun_pair": 3, "bread": 6, "cake": 40, "starter": 1000, "tank": 300}
const PROJECT := {"survey": 4000, "passage": 18000, "materials": 45000, "power": 22000,
		"water": 12000, "food": 5000, "equipment": 28000, "pier": 16000}
# V1 mobilisation per assignment, including the launch and its own life support.
# Pilot time uses the midpoint of #20's normal active hourly range.
const RATES := {"local": 400, "regional": 1500, "launch": 12000, "hour": 10000}


static func _amount(n: Variant, limit := LIMIT) -> bool:
	return (n is int or n is float) and n >= 0 and n <= limit and n == int(n)


static func _ceil_ratio(n: int, d: int) -> int:
	@warning_ignore("integer_division")
	return (n + d - 1) / d


# Atlas uses one drive charge per off-grid transition, even when the flight
# has many four-second hops. The landing leg is in metres, not Atlas units.
static func _leg(chart, origin: Trip.Plan, start: int, dest: Trip.Plan, end: int) -> Dictionary:
	var a: Vector3 = origin.echoes[start].p
	var b: Vector3 = dest.echoes[end].p
	var bounds: Array[float] = []
	for e in dest.echoes:
		# Same flight envelopes as tests/atlas_approach, conservative for relics.
		bounds.append(e.land.radius * 3.17 + 12. if e.kind == "island" else (143. if e.kind == "station" else 740.))
	var hops := 0
	var field := 0.
	var at := Trip.ARRIVE
	if origin.id == dest.id:
		at = a + a.direction_to(b) * (bounds[start] + Trip.Approach.STOP)
	else:
		var from: Vector3 = chart.positions[origin.id] + a * Trip.R.MAP_SCALE
		var path := Trip.path(chart, from, chart.positions[dest.id])
		hops = path.size() - 1
		for i in hops:
			field += path[i].distance_to(path[i + 1])
	var turns := Trip.Approach.course(at, dest.echoes, bounds, end)
	var span := 0.
	for p in turns:
		span += at.distance_to(p)
		at = p
	span += maxf(0., at.distance_to(b) - bounds[end] - Trip.Approach.STOP)
	return {"hops": hops, "field_milli": roundi(field * 1000.), "metres": ceili(span),
			"turns": turns.size(), "cruise_s": ceili(span / Trip.R.CRUISE_SPEED)}


# The staffed office is the contractual origin, not the player's last
# position. Flying to a more distant pier cannot increase the offer.
static func _route(book, id: int, kind: String, collect: bool) -> Dictionary:
	if id < 24 or id >= book.LIMIT or kind not in KINDS:
		return {}
	var chart = book.catalogue()
	var region := floori(id / 6.)
	var slot := id % 6
	if Trip.Plan.kind_at(chart, region, slot) != "island":
		return {}
	var plan := Trip.Plan.new(chart, region)
	var office: int = book.Freight.office(chart, region)
	if office < 0 or Trip.Plan.kind_at(chart, office, 0) != "station":
		return {}
	var port := plan if office == region else Trip.Plan.new(chart, office)
	var station: int = book.site(office, 0)
	var island := plan.echoes[slot]
	var shipment := kind == "freight"
	var launch := kind in ["charter", "escort"]
	if (launch and plan.settled) or (collect and (not shipment or not plan.settled)):
		return {}
	var leg := _leg(chart, plan, slot, port, 0) if shipment else _leg(chart, port, 0, plan, slot)
	if collect: # A local offer taken at the exchange includes the trip to the crate.
		var pickup := _leg(chart, port, 0, plan, slot)
		for key in leg:
			leg[key] += pickup[key]
	var sku := "equipment"
	var item := ""
	if shipment:
		sku = book.TRADE[island.habitat.biome][1]
	elif not launch:
		var craft: String = island.get("district", Needs.Survey.COLONIES[island.habitat.biome])
		sku = "kit/" + book.Yards.family(craft)
		item = book.Yards.blueprint(craft)[1]
	leg.merge({"source": id if shipment else station, "receiver": station if shipment else id,
			"collect": collect, "sku": sku, "part": item, "units": 1, "passengers": 3 if launch else 0,
			"jumps": int(region != office), "island": island})
	return leg


# A supplier's existing one-unit appraisal (e.g. YardParts.lot) is for
# disclosure only. Neither a barter item nor a harvest cooldown is a price.
static func _value(lot: Variant, sku: String) -> Variant:
	if lot == null:
		return null
	if not lot is Dictionary or not lot.get("sale") is String or lot.sale != sku:
		return -1
	if not _amount(lot.get("units"), 1) or lot.units != 1:
		return -1
	return int(lot.cr) if _amount(lot.get("cr")) else -1


static func quote(book, avionics, id: int, kind: String, terms := {}) -> Dictionary:
	if book == null or avionics == null:
		return {}
	for key in terms:
		if key not in ["collect", "lot", "risk", "tank_price"]:
			return {}
	if not terms.get("collect", false) is bool or not _amount(terms.get("risk", 0)):
		return {}
	var route := _route(book, id, kind, terms.get("collect", false))
	if route.is_empty():
		return {}
	var goods: Variant = _value(terms.get("lot"), route.sku)
	var tank: Variant = terms.get("tank_price", Wallet.fuel_price(0., avionics.TANK))
	if goods == -1 or not _amount(tank) or not _tank_price(int(tank)):
		return {}
	var links := Needs.links(book, id)
	var burn := roundi(avionics.cruise_burn(1.) * 1000.)
	var version := COMMISSION if kind == "escort" else VERSION
	var inputs := [version, id, kind, links, burn, int(avionics.JUMP_COST), int(avionics.TANK),
			int(tank), int(terms.get("risk", 0)), goods, route.collect]
	return _calculate(route, inputs)


static func _tank_price(n: int) -> bool:
	# Actual retail price in 77 or an approved full-tank quote from #45.
	return n == 25 or (n >= 200 and n <= 400)


static func _calculate(route: Dictionary, inputs: Array) -> Dictionary:
	var profile := Needs.survey(route.island, inputs[Slip.LINKS])
	route.erase("island")
	var kind: String = inputs[Slip.KIND]
	var shift: int = inputs[Slip.JUMP] * route.jumps
	var cruise := _ceil_ratio(inputs[Slip.BURN] * route.cruise_s, 1000)
	var units := shift + cruise
	if units > inputs[Slip.TANK]:
		return {}
	var fuel := _ceil_ratio(units * inputs[Slip.PRICE], inputs[Slip.TANK])
	var covered := fuel if kind == "escort" else 0 # Jump and automatic approach are stamped.
	var seconds: int = route.hops * int(Trip.HOP) + route.cruise_s
	var base := "launch" if route.passengers else ("regional" if route.jumps else "local")
	var missing: int = profile.needs[Needs.CHART]
	# Allow once for an uncovered approach, not for every missing map in town.
	var parts := {"mobilisation": RATES[base], "time": _ceil_ratio(seconds * RATES.hour, 3600),
			"loading": Jobs.JOBS.stevedore.pay, "fuel": fuel,
			"shortage": Jobs.JOBS.cartographer.pay if missing > 0 else 0,
			"complexity": Jobs.JOBS.navigator.pay if profile.rock or route.turns > 0 else 0,
			"risk": inputs[Slip.RISK]}
	var total := 0
	for amount: int in parts.values():
		total += amount
	if total > LIMIT:
		return {}
	route.merge({"seconds": seconds, "jump_fuel": shift, "cruise_fuel": cruise, "missing_charts": missing})
	var captain := kind in ["escort", "freight"]
	var fee := total - covered
	var expenses: int = parts.loading + fuel - covered
	return {"version": inputs[Slip.VERSION], "site": inputs[Slip.SITE], "kind": kind, "route": route, "parts": parts,
			"goods_value": inputs[Slip.VALUE], "total": total, "prepaid": covered, "fee": fee,
			"expenses": expenses, "net": fee - expenses, "payer": "organisation" if captain else "captain",
			"charge": 0 if captain else total, "pay": fee if captain else 0, "inputs": inputs}


# Same reservation as RegionDirector.pay_local. Atlas IDs are never keys
# in world.ports. Callers subtract any further holds they own.
static func dispatch_funds(book, world) -> int:
	var key := str(book.TARIFF)
	var job: Dictionary = world.jobs.get(key, {})
	var reserved: int = 0 if job.is_empty() else world.purchase_total(job)
	return maxi(0, int(world.ports.get(key, {}).get("credits", 0)) - reserved)


static func _open(book, id: int, kind: String) -> bool:
	match kind:
		"charter": return book.state(id) == 3 and book.order != id
		"escort": return book.state(id) == 3 and book.order < 0
	if not book.Yards.valid_site(book, book.sites, id):
		return false
	if kind == "kit":
		return book.yards.phase(id) in [book.Yards.PAUSED, book.Yards.REQUESTED]
	return book.freight.bill.is_empty()


# Re-read the *trusted* order and uncommitted budget, not the menu's terms.
# This is not an authorisation to pay. Persist the slip with the contract.
static func agree(book, avionics, id: int, kind: String, shown: Dictionary, budget: Variant,
		terms := {}) -> Array:
	if not _amount(budget) or shown.is_empty():
		return []
	var now := quote(book, avionics, id, kind, terms)
	if now.is_empty() or now != shown or budget < now.total:
		return []
	var world = avionics.world
	if not _open(book, id, kind) or not _amount(world.captain_credits, LIMIT - now.pay):
		return []
	if kind == "freight" and dispatch_funds(book, world) < now.total:
		return []
	if now.charge > world.captain_credits:
		return []
	var depot: Dictionary = world.ports.get(str(book.TARIFF), {})
	if not _amount(depot.get("credits"), LIMIT - now.charge):
		return []
	return now.inputs + [now.total]


# Replay the terms as signed, including who supplied the towing ship.
static func read(book, id: int, kind: String, slip: Variant, agreed_risk: Variant = 0) -> Dictionary:
	if book == null or not slip is Array or slip.size() != Slip.SIZE or not _amount(agreed_risk):
		return {}
	if not slip[Slip.KIND] is String or slip[Slip.KIND] != kind or not slip[Slip.COLLECT] is bool:
		return {}
	var inputs := []
	for i in Slip.TOTAL:
		if i in [Slip.KIND, Slip.COLLECT] or (i == Slip.VALUE and slip[i] == null):
			inputs.append(slip[i])
		elif _amount(slip[i]):
			inputs.append(int(slip[i]))
		else:
			return {}
	if inputs[Slip.SITE] != id:
		return {}
	if inputs[Slip.VERSION] != VERSION and (inputs[Slip.VERSION] != COMMISSION or kind != "escort"):
		return {}
	if inputs[Slip.LINKS] >= 128 or not _amount(slip[Slip.TOTAL]):
		return {}
	# v1 drive in milli-units/s (economiser or standard), jump and tank.
	# A risk allowance needs the contract authority's independent amount.
	if inputs[Slip.BURN] not in [72, 90] or inputs[Slip.JUMP] != 22 or inputs[Slip.TANK] != 100:
		return {}
	if not _tank_price(inputs[Slip.PRICE]) or inputs[Slip.RISK] != int(agreed_risk):
		return {}
	var route := _route(book, id, kind, inputs[Slip.COLLECT])
	if route.is_empty():
		return {}
	var q := _calculate(route, inputs)
	return q if not q.is_empty() and q.total == slip[Slip.TOTAL] else {}


# One project line, whether a launch is chartered or personally escorted.
# Equipment is already in the works budget. No cargo appraisal is added.
static func project(q: Dictionary = {}, contributed := {}) -> Dictionary:
	var lines := PROJECT.duplicate()
	if not q.is_empty():
		if q.get("kind") not in ["charter", "escort"] or not _amount(q.get("total")) or q.total == 0:
			return {}
		lines.passage = int(q.total)
	var total := 0
	var paid := 0
	for key in lines:
		total += lines[key]
	for key in contributed:
		if not lines.has(key) or not _amount(contributed[key], lines[key]):
			return {}
		paid += int(contributed[key])
	if total > LIMIT:
		return {}
	return {"lines": lines, "total": total, "paid": paid, "remaining": total - paid}
