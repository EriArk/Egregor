# SPDX-License-Identifier: GPL-3.0-or-later
extends RefCounted
## Read the pilot's actual kit and receipts. No separate conversation stage.
const Journal = preload("journal.gd")
const Outfit = preload("../school_suit/outfit.gd")
const GearBook = preload("../kit_folio/binding.gd")
const Site = preload("../nearshore/site.gd")
const Recess = preload("../campus_break/recess.gd")
const SCANNER := "ship-field-scanner"


static func scanner(gear) -> String:
	if gear.in_range():
		return "loan"
	# first() searches the bag as well as the belt. The issue record
	# survives storage, so there is no need to enumerate the locker here.
	if gear.first("scanner").is_empty():
		return "locker" if gear.issued_field("scanner") else "issue"
	return "ready" if not Outfit.personal(gear, SCANNER).is_empty() else "damaged"


static func directions(p, state: String) -> String:
	match state:
		"locker":
			return GearBook.storage_hint(false) if p.course.graduated else Journal.t("Your field scanner is in your dorm locker.")
		"loan": return Journal.t("Return the practice gear before we work on the glass.")
		"damaged": return Journal.t("Your field scanner needs repair.")
	return Journal.t("Ask Fenlo by the flasks for a field scanner.")


static func next_stop(course) -> String:
	return Journal.t("Syd? Over at the range. I’d point, but I’ve only just got this lamp where I want it.") if course.current().get("goal") == "shot" else ""


static func pages(p, state: String) -> Array[String]:
	var c = p.course
	var lines: Array[String] = []
	if not c.completed("touchdown"):
		lines.append(Journal.t("Just a moment, I’ve nearly got this lamp adjusted… Tell you what, come back once you’ve landed on the far pad."))
		var current: Dictionary = c.current()
		if not current.is_empty() and current.id != "touchdown":
			lines.append(current.hint)
	elif state == "loan":
		lines.append(directions(p, state))
	elif c.completed("handoff"):
		match c.witnessed("handoff"):
			"sample_received": lines.append(Journal.t("Hold it up to the light… Well, I’ve still got light to hold it up to! Right piece. Thank you."))
			"data_received":
				if Journal.carried(c):
					lines.append(Journal.t("Ah, there’s the reading. That’s the bit I wanted! The glass? Keep it."))
				elif c.completed("collect"):
					# A summary alone cannot locate the physical sample.
					lines.append(Journal.t("Let me just check… Yes, my lamp’s still on. Thanks for taking a look at the glass!"))
				else:
					lines.append(Journal.t("I’ve got the reading, and we didn’t even have to lift the glass. Leave it there for the next pair of eyes."))
			_: lines.append(Journal.t("Let me just check… Yes, my lamp’s still on. Thanks for taking a look at the glass!"))
		var onward := next_stop(c)
		if not onward.is_empty():
			lines.append(onward)
	elif c.completed("scan"):
		if Journal.carried(c):
			lines.append(Journal.t("You can put the glass in my tray. Or do you want to keep it? Send me the reading through the tray and we’re done."))
		else:
			lines.append(Journal.t("That’s the loose one. You can leave it right there if you like. See the tray on this edge of the bench? Send me the reading from there."))
	elif state in ["locker", "damaged"]:
		lines.append(directions(p, state))
	elif c.completed("source"):
		lines.append(Journal.t("See that line? It goes straight to my lamp. What does your scanner make of the other piece?"))
	else:
		if not c.met("lab"):
			lines.append(Journal.t("See those two pieces of glass on the shared bench? One of them powers my lamp. In this light I can pick out cracks as fine as a hair."))
		if state == "issue":
			lines.append(Journal.t("Here, take this field scanner. Now, which piece can we lift off the bench and still have light to work by?"))
		else:
			lines.append(Journal.t("Try your scanner on the glass. Which piece can we take without leaving me in the dark?"))
	return lines


# Island-local feet and focus. Until the reading, point between the two
# pieces. The player chooses what to scan and whether to lift the sample.
static func target(p, isle) -> Dictionary:
	var c = p.course
	if not c.completed("touchdown") or c.completed("handoff") or isle.bench.is_empty():
		return {}
	var points: Dictionary = isle.bench.points
	if c.completed("scan"):
		return {"phase":"tray", "place":"lab", "stand":points.lab_stand, "look":points.tray}
	match scanner(p.gear):
		"issue":
			return {"phase":"fenlo", "place":"lab", "stand":Site.frame("lab") * Vector3(.6, 0, -.24),
				"look":isle.trail.staff("lab") + Vector3.UP * .86}
		"locker":
			return {"phase":"locker", "place":"dorm", "stand":Site.frame("dorm") * Recess.SPOTS[Recess.LOCKER].feet,
				"look":Recess.focus(Recess.LOCKER)}
		"ready":
			return {"phase":"bench", "place":"lab", "stand":points.lab_stand, "look":(points.loose + points.lamp) * .5}
	return {}
