# SPDX-License-Identifier: GPL-3.0-or-later
extends RefCounted
## The day is a single story. Its public heading changes only at a major
## turn. The next unearned result supplies a landmark, never a new quest.
const Language = preload("../game_language.gd")
const STORIES = {
	"arrival": ["My first day as a wanderer",
		"My name on a shipyard order?",
		"Wanderers from all sorts of worlds built this yard. Orri can order a ship in my name. I pass the course, bring the Wayfarer back from trials, sign the papers… and she’s mine?"],
	"campus": ["My first day as a wanderer",
		"I need to work outside the hull.",
		"My order’s in. While they build the ship, I can practise spacewalks at the Academy. I want to try those gravity boots. Imagine walking on the underside of a beam."],
	"suit": ["Practice at the Academy",
		"Will the boots hold me upside down?",
		"If I slip off the hull, how do I get back? I’d like to find out on Tavi’s rig, with the tether, boots and jetpack handy and the ground still under me."],
	"field": ["Practice at the Academy",
		"Which glass can I lift without putting out the lamp?",
		"Two identical pieces of glass on Fenlo’s bench. Which one keeps the lamp lit? I’d like to find out while I can still see. With a scanner I won’t have to touch either one."],
	"arms": ["Practice at the Academy",
		"A shot at range, a blade up close.",
		"Syd lends out carbines, and the rounds are free. But if someone gets past my sights, how much room will I need to swing a blade? I can try that on Tala’s dummy."],
	"flight": ["A trial run for Wayfarer",
		"A round trip will test the ship.",
		"I keep thinking of Wayfarer as mine. The yard still owns it. I have to fly it through the gate and back to pad 33. I can let the ship handle the landing."],
	"handover": ["A ship of my own",
		"Brin can sign the ship over to me.",
		"Wayfarer’s back on the pad. One signature and I’ll have rank F on my card. I wonder how my name will look on that plate."],
	"issued": ["A ship of my own",
		"I choose where to fly next.",
		"There it is, my name on the plate. Next time I bring Wayfarer in for work, I’ll see the crew on Threshold again. Come to think of it, I can just drop in."],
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
