# SPDX-License-Identifier: GPL-3.0-or-later
extends RefCounted
## The same receipt set drives what Orri sees, the open container and
## the next action in the journal. There is no second delivery in dialogue.
const Language = preload("../game_language.gd")
const Allotment = preload("../nearshore/allotment.gd")
const LEFT := {
	"uniform,key,pass": "Right where you left them, under the green light. Open the tray and you’ll find your key, uniform and pass.",
	"uniform,pass": "You’ve got the key, I see. Don’t forget your uniform and pass in the tray.",
	"uniform,key": "Pass in hand already? Have another look in the tray for your key and uniform.",
	"key,pass": "Got your uniform? Good. There’s a key and a pass for you in the tray too.",
	"uniform": "One last thing in the tray. Your uniform!",
	"key": "Don’t leave your key behind. It’s still in the tray.",
	"pass": "Your Academy pass is still in the tray.",
}


static func t(line: String) -> String:
	return Language.t(line,"arrival-counter")


static func at_desk(p, chat: Dictionary) -> void:
	var pages: Array[String] = []
	if not p.course.completed("allot"):
		pages.append(t("Oh, come on… The tray won’t open. Give me a moment, then ask me again."))
	elif p.course.completed("badge"):
		if p.course.completed("settle"):
			return
		pages.append(t("Room %s in the dorm. No need to fish out the key. The door reads it as you walk up.") % p.room())
	elif not p.course.examined("tray_brief") and p.remaining().size() == 3:
		pages.append(t("See that green light on the counter? The clasp’s come loose. Go ahead and open your tray."))
		pages.append(t("There’s your uniform, your Academy pass and the key to room %s. Go as far as you like, we’ll keep that room for you.") % p.room())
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
			page.explanation = t("Orri put my name on a ship order. I feel fine, but so do some of the people who faint on day one. Asha checks us all after the crossing.")
		"badge","allot","key_claim","uniform_claim","pass_claim":
			if day.completed("badge"):
				return
			if not day.completed("allot"):
				page.hint = t("Return to Orri for your things")
				page.landmark = t("Reception · beside the portal")
				page.explanation = t("Asha gave me the all clear. Back to Orri, then. She can get me a room of my own and a pass to the Academy.")
			else:
				var left := Allotment.left(day)
				if left.is_empty():
					return
				page.hint = t(FETCH[",".join(left)])
				page.landmark = t("Reception · tray on the counter")
				page.explanation = t("Orri’s keeping room %s for me. The tray under the green light is mine too. I can take what I need now and come back for the rest.") % Allotment.room(actor)
		"settle":
			if not day.completed("allot"):
				return
			page.hint = t("Enter your room")
			page.landmark = t("Dorm · room %s") % Allotment.room(actor)
			page.explanation = t("There’s a number on my key. %s. Between voyages I’ll know which door to come home to. I’ll get settled, then head to the Academy.") % Allotment.room(actor)
		"reach":
			page.hint = t("Head to the Academy. You can go via the harbour.")
