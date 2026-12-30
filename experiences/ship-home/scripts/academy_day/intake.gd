# SPDX-License-Identifier: GPL-3.0-or-later
extends RefCounted
## The same receipt set drives what Orri sees, the open container and
## the next action in the journal. There is no second delivery in dialogue.
const Language = preload("../game_language.gd")
const Allotment = preload("../nearshore/allotment.gd")
const LEFT := {
	"uniform,key,pass": "Your key, uniform and pass are still here. Open the tray under the green light.",
	"uniform,pass": "You’ve got the key. Your uniform and pass are still in the tray.",
	"uniform,key": "You’ve got the pass. Take your key and uniform from the tray.",
	"key,pass": "That’s the uniform. Your key and pass are in the tray.",
	"uniform": "One thing left. Your uniform’s in the tray.",
	"key": "Don’t leave your key behind. It’s still in the tray.",
	"pass": "Your Academy pass is still in the tray.",
}


static func t(line: String) -> String:
	return Language.t(line,"arrival-counter")


static func at_desk(p, chat: Dictionary) -> void:
	var pages: Array[String] = []
	if not p.course.completed("allot"):
		pages.append(t("I can’t get the tray open. Give me a moment, then ask again."))
	elif p.course.completed("badge"):
		if p.course.completed("settle"):
			return
		pages.append(t("Room %s in the dorm. The door reads your key when you walk up.") % p.room())
	elif not p.course.examined("tray_brief") and p.remaining().size() == 3:
		pages.append(t("See the lit clasp on the counter? I’ve unlocked your tray."))
		pages.append(t("Your uniform, your Academy pass and the key to room %s. That room’s yours, even when you’re away flying.") % p.room())
	else:
		pages.append(t(LEFT[",".join(p.remaining())]))
	chat.pages = pages


const FETCH := {
	"uniform,key,pass": "Collect your uniform, key and pass",
	"uniform,key": "Collect your uniform and key",
	"uniform,pass": "Collect your uniform and pass",
	"key,pass": "Collect your key and pass",
	"uniform": "Collect your uniform",
	"key": "Collect your key",
	"pass": "Collect your pass",
}


# Page, journal, request for directions and world cue all resolve this
# same next action. A partial delivery is still one arrival goal.
static func describe(page: Dictionary, day, actor: String) -> void:
	var step: String = page.id
	match step:
		"register":
			page.hint = t("Introduce yourself to Orri")
			page.landmark = t("Reception · beside the portal")
		"stabilize":
			var ready: bool = day.examined("scanner_brief")
			page.hint = t("Stand inside the scanner" if ready else "See Asha at the clinic")
			page.landmark = t("Clinic · lit ring" if ready else "Clinic · beside reception")
			page.explanation = t("Orri put my name on a ship order. Asha checks everyone after the crossing. Even people who feel fine sometimes black out on their first day.")
		"badge","allot","key_claim","uniform_claim","pass_claim":
			if day.completed("badge"):
				return
			if not day.completed("allot"):
				page.hint = t("Return to Orri for your things")
				page.landmark = t("Reception · beside the portal")
				page.explanation = t("Asha has cleared me. Orri can set aside a room for me and issue a pass for the Academy.")
			else:
				var left := Allotment.left(day)
				if left.is_empty():
					return
				page.hint = t(FETCH[",".join(left)])
				page.landmark = t("Reception · tray on the counter")
				page.explanation = t("Orri has reserved room %s for me. My things are in the tray under the green light. Anything I leave there will be waiting when I get back.") % Allotment.room(actor)
		"settle":
			if not day.completed("allot"):
				return
			page.hint = t("Enter your room")
			page.landmark = t("Dorm · room %s") % Allotment.room(actor)
			page.explanation = t("My key says %s. The room is mine to come back to between voyages. Once I’ve moved in I can head for the Academy.") % Allotment.room(actor)
		"reach":
			page.hint = t("Go to the Academy via the harbour")
