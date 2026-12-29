# SPDX-License-Identifier: GPL-3.0-or-later
extends RefCounted
## Public walking escorts between the quay and the village. One local evening
## and one morning roster, derived at the island's own solar time. No cargo,
## hiring, payout, random draw, plot, global timer or write on inspection.
const Trial = preload("../firstshift/trial.gd")
const Career = preload("../registry/career.gd")
enum { PATH, SHELTER, LIGHTS, LINK, GRID, ROUND, GUIDES, ROTA, RELIEF, OFFICE, COUNT }
const EVENTS := ["site_surveyed", "camp_supplied", "landing_lit", "outpost_connected",
		"utilities_restored", "shift_finished", "crew_assigned", "shifts_balanced",
		"sites_supplied", "enterprise_recovered"]
const TWIN := [LINK, RELIEF]
const SPLIT := [SHELTER, GUIDES, ROTA, RELIEF]
const MASK := (1 << COUNT) - 1
const WORD := 26 # 10 outcomes, 10 preferences, two slot+1 references
const PUBLIC := 255
const ROAD := 256
const STAFF := 512
const ALL := PUBLIC | ROAD | STAFF
# [local trade post, local office, other office, other trade post]
enum { QUAY, HALL, FAR_HALL, FAR_QUAY }
const ROUTES := [
	[QUAY, HALL], [QUAY, HALL], [QUAY, HALL], [QUAY, FAR_HALL, FAR_QUAY, HALL],
	[QUAY, HALL, QUAY, HALL], [QUAY, HALL], [QUAY, HALL], [QUAY, HALL],
	[QUAY, FAR_HALL, FAR_QUAY, HALL], [QUAY, HALL, QUAY, HALL]
]


static func track(job: int) -> String:
	return "settlement" if job < ROUND else "management"


static func allowed(career: Career, job: int) -> bool:
	return job >= 0 and job < COUNT and career.can_lead(track(job), EVENTS[job])


static func has(word: int, job: int) -> bool:
	return bool(word & (1 << job))


static func preference(word: int, job: int) -> int:
	return (word >> (COUNT + job)) & 1


static func peer(id: int, word: int, job: int) -> int:
	var slot := (word >> (20 if job == LINK else 23)) & 7
	return id - id % 6 + slot - 1 if slot else -1


static func install(word: int, job: int, other: int, choice: int) -> int:
	word |= 1 << job
	if job in SPLIT:
		word |= choice << (COUNT + job)
	if job in TWIN:
		word |= (1 + other % 6) << (20 if job == LINK else 23)
	return word


# A reciprocal post uses one agreement and complementary watches. Derive
# both ends from the original choice, never from the final button index.
static func installed(order: Dictionary, local: int, remote: int) -> Vector2i:
	var job: int = order.job
	var result := Vector2i(install(local, job, order.peer, order.choice), remote)
	if job in TWIN:
		result.y = install(remote, job, order.home, 1 - order.choice)
	return result


# A commissioned workshop, a resident already met, a shared meal, an opened
# quay, two issued products, a completed tide decision and a running terminal.
# Omit perishable maps and replaceable ferry routes from lasting endorsements.
# A council vote is valid evidence for the village, never the player's deed.
static func reports(book, id: int, word: int, now: int) -> int:
	var bits := 0
	if book.yards.running(id): bits |= 1
	if book.passengers.records.has(id): bits |= 2
	if book.suppers.phase(id) == book.Suppers.SHARED: bits |= 4
	if book.moorings.phase(id) == book.Moorings.OPEN: bits |= 8
	for role in [Trial.Needs.BREAD, Trial.Needs.PLANTS]:
		var row: Array = book.shifts.records.get(id * 3 + role, [])
		if not row.is_empty() and row[2] >= 0 and row[2] <= now and Trial.signed_off(row[0]):
			bits |= 16 if role == Trial.Needs.BREAD else 32
	if book.tides.phase(id) in [book.Tides.GATHERED, book.Tides.NURSERY]: bits |= 64
	if book.berths.terminal.serving(id) >= 0: bits |= 128
	if word & 7: bits |= ROAD
	if word & (7 << ROUND): bits |= STAFF
	return bits


static func backed(job: int, here: int, there: int) -> bool:
	if job % ROUND < 3:
		return true
	var both := here | there
	return here != 0 and (job not in TWIN or there != 0) and bool(both & PUBLIC) and bool(both & (both - 1))


static func amount(bits: int) -> int:
	var n := 0
	while bits > 0:
		bits &= bits - 1
		n += 1
	return n


# Each request is a crossing, not a head count. Workshops, supper, bakery
# and an open quay bring evening traffic. Incoming residents, seedlings,
# tidal work and a terminal increase the return watch. Even a small ward
# needs the two public rounds while its overflow desk is out of service.
static func requests(entry: Dictionary, notes: int) -> Vector2i:
	var people: int = Trial.Needs.survey(entry).people
	var base := 16 + ceili(people / 64.0)
	return Vector2i(base + amount(notes & 29) + int(entry.land.form in ["rift", "ridge", "summit"]),
			base + amount(notes & 226) + int(entry.habitat.biome in ["fen", "reed", "orchard"]))


static func capacity(word: int) -> Vector2i:
	var common := 2 + int(has(word, PATH)) + int(has(word, LIGHTS)) + int(has(word, ROUND))
	common += 2 * int(has(word, GRID)) + 2 * int(has(word, OFFICE))
	common += int(has(word, LINK)) + int(has(word, ROTA)) + int(has(word, RELIEF))
	var result := Vector2i(common, common)
	for job: int in SPLIT:
		if has(word, job):
			result[preference(word, job)] += 1 if job in [ROTA, RELIEF] else 2
	return result


static func improved(entry: Dictionary, notes: int, before: int, after: int) -> bool:
	var need := requests(entry, notes)
	return capacity(after).min(need) != capacity(before).min(need)


static func shift(entry: Dictionary, now: int) -> int:
	return 0 if posmod(Trial.minutes(entry, now), 1440) >= 720 else 1


# One evenly spaced departure for each covered crossing in this half-day.
# Both the counter and the street use this slot, including after a reload.
static func timetable(entry: Dictionary, clock: float, roster: Dictionary) -> Dictionary:
	var half := float(entry.habitat.cycle) * 0.5
	var elapsed := fposmod(clock + float(entry.habitat.offset) * half / 12.0, half)
	var count: int = roster.escorts[roster.shift]
	var period := half / count
	var slot := mini(count - 1, floori(elapsed / period))
	var age := elapsed - slot * period
	return {"slot": slot, "age": age, "period": period, "next": ceili(period - age)}


# Resolve only the selected district and its two reciprocal posts, using the
# loaded plan. A station switch can change today's footfall without cancelling
# yesterday's agreement. No recursive neighbours or offline reward backlog.
static func forecast(book, plan, id: int, now: int, preview := -1) -> Dictionary:
	var entry: Dictionary = plan.echoes[id % 6]
	# Only LINK and RELIEF install a second word. Neither changes the
	# partner's existing LIGHTS or ROTA, the two inputs to its help.
	var word: int = book.council.word(id) if preview < 0 else preview
	var notes := reports(book, id, word, now)
	var demand := requests(entry, notes)
	var window := shift(entry, now)
	if book.berths.linked(id) >= 0:
		demand[window] += 1
	var seats := capacity(word)
	var assistance := 0
	for job: int in TWIN:
		var other := peer(id, word, job)
		if other < 0:
			continue
		var remote: int = book.council.word(other)
		var opposite := shift(plan.echoes[other % 6], now) != window
		# At handover a lit post can guide a returning group. A second kit
		# can circulate when the partner's volunteers are on the other round.
		if job == LINK and (opposite or has(remote, LIGHTS)):
			assistance += 1
		if job == RELIEF and (opposite or has(remote, ROTA)):
			assistance += 1
	seats[window] += assistance
	return {"notes": notes, "shift": window, "requests": demand,
			"escorts": seats.min(demand), "shared": assistance}


static func goal(order: Dictionary) -> int:
	if order.is_empty():
		return -1
	return order.peer if ROUTES[order.job][order.step] >= FAR_HALL else order.home


static func contact(order: Dictionary) -> String:
	return "desk" if ROUTES[order.job][order.step] in [QUAY, FAR_QUAY] else "town"


# The caller must bring readings from the actual posting. Freeze demand at
# signature; a later vote, new service or sunrise cannot move a signed target.
static func choices(order: Dictionary) -> int:
	if order.step == 0 and (order.job in SPLIT or order.job in [LIGHTS, GRID, OFFICE]):
		return 2
	if order.step == 1 and order.job in [LINK, RELIEF]:
		return 2
	return 1


static func accepts(order: Dictionary, option: int) -> bool:
	if option < 0 or option >= choices(order):
		return false
	if choices(order) == 1:
		return true
	match int(order.job):
		LIGHTS: return option == order.home % 2
		LINK: return option == order.home % 2
		RELIEF: return option != order.choice
		GRID, OFFICE: return order.gaps[option] >= order.gaps[1 - option]
	return true
