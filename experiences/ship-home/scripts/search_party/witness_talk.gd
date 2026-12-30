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

static func _sighting(note: Array) -> String:
	match note[3]:
		"family": return t("Wait, two of them? An adult and a little one right by the water, and I only saw the big one!")
		"migrant": return t("A migrant down at the spring? And here I am getting a crick in my neck watching the sky!")
	if note[2] > 8: return t("Ah, rain. So much for watching the ripples. Now how do I tell when something’s splashing about?")
	return t("Hang on. If it didn’t rain at the spring, what made those rings on the water?")

static func _pages(florist: bool, row: Dictionary, visits: int, wet: bool, after: String) -> Array:
	if florist:
		var route := t("See the path by the bower? Follow it to the spring. If I were looking for Lio, I’d start there.")
		if after == "witness": return [route]
		var boots := t("Lio Tei? Every time he sets foot in here I can sweep up enough soil for a whole flower bed.")
		if wet: boots = t("Well, if anything can get the mud off Lio’s boots, it’s this rain.")
		elif visits % 2 == 1: boots = t("“I’ll be back before you tie that bow,” Lio said. Well, I tied it. I’ve even sold the bouquet.")
		return [boots, route if row.has("witness") else t("The car came back and no sign of him. Is that why you’re here? Looking for Lio?")]
	match Case.stage(row):
		"search":
			var rustle := t("Shh… There’s something in the grass. Oh! That was you? I very nearly wrote down “new species”.")
			if row.has("witness"): rustle = t("The florist sent you? Look, I wiped my boots this time. Both of them.")
			elif row.has("boot"): rustle = t("My boot prints led you here? Ha! I’ve always wondered what it’s like to be tracked.")
			return [rustle, t("I’m Lio. I sat down by the spring for a quick look. Next time I looked up, my ride was gone.")]
		"decide":
			var opening := t("Me? I’m fine. Even my notebook’s still dry. Oh, they must be worried sick down at the quay.")
			if after != "meet": opening = t("Here, I saved you a spot beside me. You can see the whole spring without moving your head.")
			if row.has("observe"):
				return [opening, t("What did you put down? Want to go over your notes together? Or just pass on my coordinates?")]
			return [opening, t("Could you pass on my coordinates? Or, if you’ve got a minute, take a look at the spring first. I’d love a second pair of eyes.")]
		"return":
			if row.has("study"):
				return [_sighting(row.observe), t("Send our notes to the team when you get back to your transport. I’ll be right here, listening for the car. I promise!")]
			return [t("I’ll stay right here by the spring so they can find me. This time I’m keeping an ear out for that engine."),
				t("Once you’re back at your transport, could you send my coordinates to the team?")]
		_:
			if row.has("compare"):
				if row.has("study"):
					var weather := t("Exactly the same rain in both places. I was rather fond of that theory, too.")
					if row.compare[2] > row.observe[2]:
						weather = t("Heavier rain by the bower. Well, somebody knew where to put a roof!")
					elif row.compare[2] < row.observe[2]:
						weather = t("More rain at the spring. Of all the places I could’ve sat down…")
					elif row.compare[2] == 0:
						weather = t("Dry in both places. Next time I’ll bring a picnic.")
					return [t("Let’s put your reading from the bower next to ours from the spring. Now then…"), weather]
				return [_sighting(row.compare), t("I’ll jot the time in the margin. Next time I’ll know when to be there.")]
			if row.has("study"):
				return [t("Look where my notebook falls open these days. Right on our page about the spring."),
					t("Could you measure the rain by the bower? If it’s dry, put down a zero. I want that reading too.")]
			return [t("I checked the coordinates you sent. You could land a pin on my favourite tuft of grass with those!"),
				t("Next time you’re at the spring, take another look for me. Then we can compare notes.")]

## Pass the actual result of search.speaker(), never a journal entry or a marker.
static func begin(ship, search: Search, identity: String, actor: Node3D) -> bool:
	return _speak(ship, search, identity, actor, "")

static func _speak(ship, search: Search, identity: String, actor: Node3D, after: String) -> bool:
	if not is_instance_valid(actor) or ship.speech.visible or not ship.kit.available(): return false
	if search.speaker(ship, identity, actor) != actor: return false
	var row: Dictionary = ship.flight.avionics.world.record.search_party
	var florist := identity == Search.FLORIST
	var title := L.t("Florist", "frontier-vocations") if florist else t("Lio Tei · Field naturalist")
	var wet: bool = ship.wildlife.ranges.rhythm.rain > .08
	var pages := _pages(florist, row, ship.speech.visits(identity), wet, after)
	var actions := {}
	var note := ""
	var scene: Variant = null
	if florist:
		if not row.has("witness"):
			actions["witness"] = t("Which way did he go?")
			scene = ship.get(&"search_scene")
	elif not row.has("meet"):
		actions["meet"] = t("Are you hurt?")
	elif Case.stage(row) == "decide":
		if row.has("observe"): actions["study"] = t("Let’s go over my notes")
		actions["relay"] = t("I’ll pass on your coordinates")
	var choices := []
	if not actions.is_empty():
		if not ship.store.writable:
			note = t("Saving is unavailable. Reopen this profile to try again.")
		else:
			for op: String in actions:
				if search.possible(ship, op, actor):
					choices.append({"id":op, "title":actions[op]})
		if scene is Object and is_instance_valid(scene) and scene.has_method(&"depot"):
			choices.append({"id":"depot", "title":t("I’m here for cargo")})
		if not choices.is_empty():
			choices.push_front({"id":"done", "title":t("I’ll come back later")})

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
		var offered := choices.any(func(choice: Dictionary) -> bool: return choice.id == answer)
		choices.clear()
		if not offered or answer == "done" or not alive.call() or ship.speech.visible: return
		if answer == "depot":
			if is_instance_valid(scene) and ship.get(&"search_scene") == scene and ship.kit.available():
				ship.search_scene.depot(ship)
			return
		if not ship.store.writable:
			ship.notify(t("Saving is unavailable. Reopen this profile to try again."))
			return
		var present := person.get_ref() as Node3D
		if not search.possible(ship, answer, present): return
		if not search.act(ship, answer, present):
			ship.notify(t("Could not save. Nothing changed. Talk again to retry."))
			return
		# Talk releases the walker before done. Reuse that panel synchronously,
		# with a fresh row, contact check and a safe cursor on the next reply.
		if ship.profile == pilot and ship.wildlife.ranges == land.get_ref():
			_speak(ship, search, identity, present, answer)
	if not florist and actor.has_method(&"attend"):
		actor.call(&"attend", actor.get_parent_node_3d().to_local(ship.walker.global_position), Case.stage(row))
	return ship.speech.begin(identity, title, pages, actor, {
		"species":"Citizen", "range":3.5 if florist else 2.4, "note":note,
		"choices":choices, "alive":alive, "done":done})
