# SPDX-License-Identifier: GPL-3.0-or-later
extends RefCounted
## The day is a single story. Its public heading changes only at a major
## turn. The next unearned result supplies a landmark, never a new quest.
const Language = preload("../game_language.gd")
const STORIES = {
	"arrival": ["A wanderer’s first day",
		"My own room and a pilot pass.",
		"The first wanderers left a mat by the portal. Good thing they did. Orri can help me settle in while I get used to this new body."],
	"campus": ["A wanderer’s first day",
		"The Academy trains us for spacewalks.",
		"From the quay I can see the cranes over the yard. What does it feel like to walk on the underside of a ship? I’d rather find out with grass under me."],
	"suit": ["Field practice",
		"The suit grips even under the hull.",
		"The yard looks different upside down. Tavi’s rig lets me find out how far the tether will carry me before I trust it in open space."],
	"field": ["Field practice",
		"Which glass is safe to move for Fenlo?",
		"Two pieces of glass, almost identical. One keeps the lamp lit. The scanner can tell them apart without taking either one away."],
	"arms": ["Field practice",
		"I’ll need to defend myself out there.",
		"The range is loud, but the mat next door is quiet. Out there I might have time to take aim, or just enough room to dodge."],
	"flight": ["Try out your Wayfarer",
		"A round trip will test the ship.",
		"The ship belongs to the yard until I’ve taken it through the gate and brought it back to pad 33. I can leave the landing to the ship."],
	"handover": ["A ship of your own",
		"Brin can sign the ship over to me.",
		"Wayfarer is back on the pad. One signature will put my name on the hull and earn me rank F. The first 1,000 credits will go towards my own voyage."],
	"issued": ["A ship of your own",
		"I choose where to fly next.",
		"My name is on the plate now. Threshold will still be here when I want to see the crew again or bring my ship in for work."],
}
const ACTS = {
	"arrival":"arrival", "tour":"campus", "suit":"suit", "field":"field",
	"arms":"arms", "ship":"flight", "pilot":"flight", "handover":"handover"
}


static func t(source: String) -> String:
	return Language.t(source, "journal-academy")


static func heading(page: Dictionary, course) -> Dictionary:
	var act: String = "issued" if course.graduated else ACTS.get(page.get("chapter"), "")
	if act.is_empty():
		return {}
	var text: Array = STORIES[act]
	var note: String = text[2]
	# A flight or time on the climbing rig can come before exploring the school.
	# Keep this entirely read-only, even for a pilot who did things early.
	if act == "campus" and course.completed("invert"):
		note = "I’ve seen the yard upside down. The Academy’s simulators can show me what it looks like from the pilot’s seat."
	if act in ["arrival", "campus", "suit", "field", "arms"] and course.chapter_done("pilot"):
		note = "The yard has my flight record. Brin will sign over the ship once my field practice is complete."
	return {"act":act, "title":t(text[0]), "hint":t(text[1]), "note":t(note),
		"landmark":page.get("landmark", "")}
