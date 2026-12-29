# SPDX-License-Identifier: GPL-3.0-or-later
extends RefCounted
## One commitment per island counter. Only the transitions are persistent.
## Trial owns the stock, household and sponsor statement for that commitment.
const Trial = preload("trial.gd")
const Duty = preload("res://scripts/registry/duty.gd")
const Needs = Trial.Needs
const Plan = Trial.Guests.Plan
const LAST_START := Trial.FOREVER - 90
const MAX_SLIP := (1 << 51) - 1
# 3 * island + counter -> [Trial slip at acceptance, later supply, delivery].
# Supply is (world second << 7) | links. -1 means no separate event.
# Replacing whole rows keeps a shallow copy sufficient for host rollback.
var records: Dictionary = {}
var _plan: Plan


func empty() -> bool:
	return records.is_empty()


func payload() -> Array:
	var out := []
	var keys := records.keys()
	keys.sort()
	for key: int in keys:
		var row: Array = records[key]
		out.append([key, row[0], row[1], row[2]])
	return out


# The world clock may be read after FrontierLog. Check once both exist.
func valid_at(clock: int) -> bool:
	if clock < 0 or clock > Trial.FOREVER:
		return false
	for key: int in records:
		var row: Array = records[key]
		if clock < Trial.stamp(row[0]) or clock < (row[1] >> 7) or clock < row[2]:
			return false
	return true


func _island(book, id: int, slot: int) -> Dictionary:
	if id < 24 or id >= book.LIMIT or slot < 0 or slot >= Needs.Roles.size():
		return {}
	var region := floori(id / 6.0)
	if not _plan or _plan.id != region:
		_plan = Plan.new(book.catalogue(), region)
	if not book.serviced(_plan, id % 6):
		return {}
	var entry: Dictionary = _plan.echoes[id % 6]
	return entry if entry.kind == "island" else {}


# A rider arriving tomorrow cannot have stood for yesterday's vote.
# A chartered seat survives the station switching its regular destination.
static func _eligible(book, id: int, slot: int, slip: int, profile: Dictionary) -> bool:
	var resident := id if profile.links & Needs.VISIT else -1
	var pick := Trial.picker(slip)
	if Trial.delegated(slip) and pick != Trial.council(book, resident, slot, profile):
		return false
	return pick in Trial.choices(book, resident, slot, profile)


static func _recipes(profile: Dictionary, slot: int) -> Array:
	return [Trial.WAIT, Trial.ALTERNATE] if Trial.waiting(profile, slot) else [Trial.REGULAR]


# A new mill or ferry can bring flour AND reduce today's unmet demand.
# Only the materials change. The original customer still gets their order.
static func _inputs(entry: Dictionary, slot: int, links: int, need: int) -> Dictionary:
	var profile := Needs.survey(entry, links)
	profile.needs[slot] = need
	return profile


static func _statement(entry: Dictionary, id: int, slot: int, slip: int, start: int,
		clock: int, quote: Dictionary, inputs: Dictionary) -> Dictionary:
	var recipe := Trial.recipe_of(slip)
	var pick := Trial.picker(slip)
	var links := Trial.links_of(slip)
	var need := Trial.request(slip)
	var sent := Trial.signed_off(slip)
	var voted := Trial.delegated(slip)
	var work := Trial.slip(pick, recipe, sent, voted, links, need, start)
	if recipe != Trial.REGULAR or not Trial.waiting(Needs.survey(entry, links), slot):
		return Trial.statement(entry, id, slot, work, clock)

	# Only a deferred order with a new ordinary delivery crosses two surveys.
	# Trial can settle one survey at a time. The guaranteed reserve fixes the
	# same labour terms and yield. Sample those terms at the actual milestone,
	# using the actual recipe's timetable, consumption and chart validity.
	var when := Trial.timetable(entry, slot, work)
	var earned := clock >= when.y
	if sent and not earned:
		return {}
	var terms := Trial.slip(pick, Trial.ALTERNATE, sent, voted, links, need, start)
	var at := Trial.timetable(entry, slot, terms).y if earned else start
	var result := Trial.statement(entry, id, slot, terms, at)
	if result.is_empty() or not result.here or quote.cost != result.worker.pay:
		return {}
	if earned and result.produced != quote.effect.amount:
		return {}
	result.recipe = recipe
	result.when = when
	result.stock = Trial.opening(inputs, slot)
	for item: String in quote.stock_delta:
		if quote.stock_delta[item] < 0:
			result.stock[item] += quote.stock_delta[item]
	if slot == Needs.CHART:
		result.current = Trial.minutes(entry, clock) < quote.effect.valid_until
	return result


func _issued(book, entry: Dictionary, id: int, slot: int, row: Array, clock: int) -> Dictionary:
	var slip: int = row[0]
	var supply: int = row[1]
	var accepted := Trial.stamp(slip)
	var start := accepted if supply < 0 else supply >> 7
	if clock < start or clock < row[2]:
		return {}
	var profile := Needs.survey(entry, Trial.links_of(slip))
	var need := Trial.request(slip)
	var pick := Trial.picker(slip)
	var recipe := Trial.recipe_of(slip)
	var pending := recipe == Trial.WAIT
	var links: int = profile.links if supply < 0 else supply & 127
	var inputs := profile if supply < 0 else _inputs(entry, slot, links, need)
	var quote := Trial.forecast(entry, id, slot, pick, inputs, recipe, start)
	if pending:
		# A pledge must be a real material shortage with a funded way out.
		if quote.reason != "input" or Trial.ALTS[slot] not in quote.substitutes:
			return {}
	elif not quote.ok:
		return {}
	var bill := _statement(entry, id, slot, slip, start, clock, quote, inputs)
	if bill.is_empty():
		return {}
	var worker: Dictionary = bill.worker
	var next_recipe := -1
	var next_quote := {}
	if pending and clock <= LAST_START:
		# Looking at the counter may expose a new option, never a new receipt.
		var fresh := _inputs(entry, slot, Needs.links(book, id), need)
		next_recipe = Trial.ALTERNATE if Trial.waiting(fresh, slot) else Trial.REGULAR
		next_quote = Trial.forecast(entry, id, slot, pick, fresh, next_recipe, clock)
		if not next_quote.ok:
			next_recipe = -1
	var late: bool = slot == Needs.CHART and row[2] >= 0 and Trial.minutes(entry, row[2]) >= quote.effect.valid_until
	return {"phase": bill.phase, "here": bill.here, "profile": profile, "need": need,
			"pick": pick, "recipe": recipe, "delegated": Trial.delegated(slip),
			"actor": worker.key, "name": worker.name, "worker": worker,
			"home": Trial.home(book, id, pick), "supply_links": -1 if pending else links,
			"accepted_at": accepted, "started_at": -1 if pending else start, "delivered_at": row[2],
			"statement": bill, "quote": quote, "supply_recipe": next_recipe, "supply_quote": next_quote,
			"can_enlist": false, "can_supply": next_recipe >= 0, "can_deliver": bill.phase == Trial.READY,
			"archive_only": late if row[2] >= 0 else not bill.current,
			"choices": PackedInt32Array(), "candidates": {}, "council": -1, "recipes": []}


func offer(book, id: int, slot: int, clock: int) -> Dictionary:
	if clock < 0 or clock > Trial.FOREVER:
		return {}
	var entry := _island(book, id, slot)
	if entry.is_empty():
		return {}
	var key := id * 3 + slot
	var result := {}
	if records.has(key):
		result = _issued(book, entry, id, slot, records[key], clock)
		if result.is_empty():
			return {}
	else:
		var profile := Needs.survey(entry, Needs.links(book, id))
		var need: int = profile.needs[slot]
		var open := need > 0 and clock <= LAST_START
		var choices := Trial.choices(book, id, slot, profile) if open else PackedInt32Array()
		var council := Trial.council(book, id, slot, profile) if open else -1
		var candidates := {}
		for pick in choices:
			candidates[pick] = Trial.applicant(entry, id, slot, pick)
		var recipes := _recipes(profile, slot) if open else []
		var quote := Trial.forecast(entry, id, slot, council, profile, Trial.REGULAR, clock) if open else {}
		result = {"phase": Trial.VACANT if open else Trial.RESTING, "here": false, "profile": profile,
				"need": need, "choices": choices, "candidates": candidates, "council": council, "recipes": recipes,
				"actor": "", "name": "", "worker": {}, "pick": -1, "recipe": -1, "delegated": false,
				"home": -1, "supply_links": -1,
				"statement": {}, "quote": quote, "can_enlist": open, "can_supply": false, "can_deliver": false,
				"accepted_at": -1, "started_at": -1, "delivered_at": -1, "archive_only": false,
				"supply_recipe": -1, "supply_quote": {}}
	result.id = id
	result.slot = slot
	# Presentation follows the same island as the gallery, even in a remote journal.
	result.biome = entry.habitat.biome
	result.role = Needs.Roles[slot]
	result.trade = Needs.CLOTH[slot]
	result.key = entry.key + "/first-shift/" + result.role
	return result


func enlist(book, id: int, slot: int, pick: int, recipe: int, delegated: bool, clock: int, world = null) -> bool:
	# Council orders always use the district's own pick below. Only an
	# appointment by the captain needs authority, and only at acceptance.
	if not delegated and not Duty.allows(world, "hire"):
		return false
	var state := offer(book, id, slot, clock)
	if state.is_empty() or not state.can_enlist or recipe not in state.recipes or not valid_at(clock):
		return false
	if delegated:
		pick = state.council
	if pick not in state.choices:
		return false
	var slip := Trial.slip(pick, recipe, false, delegated, state.profile.links, state.need, clock)
	var row := [slip, -1, -1]
	if not slip or _issued(book, _plan.echoes[id % 6], id, slot, row, clock).is_empty():
		return false
	records[id * 3 + slot] = row
	return true


func supply(book, id: int, slot: int, clock: int) -> bool:
	var state := offer(book, id, slot, clock)
	if state.is_empty() or not state.can_supply or not valid_at(clock):
		return false
	var slip := Trial.slip(state.pick, state.supply_recipe, false, state.delegated,
			state.profile.links, state.need, state.accepted_at)
	var row := [slip, (clock << 7) | Needs.links(book, id), -1]
	if not slip or _issued(book, _plan.echoes[id % 6], id, slot, row, clock).is_empty():
		return false
	records[id * 3 + slot] = row
	return true


func deliver(book, id: int, slot: int, clock: int) -> bool:
	var state := offer(book, id, slot, clock)
	if state.is_empty() or not state.can_deliver or not valid_at(clock):
		return false
	var key := id * 3 + slot
	var slip := Trial.slip(state.pick, state.recipe, true, state.delegated,
			state.profile.links, state.need, state.accepted_at)
	records[key] = [slip, records[key][1], clock]
	return true


# Call after installing the candidate sites, guests, works, suppers, tides
# and harbours on the candidate book. Never publish partially checked rows.
func restore(book, data: Variant) -> bool:
	if not data is Array or data.size() > 3 * book.LIMIT:
		return false
	var checked := {}
	for item in data:
		if not item is Array or item.size() != 4:
			return false
		for value in item:
			if not book.number(value) or value < -1 or value > MAX_SLIP:
				return false
		var key := int(item[0])
		var id := floori(key / 3.0)
		var slot := key % 3
		var slip := int(item[1])
		var supply := int(item[2])
		var delivered := int(item[3])
		if checked.has(key) or not Trial.valid(slip) or Trial.signed_off(slip) != (delivered >= 0):
			return false
		if delivered > Trial.FOREVER or (supply >> 7) > LAST_START:
			return false
		var entry := _island(book, id, slot)
		if entry.is_empty():
			return false
		var links := Trial.links_of(slip)
		var recipe := Trial.recipe_of(slip)
		var profile := Needs.survey(entry, links)
		if profile.needs[slot] != Trial.request(slip) or not _eligible(book, id, slot, slip, profile):
			return false
		var facts := links
		if supply >= 0:
			var later := supply & 127
			if (supply >> 7) < Trial.stamp(slip) or not Trial.waiting(profile, slot) or recipe == Trial.WAIT:
				return false
			if links & ~later or recipe not in _recipes(Needs.survey(entry, later), slot):
				return false
			facts = later
		elif recipe not in _recipes(profile, slot):
			return false
		# Permanent facts only accumulate. A later route switch is legal.
		if facts & ~Needs.FERRY & ~Needs.links(book, id):
			return false
		if facts & Needs.FERRY:
			# A station can replace a regular line, never erase its last one.
			var port: int = book.Yards.source(book, id)
			if book.berths.line(port) < 0 or not book.Berths.allows(book, book.sites, port, id):
				return false
		var row := [slip, supply, delivered]
		var at := delivered if delivered >= 0 else maxi(Trial.stamp(slip), supply >> 7)
		if _issued(book, entry, id, slot, row, at).is_empty():
			return false
		checked[key] = row
	records = checked
	return true
