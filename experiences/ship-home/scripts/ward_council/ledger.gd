# SPDX-License-Identifier: GPL-3.0-or-later
extends RefCounted
## Owned by FrontierLog. At most one round in progress, one packed row per
## participating island and no time series. Sorted words stay below 2^40.
const Watch = preload("watch.gd")
const Rules = Watch.Career.Ledger
const VERSION := 1
const LIMIT := Watch.Trial.FOREVER
const PREFIX := "frontier/ward/"
var owner := ""
var last := 0
var pending := {}
var records: Dictionary[int, int] = {}
var writing := false
var _marked := -1
var _prior := -1


func empty() -> bool:
	return records.is_empty() and pending.is_empty()


func word(id: int) -> int:
	return records.get(id, 0)


func valid_for(pilot, clock: Variant) -> bool:
	if empty():
		return true
	return pilot != null and pilot.course.graduated and owner == pilot.actor and owner == pilot.career.owner \
			and Rules.whole(clock, last, LIMIT) and (pending.is_empty() or Watch.allowed(pilot.career, pending.job))


func payload() -> Array:
	var ids := records.keys()
	ids.sort()
	var rows := []
	for id: int in ids:
		rows.append((id << Watch.WORD) | word(id))
	var open := []
	if not pending.is_empty():
		open = [pending.home, pending.peer, pending.job, pending.step, pending.choice,
				pending.started, pending.here, pending.there]
	return [VERSION, owner, last, rows, open]


static func pair(book, id: int, other: int) -> bool:
	return other != id and id - id % 6 == other - other % 6 and book.Yards.valid_site(book, book.sites, other)


# Reconstruct the posting from the fixed endorsements, rather than accepting
# a target, a score, a shortfall or a route supplied by a menu or a save.
static func posting(entry: Dictionary, current: int, id: int, other: int, job: int,
		now: int, here: int, there: int) -> Dictionary:
	var gaps := Watch.requests(entry, here) - Watch.capacity(current)
	return {"home": id, "peer": other, "job": job, "step": 0, "choice": -1,
			"started": now, "here": here, "there": there, "gaps": [gaps.x, gaps.y]}


func _resume(book, raw: Array) -> bool:
	if raw.is_empty():
		return true
	if raw.size() != 8:
		return false
	for n in raw:
		if not Rules.whole(n, -1, LIMIT):
			return false
	var id := int(raw[0])
	var other := int(raw[1])
	var job := int(raw[2])
	var step := int(raw[3])
	var choice := int(raw[4])
	var started := int(raw[5])
	var here := int(raw[6])
	var there := int(raw[7])
	if job < 0 or job >= Watch.COUNT or not book.Yards.valid_site(book, book.sites, id) \
			or step < 0 or step >= Watch.ROUTES[job].size() or started < 0 or started > last \
			or Watch.has(word(id), job) or here < 0 or there < 0 \
			or here & ~Watch.reports(book, id, word(id), started):
		return false
	if job in Watch.TWIN:
		if not pair(book, id, other) or Watch.has(word(other), job) \
				or there & ~Watch.reports(book, other, word(other), started):
			return false
	elif other != -1 or there != 0:
		return false
	if not Watch.backed(job, here, there):
		return false
	var entry: Dictionary = book.Plan.new(book.catalogue(), floori(id / 6.0)).echoes[id % 6]
	var order := posting(entry, word(id), id, other, job, started, here, there)
	if (step == 0 and (choice != -1 or started != last)) or (step > 0 and not Watch.accepts(order, choice)):
		return false
	order.step = step
	order.choice = choice
	pending = order
	return true


func _valid_word(book, id: int) -> bool:
	var flags := word(id)
	var splits := 0
	for job: int in Watch.SPLIT:
		splits |= 1 << job
	if not (flags & Watch.MASK) or ((flags >> Watch.COUNT) & Watch.MASK) & ~(flags & splits):
		return false
	var local := Watch.reports(book, id, flags, last)
	if (Watch.has(flags, Watch.GRID) or Watch.has(flags, Watch.OFFICE)) and not Watch.backed(Watch.GRID, local, 0):
		return false
	for job: int in Watch.TWIN:
		var other := Watch.peer(id, flags, job)
		if not Watch.has(flags, job):
			if other != -1:
				return false
			continue
		if not records.has(other) or not pair(book, id, other) or Watch.peer(other, word(other), job) != id:
			return false
		if job == Watch.RELIEF and Watch.preference(flags, job) == Watch.preference(word(other), job):
			return false
		if not Watch.backed(job, local, Watch.reports(book, other, word(other), last)):
			return false
	return true


# Load after the ordinary service ledgers have validated their own outcomes.
# No scene or remote plan generation for historical addresses.
func restore(book, raw: Variant) -> bool:
	if not raw is Array or raw.size() != 5 or not Rules.whole(raw[0], VERSION, VERSION) \
			or not raw[1] is String or not Rules.valid_owner(raw[1]) or not Rules.whole(raw[2], 0, LIMIT) \
			or not raw[3] is Array or raw[3].size() > book.LIMIT - 24 or not raw[4] is Array:
		return false
	var draft = get_script().new()
	draft.owner = raw[1]
	draft.last = int(raw[2])
	var prev := 23
	for item in raw[3]:
		if not Rules.whole(item, 0, (book.LIMIT << Watch.WORD) - 1):
			return false
		var id := int(item) >> Watch.WORD
		if id <= prev or not book.Yards.valid_site(book, book.sites, id):
			return false
		draft.records[id] = int(item) & ((1 << Watch.WORD) - 1)
		prev = id
	for id: int in draft.records:
		if not draft._valid_word(book, id):
			return false
	if not draft._resume(book, raw[4]) or draft.empty():
		return false
	owner = draft.owner
	last = draft.last
	pending = draft.pending
	records = draft.records
	_marked = -1
	_prior = -1
	return true


func key() -> String:
	return "" if pending.is_empty() else PREFIX + str(pending.home) + "/" + str(pending.job)


func guide(id: int, tracked: String) -> String:
	if tracked.is_empty() or tracked != key():
		return ""
	if id == Watch.goal(pending):
		return Watch.contact(pending)
	# The village counter also sells the regular tram ride.
	return "town" if id in [pending.home, pending.peer] else ""


func visible_to(ship) -> bool:
	if empty() or ship.crew.bridge.guest or ship.flight.remote_helm:
		return false
	return valid_for(ship.store.get("pilot"), ship.flight.avionics.world.now)


# Like the terminal, this uses transient Atlas focus. An occupied island
# needs no synthetic survey pin. An explicit later mark always wins.
func mark(ship, id: int) -> bool:
	var book = ship.store.frontier
	if book.council != self or not book.available(ship) or not visible_to(ship) \
			or id < 24 or (not records.has(id) and id != Watch.goal(pending)):
		return false
	_prior = book.pin
	_marked = id
	book.focus = id
	book.freight.follow = false
	book.yards.follow = -1
	book.passengers.follow = -1
	book.water.follow = -1
	return true


func arrived(book, id: int) -> void:
	if _marked == id:
		if book.focus == id:
			book.focus = -1
		_marked = -1


func bearing(book, region: int, echoes: Array) -> int:
	if _marked < 0:
		return -1
	if book.focus not in [-1, _marked] or book.pin != _prior or book.freight.follow \
			or book.yards.follow >= 0 or book.passengers.follow >= 0 or book.water.follow >= 0:
		_marked = -1
		return -1
	var slot := _marked % 6
	if floori(_marked / 6.0) != region or slot >= echoes.size() or echoes[slot].kind != "island":
		return -1
	return slot
