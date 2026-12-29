# SPDX-License-Identifier: GPL-3.0-or-later
extends RefCounted
## The table is editorial policy. Career owns the actual stage requirements.
const L = preload("../game_language.gd")
const E = preload("ledger.gd")
const JOBS := ["oral_history", "anomaly_verified", "ruin_study", "field_report", "local_law",
		"surface_survey", "level_survey", "return_route", "group_guided", "passage_published"]
const NAMES := ["Village voices", "Tidal bulletin", "Ruin catalogue", "Letters from the quay", "Field mechanics",
		"Coastal plan", "Lift section", "Return bearings", "Cavern guide", "Ferry corrections"]
const NOTES := [
	"Share a toast in the dining room on an inhabited island B.",
	"Settle a tide pool. On that island, record the biome in your album or sound both cave sites.",
	"Finish a ruin on C or another ruin and open its return gate.",
	"Welcome a traveller and finish a meal on the same island.",
	"Finish both layers and the resonator at an excavation.",
	"Record a biome in your album or settle a tide pool.",
	"Open the return gate in a ruin with lifts.",
	"Finish ruin C and settle an island tide pool in the same region.",
	"Welcome a local passenger. Sound the vein and touch the spring on that island.",
	"Bring a guest from A, settle the pool and open the regular ferry from A to that island."
]
const USES := [
	"Keep the host’s story, the drink you served and the house recipe.",
	"Recover the three calls and match the pool to a second observation.",
	"Reconstruct the layers, relay sequence or habitat controls floor by floor.",
	"Compare the guest’s offer with the local exchange before packing.",
	"Map the two forces and choose where to jump or ride the current.",
	"Plot the headlands and landing pad on a scaled outline.",
	"Read each lift span and the height above the dock.",
	"Plot both bearings, range and height change between C and the island.",
	"Follow the guest’s route, then the cave trail out and back.",
	"Check the lamp order, active stop and barter interval after a change."
]


static func t(line: String) -> String:
	return L.t(line, "atlas-office")


static func path(job: int) -> String:
	return "research" if job < E.COAST else "chart"


static func allows(career, job: int) -> bool:
	return job >= 0 and job < E.COUNT and career.can_lead(path(job), JOBS[job])


# Credit the new reconstruction, never rediscover the original law or ruin.
# A replacement at another stop can be corrected once per stop, in any order.
static func event(book, job: int, id: int) -> String:
	if job in [E.RUINS, E.LAW]:
		return "study_replicated"
	if job == E.PASSAGE:
		var port := id - id % 6
		for other in range(port + 1, port + 6):
			if other != id and book.editions.has(other, E.PASSAGE):
				return "passage_revised"
	return JOBS[job]


# Only walk the corresponding personal index on entering a section. No
# regional search, visits to unknown regions or allocation of room nodes.
static func addresses(book, job: int) -> Array[int]:
	var ids: Array = []
	match job:
		E.LETTER: ids = book.suppers.records.keys()
		E.SIGNAL, E.RETURN: ids = book.tides.records.keys()
		E.RUINS, E.LAW, E.LEVELS: ids = book.studies.keys()
		E.DISPATCH, E.GUIDE: ids = book.passengers.records.keys()
		E.COAST:
			ids = book.tides.records.keys()
			for id: int in book.album.payload():
				if not book.tides.records.has(id):
					ids.append(id)
		E.PASSAGE:
			for port: int in book.berths.records:
				ids.append(book.berths.line(port))
	var result: Array[int] = []
	for id: int in ids:
		if book.editions.has(id, job) or E.supports(book, id, job):
			result.append(id)
	if job == E.PASSAGE:
		for id: int in book.editions.records:
			if book.editions.has(id, job) and book.berths.line(id - id % 6) != id:
				result.append(id)
	result.sort()
	return result


static func caption(book, id: int, job: int) -> String:
	if job in [E.DISPATCH, E.GUIDE]:
		return book.Passengers.caption(book, id)
	if job == E.PASSAGE:
		return book.address(id - id % 6) + " → " + book.address(id)
	if job == E.RETURN:
		return book.address(id - id % 6 + 2) + " ↔ " + book.address(id)
	var e: Dictionary = book.Plan.new(book.catalogue(), floori(id / 6.0)).echoes[id % 6]
	if job == E.LETTER:
		var food = book.Suppers.Recipe
		return food.t(food.COMPANY[food.occupation(e)]) + "  ·  " + food.meal(e.habitat.biome)
	if e.kind == "relic":
		return L.t(e.label, "frontier-relic") + "  ·  " + str(e.decks)
	return L.t(e.label, "atlas-sounding")


# The same public signals a pilot can inspect before a jump. An example is
# never an eligible source, nor a discovery added just by reading the desk.
static func example(book, job: int) -> String:
	var atlas = book.catalogue()
	var ruin := job in [E.RUINS, E.LAW, E.LEVELS]
	for region in range(book.Atlas.HOME_COUNT, book.Atlas.RIM_END):
		if atlas.zones[region] < 0 or atlas.ports.has(region):
			continue
		var id: int = region * 6 + (2 if ruin else 1)
		if book.editions.has(id, job):
			continue
		if job in [E.LEVELS, E.LAW]:
			var e: Dictionary = book.Plan.new(atlas, region).echoes[2]
			if (job == E.LAW) != (e.style == "excavation"):
				continue
		return t("Chart example") + "   ·   " + book.address(id)
	return ""
