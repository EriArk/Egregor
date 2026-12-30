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
	"Raise a cup with the neighbours in a village dining room. Try an inhabited island at B.",
	"Decide what to do with the shell at the tide pool. On the same island, make the album’s first recording of that biome or study both the vein and the spring.",
	"Complete a ruin at C or elsewhere to open its return gate.",
	"Welcome a traveller and share a toast at supper on the same island.",
	"At one dig, scan the instruments in both layers, then the resonator.",
	"Record a new biome for your album or decide what to do with the empty shell at a tide pool.",
	"Open the return gate in a ruin with lifts.",
	"Complete the ruin at C. On an island in the same region, take the shell or leave it for the young.",
	"Welcome a passenger from the same region. On their new island, tap the vein and touch the spring.",
	"Bring a guest from A to the island and choose what to do with the shell at the tide pool. The regular ferry from A must serve that island."
]
const USES := [
	"Open with the host’s own words. Put the house recipe alongside your account of the tea you served.",
	"Piece together the three notes of the call. Pair the tide pool record with another observation from the island.",
	"Order the layers by age, trace the relay sequence or mark the habitat controls on each floor.",
	"Before you load up, see what the guest and the quay each offer for the same cargo.",
	"Mark both fields on the plan. Where can you jump higher? Where will the current carry you faster towards the core?",
	"Plot the headlands and landing pad on a scaled outline.",
	"How high is the top floor above the dock? Add up the distance each lift climbs.",
	"Plot both bearings, range and height change between C and the island.",
	"Trace the guest’s journey, then map the walk past the vein to the spring and back to the cave mouth.",
	"Each stop has its own sequence of lights. Check where the ferry calls now and how often you can trade there."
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
