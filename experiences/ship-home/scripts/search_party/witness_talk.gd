# SPDX-License-Identifier: GPL-3.0-or-later
extends RefCounted
## Only an explicit address at the counter or beside the spring opens speech.
## The case owns all dates, evidence, eligibility and saving.
const Search = preload("adapter.gd")
const Case = Search.Case
const L = preload("../game_language.gd")

static func t(source: String) -> String:
	return L.t(source, "witness-talk")

static func caption(identity: String) -> String:
	match identity:
		Search.FLORIST: return t("Ask the florist")
		Case.PERSON: return t("Talk to the naturalist")
	return ""

static func _pages(florist: bool, row: Dictionary, visits: int) -> Array:
	var again := visits % 2 == 1
	if florist:
		return [t("Rain can wash away the prints. It won’t move the spring!") if again else
			t("Looking for the naturalist? I know those boots. They leave little gardens of mud."),
			t("Take the path from the bower to the spring. That’s where I’d look.")]
	match Case.stage(row):
		"search":
			return [t("I know that step now. It’s you again!") if again else
				t("Shh… Hear the grass? A boot makes quite a different sound from a paw."),
				t("You came looking for me? I’m fine. I’m watching the spring.")]
		"decide":
			var opening := t("I always leave a little room in my notebook for a second opinion.") if again else \
				t("Two people can watch the same patch of water and see different things.")
			return [opening, t("Shall we study your notes together, or will you just pass on my coordinates?") if row.has("observe") else
				t("Take a reading at the spring and we can study it. Or just pass on my coordinates.")]
		"return":
			return [t("Thanks for the notes. I’ll stay here by the spring.") if row.has("study") else
				t("Thanks for offering to pass on my coordinates. I’ll stay put."),
				t("Go on back. No need to wait for me.") if again else t("You can head back to your transport now.")]
		_:
			var thought := t("I like the sound of rain on leaves.") if again else \
				t("At the spring I listen as much as I watch.")
			if row.has("compare"):
				return [thought, t("It’s the little pauses between sounds that make me look up.")]
			return [thought, t("I wonder how it sounds under the bower. Could you check there?") if row.has("study") else
				t("If you take another look at the spring, we can compare notes.")]

static func _receipt(op: String) -> String:
	match op:
		"witness": return t("Route noted. Follow the path from the bower to the spring.")
		"meet": return t("Meeting recorded. Talk again to choose how to help.")
	return t("Decision recorded. Return to your transport.")

## Pass the actual result of search.speaker(), never a journal entry or a marker.
static func begin(ship, search: Search, identity: String, actor: Node3D) -> bool:
	if not is_instance_valid(actor) or ship.speech.visible or not ship.kit.available(): return false
	if search.speaker(ship, identity, actor) != actor: return false
	var row: Dictionary = ship.flight.avionics.world.record.search_party
	var florist := identity == Search.FLORIST
	var title := L.t("Florist", "frontier-vocations") if florist else t("Field naturalist")
	var pages := _pages(florist, row, ship.speech.visits(identity))
	var actions := {}
	var note := ""
	if florist:
		if not row.has("witness"): actions["witness"] = t("Note the route")
	elif not row.has("meet"):
		actions["meet"] = t("Record our meeting")
	elif Case.stage(row) == "decide":
		if row.has("observe"): actions["study"] = t("Study my observations")
		actions["relay"] = t("Pass on your coordinates")
		note = t("Choose just one. The decision is final.")
	var choices := []
	if not actions.is_empty():
		if not ship.store.writable:
			note = t("Saving is unavailable. Reopen this profile to try again.")
		else:
			choices.append({"id":"done", "title":t("Not now")})
			for op: String in actions:
				if search.possible(ship, op, actor):
					choices.append({"id":op, "title":actions[op]})

	# Case.advance replaces the row. A pending answer belongs to this shore,
	# this live actor and this exact revision, even within the same profile.
	var land := weakref(ship.wildlife.ranges) as WeakRef
	var person := weakref(actor) as WeakRef
	var pilot: String = ship.profile
	var alive := func() -> bool:
		var present := person.get_ref() as Node3D
		return is_instance_valid(ship) and present != null and land.get_ref() != null and ship.profile == pilot \
			and ship.wildlife.ranges == land.get_ref() and is_same(ship.flight.avionics.world.record.search_party, row) \
			and search.speaker(ship, identity, present) == present
	var done := func(answer: String) -> void:
		if not actions.has(answer) or not alive.call() or ship.speech.visible: return
		if not choices.any(func(choice: Dictionary) -> bool: return choice.id == answer): return
		if not ship.store.writable:
			ship.notify(t("Saving is unavailable. Reopen this profile to try again."))
			return
		var present := person.get_ref() as Node3D
		if not search.possible(ship, answer, present): return
		if search.act(ship, answer, present):
			ship.notify(_receipt(answer))
		else:
			ship.notify(t("Could not save. Nothing changed. Talk again to retry."))
	return ship.speech.begin(identity, title, pages, actor, {
		"species":"Citizen", "range":3.5 if florist else 2.4, "note":note,
		"choices":choices, "alive":alive, "done":done})
