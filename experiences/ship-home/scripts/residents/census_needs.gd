# SPDX-License-Identifier: GPL-3.0-or-later
extends RefCounted
## Demand for one local planning period. No scene, inventory or passenger
## lookup. A post represents one catalogue operation, not eight hours of pay.
const Needs = preload("../firstshift/need.gd")
const Jobs = preload("../vocations/catalogue.gd")

var suitable := {}
var orders := {}
var place := {}
var targets := {}


func _want(key: String, amount: int, cause: String, urgency := 2) -> void:
	suitable[key] = cause
	if amount <= 0:
		return
	if not orders.has(key):
		orders[key] = {"wanted": 0, "reasons": [], "urgency": urgency}
	var order: Dictionary = orders[key]
	order.wanted += amount
	order.urgency = maxi(order.urgency, urgency)
	if cause not in order.reasons:
		order.reasons.append(cause)


# Split a workload, never a fixed percentage of the population. Largest
# remainders keep a small team small. Only ties depend on the address.
func _crew(cause: String, runs: int, mix: Dictionary, urgency := 2) -> void:
	if runs <= 0:
		return
	var total := 0
	for weight: int in mix.values():
		total += weight
	var parts := {}
	var residues := []
	var left := runs
	for key: String in mix:
		var share: int = runs * mix[key]
		var whole := floori(float(share) / total)
		left -= whole
		parts[key] = whole
		residues.append([share % total, (place.address + "/" + cause + "/" + key).hash(), key])
	residues.sort_custom(func(a, b): return a[0] > b[0] if a[0] != b[0] else a[1] < b[1])
	for i in left:
		parts[residues[i][2]] += 1
	for key: String in parts:
		_want(key, parts[key] * Jobs.Roles.JOBS[key].units, cause, urgency)


static func describe(entry: Dictionary, survey: Dictionary = {}) -> Dictionary:
	if entry.kind == "station":
		return {"address": entry.key, "district": "station", "established": true}
	return {"address": entry.key, "district": entry.get("district", Needs.Survey.COLONIES[entry.habitat.biome]),
			"established": entry.has("district"), "lots": Needs.Survey.plot_count(entry) if survey.is_empty() else survey.lots,
			"biome": entry.habitat.biome, "form": entry.land.form,
			"export": Needs.Land.WORKS[entry.land.export]}


func _island(entry: Dictionary, n: int, c: Dictionary) -> void:
	var s := Needs.survey(entry, c.links)
	place = describe(entry, s)
	var farmland: bool = c.get("fertile", s.fertile) or place.export == "growhouse"
	var greenhouse: bool = s.nursery or c.works == "conservatory" or c.links & Needs.NURSERY
	var mill: bool = s.mill or c.works == "mill"
	var field_lab: bool = s.science or s.craft == "research"
	var shore: bool = place.form in ["spurs", "rift", "delta"]
	var mine: bool = s.craft == "mine"
	var guests: int = c.visitors
	# The survey's default head count is a capacity estimate for a staffed
	# site. Replace its household demand with that of the actual residents.
	# Survey supply estimates are never put on a shelf or treated as receipts.
	_want("baker", ceili(n * 0.5) + s.demand[Needs.BREAD] - ceili(s.people * 0.5), "meals", 4)
	_want("cartographer", s.demand[Needs.CHART], "approaches", 3)
	_want("botanist", s.demand[Needs.PLANTS], "planting", 3)
	if farmland or greenhouse or s.craft == "nursery":
		var fields := ceili(n * (0.14 if farmland else 0.04))
		_crew("fields", fields, {"farmer": 6, "agronomist": 1, "gardener": 3, "beekeeper": 1}, 3)
	if greenhouse:
		_crew("growhouse", ceili(n / 28.0), {"plant_breeder": 1, "mushroom_grower": 2})
	if mill:
		_crew("mill", ceili(n / 24.0), {"miller": 3, "turner": 1, "mechanic": 1}, 3)
	if s.craft == "range":
		_crew("pastures", ceili(n / 5.0), {"herder": 5, "cheesemaker": 3, "veterinarian": 1}, 3)
	if s.craft == "lodge":
		_crew("lodge", ceili(n / 10.0), {"butcher": 2, "restaurateur": 2, "tour_guide": 3})
	if shore or s.craft == "fishery" or c.links & Needs.TIDAL:
		var fleet := ceili(n * (0.22 if s.craft == "fishery" else 0.06))
		_crew("coast", fleet, {"fisher": 5, "aquafarmer": 3, "diver": 2, "oceanographer": 1,
				"pearl_diver": 1, "fishery_keeper": 1}, 3)
	else:
		_want("fisher", ceili(n / 6.0), "coastal_food", 3)
	if mine:
		# Ore is measured in hoppers. Falling orders reduce the need for
		# sampling, refining and haulage as well as the number of miners.
		var ore: int = c.demand.get("miner", ceili(n * (0.62 if c.trade else 0.38)))
		_want("miner", ore, "ore_orders", 3)
		_crew("seam", ceili(ore / 7.0), {"driller": 3, "geologist": 2, "prospector": 2,
				"mining_drone_operator": 1}, 3)
		_crew("refining", ceili(ore / 8.0), {"metallurgist": 4, "welder": 2, "turner": 1, "stevedore": 2})
	if s.craft == "glass":
		_crew("optics", ceili(n / 5.0), {"glassblower": 4, "crystallographer": 2, "mining_drone_operator": 3}, 3)
	if s.craft == "loom":
		_crew("textiles", ceili(n / 5.0), {"weaver": 4, "tailor": 3}, 3)
	if s.craft == "coolant" or c.works == "condenser":
		_crew("condensation", ceili(n / 8.0), {"chemist": 3, "plumber": 1, "mechanic": 1}, 3)
	if c.works == "kiln":
		_crew("kiln", ceili(n / 14.0), {"metallurgist": 3, "glassblower": 2, "welder": 1}, 3)
	if c.works == "mill" or c.works == "kiln" or place.export == "workshop":
		_crew("machinery", ceili(n / 12.0), {"mechanic": 3, "installer": 1, "electrician": 2, "turner": 2})
	if field_lab or s.rock:
		_crew("fieldwork", ceili(n * (0.15 if field_lab else 0.04)), {"physicist": 2, "biologist": 3,
				"ecologist": 2, "expedition_organizer": 1, "oceanographer": 2}, 2)
	if c.works == "observatory" or c.links & Needs.OBSERVATORY:
		_crew("observatory", ceili(n / 28.0), {"astronomer": 2, "meteorologist": 1}, 3)
	if c.trail:
		_crew("trail", 1 + ceili(guests / 4.0), {"trail_guide": 4, "tour_guide": 3,
				"reserve_keeper": 2, "instructor": 1, "photographer": 1}, 3)
	if s.craft == "nursery" or c.links & Needs.TIDAL:
		_crew("nursery", ceili(n / 9.0), {"gardener": 3, "botanist": 2, "plant_breeder": 2, "florist": 1})
	if s.craft == "homes":
		_crew("residential", ceili(n / 10.0), {"baker": 2, "pastry_chef": 1, "childcare_worker": 2,
				"hairdresser": 1, "teacher": 1, "carpenter": 1})
	if s.craft == "council":
		_crew("registry", ceili(n / 7.0), {"official": 4, "inspector": 1, "accountant": 2,
				"lawyer": 2, "diplomat": 1, "librarian": 2, "museum_worker": 1})
	if place.biome == "prism":
		_want("grove_gardener", 4, "crystal_grove", 1)
	if place.biome == "fen" and greenhouse:
		_want("glow_breeder", 3, "fen", 1)
	if c.links & Needs.TIDAL:
		_want("species_relocator", 1, "tidal_nursery", 1)
	if c.links & Needs.FERRY:
		_want("island_keeper", 1, "approach_beacon", 1)
	_want("melody_collector", 1, "soundscape", 1)


func _harbour(n: int, c: Dictionary) -> void:
	var port: bool = place.district in ["exchange", "station"]
	var station: bool = place.district == "station"
	var ferry := bool(c.links & Needs.FERRY)
	if c.trade:
		_crew("trade", ceili(n * (0.16 if port else 0.06)), {"shopkeeper": 4, "wholesaler": 2,
				"sales_agent": 2, "procurement_officer": 2, "appraiser": 1, "electronics_assembler": 1}, 3)
		_crew("freight", ceili(n / 18.0), {"stevedore": 3, "guard": 2, "courier": 1, "postman": 1})
	if c.works == "derrick":
		_crew("crane", ceili(n / 24.0), {"stevedore": 3, "mechanic": 1}, 3)
	if c.tram:
		_want("tram_driver", ceili(n * 0.25) + c.visitors, "tram", 3)
	if ferry:
		_crew("ferry", 2 + ceili(n / 15.0), {"postman": 2, "stevedore": 4, "dispatcher": 2,
				"navigator": 1, "pilot": 2}, 3)
	if port:
		_crew("docks", ceili(n / 6.0), {"mechanic": 3, "engine_engineer": 2, "shield_specialist": 1,
				"shipwright": 2, "dock_operator": 3, "welder": 2}, 3)
		_crew("passage", ceili(n / 7.0), {"pilot": 4, "captain": 2, "dispatcher": 3, "navigator": 2,
				"rescuer": 1, "patrol_pilot": 1, "mercenary": 1}, 3)
		_crew("port_services", ceili(n / 18.0), {"radio_host": 1, "barista": 3, "antique_dealer": 1,
				"journalist": 1, "investigator": 1})
		_want("current_catcher", 1, "traffic", 1)
	if station:
		_want("anchor_tuner", 1, "platform", 2)
		_want("beacon_keeper", 1, "night_traffic", 2)
		_want("baker", ceili(n * 0.5), "meals", 4)
	if (c.hotel or place.district == "lodge") and c.visitors > 0:
		_want("hotel_worker", c.visitors, "lodging", 3)
		_want("cleaner", ceili(c.visitors * 0.5), "lodging", 3)
		_want("restaurateur", c.visitors, "lodging", 2)


func _community(n: int, children: int, c: Dictionary) -> void:
	_want("cook", n + c.visitors, "meals", 4)
	_want("repairer", ceili(n / 30.0), "upkeep", 4)
	_want("teacher", children, "school", 3)
	_want("childcare_worker", ceili(children / 3.0), "families", 2)
	_crew("care", ceili(n / 21.0), {"doctor": 4, "nurse": 4, "pharmacist": 1, "surgeon": 1}, 3)
	_crew("housing", ceili(n / 13.0) + c.building, {"builder": 4, "plumber": 2, "carpenter": 2,
			"electrician": 2, "architect": 1, "design_engineer": 1, "interior_designer": 1}, 3)
	_crew("council", ceili(n / 23.0), {"official": 3, "manager": 2, "accountant": 2, "inspector": 1})
	if n >= 40:
		_want("mayor", 1, "council")
		_crew("safety", ceili(n / 32.0), {"firefighter": 2, "guard": 2, "police_officer": 2, "investigator": 1})
		_crew("learning", ceili(n / 45.0), {"lecturer": 2, "librarian": 2, "museum_worker": 1})
		_crew("leisure", ceili(n / 25.0), {"musician": 2, "artist": 1, "writer": 1, "actor": 2,
				"photographer": 1, "journalist": 1}, 1)
		_crew("shops", ceili(n / 18.0), {"hairdresser": 2, "tailor": 1, "pastry_chef": 1, "barista": 2})


func estimate(entry: Dictionary, n: int, children: int, c: Dictionary) -> void:
	if entry.kind == "island":
		_island(entry, n, c)
	else:
		place = describe(entry)
	_community(n, children, c)
	_harbour(n, c)
	# A regional field team has a specific destination. The catalogue
	# separately requires observations, a route and authority to do the job.
	match c.get("field", {}).get("kind", ""):
		"tear", "knot":
			_want("anomaly_researcher", 1, "anomaly")
			_want("unstable_cartographer", 1, "anomaly")
			if c.field.kind == "tear":
				_want("rift_tuner", 1, "rift")
		"relic":
			_want("archaeologist", 1, "relic")
			if c.field.style in ["archive", "excavation"]:
				_want("lost_archivist", 1, "records")
			if c.field.style in ["archive", "orrery"]:
				_want("mechanism_restorer", 1, "relic")
			if c.field.style == "excavation":
				_want("local_physicist", 1, "excavation")
	if c.has("field"):
		for key: String in orders:
			if Jobs.Roles.JOBS[key].anchor == "relic" or key in ["anomaly_researcher", "unstable_cartographer", "rift_tuner"]:
				targets[key] = c.field.key
	for key: String in c.demand:
		if suitable.has(key):
			orders.erase(key)
			_want(key, c.demand[key], "request", 4)
