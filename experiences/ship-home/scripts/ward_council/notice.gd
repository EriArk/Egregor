# SPDX-License-Identifier: GPL-3.0-or-later
extends RefCounted
## Shared wording for a resident, the counters and the captain's journal.
const Lang = preload("../game_language.gd")
const Ledger = preload("ledger.gd")
const Watch = Ledger.Watch
const Career = Watch.Career
const Guests = Watch.Trial.Guests
const JOBS := ["Survey the footbridge", "Stock a shelter", "Light the landing", "Link two posts",
		"Restore the power loop", "Walk a resident home", "Assign a guide team",
		"Balance the watches", "Share relief kits", "Reopen dispatch"]
const TASKS := [
	"Check both bridge markers with me. We’ll have room for one more group each way.",
	"Take these blankets to the office. Which watch can take two more groups across?",
	"See our beacon? Match its colour, then check the lights all the way to the office.",
	"Show the other village our beacon colour. Check their quay and bring the report back here.",
	"Power the watch with the longer queue at sign-up. Test the circuit on both banks and return.",
	"Walk home with me? We’ll pass both markers on the bridge and log the route at the office.",
	"Take the guides to the office. They can cover two more crossings. Morning or evening?",
	"Get both watches covered. We’ve got a spare guide. Who needs a hand?",
	"A kit for each village. One takes mornings, the other evenings. Bring the report back here.",
	"Take the longer queue on the sign-up sheet first. Check both desks and reopen dispatch."
]
const SEALS := ["File the survey", "Deliver blankets", "Open the lit path", "Open both posts",
		"Restore power", "Finish the walk", "Deploy guides", "Post the roster", "Release both kits", "Open dispatch"]


static func t(source: String) -> String:
	return Lang.t(source, "ward-council")


static func resident_key(id: int) -> String:
	return "frontier/ward/" + str(id) + "/neighbour"


static func resident(id: int) -> String:
	var index := resident_key(id).hash() % Guests.NAMES.size()
	if index == Guests.identity(id).hash() % Guests.NAMES.size():
		index = (index + 1) % Guests.NAMES.size()
	return Guests.t(Guests.NAMES[index])


static func shift(option: int) -> String:
	return t("Evening" if option == 0 else "Morning")


static func signal_name(option: int) -> String:
	return t("Amber" if option == 0 else "Turquoise")


static func counter(key: String) -> String:
	return Lang.t("Trade post" if key == "desk" else "Village office", "frontier")


static func destination(book, order: Dictionary) -> String:
	return book.address(Watch.goal(order)) + " · " + counter(Watch.contact(order))


static func clue(order: Dictionary) -> String:
	match int(order.job):
		Watch.LIGHTS, Watch.LINK:
			return t("Home beacon · %s") % signal_name(order.home % 2)
		Watch.RELIEF:
			if order.step == 1:
				return t("The first village took the %s watch. We’ll take the other one.") % shift(order.choice)
		Watch.GRID, Watch.OFFICE:
			return t("Groups waiting at sign-up · Evening %d · Morning %d") % order.gaps
	return t("Pass both bridge markers in order. Watch for the lights to turn green.")


static func action(order: Dictionary, option: int) -> String:
	if Watch.choices(order) == 2:
		if order.job in [Watch.LIGHTS, Watch.LINK]:
			return signal_name(option)
		return shift(option)
	if order.step == 0:
		return t("Start the walk")
	if order.step + 1 == Watch.ROUTES[order.job].size():
		return t(SEALS[order.job])
	return t("Test the return line" if order.step == 1 else "Collect the quay report")


static func forecast_text(seats: Vector2i) -> String:
	return t("Escorts · Evening %d · Morning %d") % [seats.x, seats.y]


static func return_note(career: Career, path: String) -> String:
	var rights := career.available(path)
	var gate := career.qualification()
	var parts := PackedStringArray()
	if rights > 0:
		parts.append(t("Choices left · %d") % rights)
	if gate.reason.is_empty() and not career.trial_sources(path).is_empty():
		parts.append(t("Rank %s trial") % Career.rank_letter(gate.target))
	if parts.is_empty():
		return ""
	return Lang.t("Threshold Isle", "pilot-card") + " · " + " · ".join(parts)


static func page(book, tag: String, past: bool) -> Dictionary:
	var council: Ledger = book.council
	var order := council.pending
	var steps := []
	var goal: int
	var title: String
	var tip: String
	if past:
		var tail := tag.trim_prefix(Ledger.PREFIX)
		if tail.length() > 5 or not tail.is_valid_int():
			return {}
		goal = int(tail)
		if tag != Ledger.PREFIX + str(goal) or not council.records.has(goal):
			return {}
		var word := council.word(goal)
		title = t("Village escorts")
		tip = forecast_text(Watch.capacity(word))
		steps.append([t("Services running · %d") % Watch.amount(word & Watch.MASK), true])
		for job: int in Watch.TWIN:
			if Watch.has(word, job):
				steps.append([t(JOBS[job]) + " · " + book.address(Watch.peer(goal, word, job)), true])
		steps.append([tip, true])
	else:
		if order.is_empty() or tag != council.key():
			return {}
		goal = Watch.goal(order)
		title = t(JOBS[order.job])
		tip = destination(book, order)
		for index in Watch.ROUTES[order.job].size():
			var stop := order.duplicate()
			stop.step = index
			steps.append([destination(book, stop), index < order.step])
	var origin: int = goal if past else order.home
	return {"key": tag, "ward": true, "frontier": goal, "title": title + " · " + book.address(origin),
			"tip": tip, "goal": -1, "pay": 0, "drop": "", "locked": "", "art": "yard",
			"origin": resident(origin), "endpoint": book.address(goal), "steps": steps}


static func pages(book, out: Array, past: bool, compact: bool) -> void:
	var council: Ledger = book.council
	if past:
		# One address, not ten career cards or two credits for an agreement.
		for id: int in council.records:
			var tag := Ledger.PREFIX + str(id)
			out.append({"key": tag, "field_card": id} if compact else page(book, tag, true))
	elif not council.pending.is_empty():
		var tag := council.key()
		out.append({"key": tag, "field_card": Watch.goal(council.pending)} if compact else page(book, tag, false))
