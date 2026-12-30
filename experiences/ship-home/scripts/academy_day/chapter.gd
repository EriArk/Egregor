# SPDX-License-Identifier: GPL-3.0-or-later
extends RefCounted
## The day is a single story. Its public heading changes only at a major
## turn. The next unearned result supplies a landmark, never a new quest.
const Language = preload("../game_language.gd")
const STORIES = {
	"arrival": ["A wanderer’s first day",
		"My first ship starts here.",
		"Wanderers from different worlds built this shipyard. Orri can put my name on an order. Once I’ve had some practice and flown the trial, the Wayfarer is mine."],
	"campus": ["A wanderer’s first day",
		"I need to work outside the hull.",
		"The yard has my order. At the Academy I can try a spacewalk while the crew works on the ship. With gravity boots, the beam above my head becomes the floor."],
	"suit": ["Field practice",
		"I need a foothold on the hull.",
		"A missed step on the hull could send me drifting. Tavi’s rig lets me test the tether, boots and jetpack before I take them into space."],
	"field": ["Field practice",
		"Which glass is safe to move for Fenlo?",
		"Two pieces of glass, almost identical. One keeps the lamp lit. The scanner can tell them apart without taking either one away."],
	"arms": ["Field practice",
		"A shot at range, a blade up close.",
		"The yard lends out weapons and ammunition. I want to know how the gun handles and how close I can let an attacker get before I need the blade."],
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
	var story: Array = STORIES[act]
	var hint: String = page.get("hint","")
	var note: String = t(story[2])
	if act == "arrival" and page.get("id","") in ["stabilize","badge","settle"]:
		note = page.explanation
	return {"act":act, "title":t(story[0]), "hint":hint if hint != "" else t(story[1]),
		"note":note,"landmark":page.get("landmark", "")}
