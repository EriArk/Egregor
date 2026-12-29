# SPDX-License-Identifier: GPL-3.0-or-later
extends RefCounted
## One addressed, repeatable staffing projection. All counts are aggregates.
## No wages, transfers, clock advances, completed work or stock mutations.
const Map = preload("../atlas_region_plan.gd")
const Demand = preload("census_needs.gd")
const Needs = Demand.Needs
const Jobs = Demand.Jobs
const VERSION := 1
const CAMP := 12
const WORKS := ["", "mill", "conservatory", "observatory", "condenser", "kiln", "derrick"]
const FLAGS := ["trade", "tram", "hotel", "trail", "fertile"]
const COUNTS := ["links", "visitors", "building", "children", "retired", "seeking"]
const TABLES := ["stock", "reserved", "demand", "committed", "ferry_supply", "assigned", "qualified"]


static func _count(value: Variant) -> bool:
	return (value is int or value is float) and value >= 0 and value <= Jobs.Shift.MAX_COUNT and value == int(value)


static func _addressed(e: Dictionary) -> bool:
	if not e.get("key") is String or not e.key.begins_with(Map.VERSION):
		return false
	var parts: PackedStringArray = e.key.trim_prefix(Map.VERSION).split("/")
	if parts.size() != 2 or not parts[0].is_valid_int() or parts[1] not in Map.LABELS:
		return false
	var region := int(parts[0])
	if region < 4 or region >= Map.Atlas.SETTLED + Map.Atlas.WILD or parts[0] != str(region):
		return false
	if e.get("kind") == "station":
		return parts[1] == "A"
	if e.get("kind") != "island" or not e.get("land") is Dictionary or not e.get("habitat") is Dictionary:
		return false
	var land: Dictionary = e.land
	return land.get("key") == e.key and e.habitat.get("key") == e.key and land.get("form") in Map.LANDFORMS \
			and land.get("export") is int and land.export >= 0 and land.export < Map.Island.WORKS.size() \
			and (land.get("radius") is float or land.get("radius") is int) and is_finite(land.radius) and land.radius > 0 \
			and e.habitat.get("biome") in Needs.Survey.COLONIES and (not e.has("district") or e.district in Map.League.DISTRICTS)


# Only save the address and actual planning decisions/conditions. Numbers
# read from JSON may be integral floats. No references into the caller's log.
static func _snapshot(e: Dictionary, raw: Dictionary) -> Dictionary:
	if raw.get("address", e.key) != e.key or raw.get("version", VERSION) != VERSION:
		return {}
	var c := {"address": e.key, "version": VERSION, "links": 0, "works": "", "visitors": 0, "building": 0,
			"trade": e.kind == "station" or e.has("district"), "tram": false, "trail": false, "hotel": false}
	for name: String in FLAGS:
		if raw.has(name):
			if not raw[name] is bool:
				return {}
			c[name] = raw[name]
	for name: String in COUNTS:
		if raw.has(name):
			if not _count(raw[name]):
				return {}
			c[name] = int(raw[name])
	if c.links >= (Needs.VISIT << 1) or raw.get("works", "") not in WORKS:
		return {}
	c.works = raw.get("works", "")
	for name: String in TABLES:
		var known: Dictionary = Jobs.Roles.UNITS if name in ["stock", "reserved"] else Jobs.Roles.JOBS
		if not raw.get(name, {}) is Dictionary:
			return {}
		c[name] = {}
		for key in raw.get(name, {}):
			if not key is String or not known.has(key) or not _count(raw[name][key]):
				return {}
			c[name][key] = int(raw[name][key])
	if raw.has("field"):
		var field: Variant = raw.field
		if not field is Dictionary or not field.get("key") is String or field.key == e.key \
				or field.key.get_base_dir() != e.key.get_base_dir() or field.key.get_file() not in Map.LABELS \
				or field.get("kind") not in ["tear", "knot", "relic"]:
			return {}
		var style: Variant = field.get("style", "")
		if not style is String or (field.kind == "relic" and style not in Map.STYLES and style != "excavation"):
			return {}
		c.field = {"key": field.key, "kind": field.kind, "style": style}
	return c


static func _sum(counts: Dictionary) -> int:
	var total := 0
	for amount: int in counts.values():
		total += amount
	return total


static func _free(c: Dictionary) -> Dictionary:
	var free := {}
	for item: String in c.stock:
		free[item] = maxi(0, c.stock[item] - c.reserved.get(item, 0))
	return free


static func _jobs(r: Dictionary, demand: Demand, free: Dictionary) -> Array:
	var c: Dictionary = r.context
	var inputs := {}
	for key: String in c.assigned:
		if c.assigned[key] > 0 and not demand.orders.has(key):
			demand.orders[key] = {"wanted": 0, "urgency": 0, "reasons": ["retained"]}
	var keys := demand.orders.keys()
	# Scarce free goods go first to urgent requests, then in stable key
	# order. This also handles two occupations supplying the same product.
	keys.sort_custom(func(a, b):
		var diff: int = demand.orders[a].urgency - demand.orders[b].urgency
		return diff > 0 if diff else a < b)
	for key: String in keys:
		var job: Dictionary = Jobs.Roles.JOBS[key]
		var row: Dictionary = demand.orders[key]
		var open: int = row.wanted
		row.committed = mini(open, c.committed.get(key, 0))
		open -= row.committed
		row.incoming = mini(open, c.ferry_supply.get(key, 0)) if c.links & Needs.FERRY else 0
		open -= row.incoming
		row.on_hand = 0
		if job.kind == "product":
			# Flour needed by the morning bakery cannot also cover a mill
			# order. Protect inputs here, account actual staffed use in _cost.
			var spare := maxi(0, free.get(job.output, 0) - inputs.get(job.output, 0))
			row.on_hand = mini(open, spare)
			open -= row.on_hand
			if row.on_hand:
				free[job.output] -= row.on_hand
		row.deficit = open
		row.posts = ceili(float(open) / job.units)
		for item: String in job.inputs:
			var batches: int = open if job.get("per_unit", false) else row.posts
			inputs[item] = inputs.get(item, 0) + job.inputs[item] * batches
		row.workers = c.assigned.get(key, 0)
		row.shared = 0
		row.output = job.output
		row.workplace = job.workplace
		row.employer = job.employer
		row.budget = job.budget
		row.shortage = job.shortage
		row.target = demand.targets.get(key, r.address)
		r.jobs[key] = row
	return keys


# Share scarce labour in proportion to actual uncovered posts. Allocate
# rounding remainders by urgency. A retained appointment survives a supply
# interruption, even when its operation is no longer needed this period.
static func _staff(r: Dictionary, keys: Array, available: int) -> void:
	var wanted := 0
	for key: String in keys:
		var row: Dictionary = r.jobs[key]
		var cap: int = r.context.qualified.get(key, row.posts)
		row.local = maxi(0, mini(cap, row.posts) - row.workers)
		wanted += row.local
	var pool := mini(available, wanted)
	var left := pool
	if pool > 0:
		var pending := []
		for key: String in keys:
			var row: Dictionary = r.jobs[key]
			var gap: int = row.local
			if not gap:
				continue
			var share := float(gap) * pool / wanted
			var given := floori(share)
			row.workers += given
			left -= given
			if given < gap:
				pending.append([row.urgency + share - given, key])
		pending.sort_custom(func(a, b): return a[0] > b[0] if a[0] != b[0] else a[1] < b[1])
		for i in left:
			r.jobs[pending[i][1]].workers += 1
	for key: String in keys:
		var count: int = r.jobs[key].workers
		if count > 0:
			var family: String = Jobs.Roles.JOBS[key].family
			r.workers[key] = count
			r.families[family] = r.families.get(family, 0) + count
	r.employed = _sum(r.workers)
	r.seeking = r.population - r.children - r.retired - r.employed


# One short, local, entry-level second duty. The index addresses an
# anonymous slot in the primary cohort, never a new person or passenger.
static func _share(r: Dictionary, keys: Array) -> void:
	for primary: String in r.workers:
		var first: Dictionary = Jobs.Roles.JOBS[primary]
		if first.kind == "dispatch" or first.level > 1:
			continue
		var start := maxi(360, first.window[0])
		var end: int = start + first.minutes
		if end > first.window[1]:
			continue
		for index in mini(r.workers[primary], r.jobs[primary].posts):
			for key: String in keys:
				var row: Dictionary = r.jobs[key]
				if key == primary or row.workers + row.shared >= mini(row.posts, r.context.qualified.get(key, row.posts)):
					continue
				var next: Dictionary = Jobs.Roles.JOBS[key]
				if next.kind == "dispatch" or next.level > 1 or next.anchor not in ["homes", "workshop", "council", "exchange"]:
					continue
				var at := maxi(end + 30, next.window[0])
				var finish: int = at + next.minutes
				if finish > mini(start + 480, next.window[1]):
					continue
				row.shared += 1
				r.secondary.append({"primary": primary, "index": index, "start": start,
						"finish": end, "key": key, "second_start": at, "second_finish": finish})
				break


# Never recycle a projected output. Only unreserved, on-hand inputs left
# after prior claims can support another operation in this same period.
static func _cost(r: Dictionary, keys: Array, free: Dictionary, check: Dictionary) -> void:
	for key: String in keys:
		var row: Dictionary = r.jobs[key]
		var job: Dictionary = Jobs.Roles.JOBS[key]
		var runs := mini(row.workers + row.shared, row.posts)
		var amount := mini(row.deficit, runs * job.units)
		row.vacant = row.posts - runs
		if row.vacant > 0:
			r.vacancies[key] = row.vacant
		row.unstaffed = row.deficit - amount
		row.minutes = runs * job.minutes
		row.inputs = {}
		row.missing = {}
		r.minutes += row.minutes
		if check.get("key") == key and not check.get("vacancy", false):
			# Trial of the first operation of this cohort. Other planned
			# operations never receive its output in the same period.
			r.quote = _quote(check, row.target, row.deficit, free)
		if runs == 0:
			continue
		for item: String in job.inputs:
			var required: int = job.inputs[item] * (amount if job.get("per_unit", false) else runs)
			var held := mini(required, free.get(item, 0))
			row.inputs[item] = required
			r.inputs[item] = r.inputs.get(item, 0) + required
			free[item] = free.get(item, 0) - held
			if held < required:
				row.missing[item] = required - held
				r.missing[item] = r.missing.get(item, 0) + required - held
	if check.get("vacancy", false):
		# A new hire may use only the residual demand and ingredients.
		# The host supplies an applicant and a budget net of prior holds.
		var row: Dictionary = r.jobs[check.key]
		r.quote = _quote(check, row.target, row.unstaffed, free)
		if r.quote.ok:
			r.offer = {"key": check.key, "address": r.address, "target": row.target,
					"venue": r.quote.venue, "employer": row.employer, "budget": r.quote.budget,
					"cost": r.quote.cost, "start": r.quote.start, "finish": r.quote.finish}


static func _quote(check: Dictionary, target: String, wanted: int, free: Dictionary) -> Dictionary:
	return Jobs.forecast(check.key, check.merged({"target": target, "stock": free,
			"reserved": {}, "wanted": wanted, "committed": 0}, true))


## Supply an AtlasRegionPlan echo, actual headcount and optional local
## snapshot. Call again with result.context for the same address. 'assigned'
## pins existing primary workers within population. 'qualified' can cap
## local staffing in each occupation. 'demand', 'committed'
## and 'ferry_supply' are disjoint quantities by vocation in output units.
## Only a confirmed link allows promised ferry cover. 'stock' includes
## 'reserved'. Optional check is a transient Jobs.forecast context plus key.
## Set check.vacancy to test an additional hire after the local shifts.
static func plan(entry: Dictionary, population: int, context: Dictionary = {}) -> Dictionary:
	if not _addressed(entry):
		return {"ok": false, "reason": "address"}
	var c := _snapshot(entry, context)
	if c.is_empty() or not context.get("check", {}) is Dictionary:
		return {"ok": false, "reason": "context"}
	if not _count(population):
		return {"ok": false, "reason": "population"}
	var r := {"ok": true, "address": entry.key, "context": c, "population": population,
			"children": 0, "retired": 0, "seeking": 0, "employed": 0, "workers": {}, "families": {},
			"jobs": {}, "vacancies": {}, "secondary": [], "suitable": {}, "minutes": 0,
			"inputs": {}, "missing": {}, "quote": {}, "offer": {}}
	# No establishment from a survey, a saved link, or a future request.
	if population == 0:
		r.place = Demand.describe(entry)
		return r
	r.children = c.get("children", floori(population * 0.13))
	r.retired = c.get("retired", floori(population * 0.06))
	var seekers: int = c.get("seeking", floori(population * 0.05))
	var available: int = population - r.children - r.retired - seekers - _sum(c.assigned)
	if available < 0:
		return {"ok": false, "reason": "population"}
	var demand := Demand.new()
	demand.estimate(entry, population, r.children, c)
	for key: String in c.demand:
		if c.demand[key] > 0 and not demand.suitable.has(key):
			return {"ok": false, "reason": "site", "key": key}
	r.place = demand.place
	r.suitable = demand.suitable
	var free := _free(c)
	var keys := _jobs(r, demand, free)
	var trial: Dictionary = context.get("check", {})
	if not trial.is_empty():
		if not r.jobs.has(trial.get("key")) or not trial.get("vacancy", false) is bool:
			return {"ok": false, "reason": "check"}
		# A substitution can meet this order. A referral with a different
		# product (repairing the oven, preparing a bed) needs its own order.
		var job: Dictionary = Jobs.Roles.JOBS[trial.key]
		var alt: Dictionary = job.get("methods", {}).get(trial.get("method", "standard"), {})
		if alt.get("output", job.output) != job.output:
			return {"ok": false, "reason": "method"}
	_staff(r, keys, available)
	if population <= CAMP:
		_share(r, keys)
	_cost(r, keys, free, trial)
	return r
