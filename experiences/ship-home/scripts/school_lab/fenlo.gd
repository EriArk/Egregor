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
	return Journal.t("Syd’s at the range.") if course.current().get("goal") == "shot" else ""


static func pages(p, state: String) -> Array[String]:
	var c = p.course
	var lines: Array[String] = []
	if not c.completed("touchdown"):
		lines.append(Journal.t("I’m adjusting this lamp. Come back once you’ve landed on the far pad."))
		var current: Dictionary = c.current()
		if not current.is_empty() and current.id != "touchdown":
			lines.append(current.hint)
	elif state == "loan":
		lines.append(directions(p, state))
	elif c.completed("handoff"):
		match c.witnessed("handoff"):
			"sample_received": lines.append(Journal.t("You picked the right piece. Look, the lamp’s still on!"))
			"data_received":
				if Journal.carried(c):
					lines.append(Journal.t("I have the reading. Keep the glass."))
				elif c.completed("collect"):
					# A summary alone cannot locate the physical sample.
					lines.append(Journal.t("Thanks for checking the glass. My lamp’s still on!"))
				else:
					lines.append(Journal.t("I have the reading. The glass can stay on the bench."))
			_: lines.append(Journal.t("Thanks for checking the glass. My lamp’s still on!"))
		var onward := next_stop(c)
		if not onward.is_empty():
			lines.append(onward)
	elif c.completed("scan"):
		if Journal.carried(c):
			lines.append(Journal.t("My tray takes the glass or the reading. Send the reading to keep the glass."))
		else:
			lines.append(Journal.t("That piece is free. Bag full? Send the reading at the front of the bench."))
	elif state in ["locker", "damaged"]:
		lines.append(directions(p, state))
	elif c.completed("source"):
		lines.append(Journal.t("That one feeds my lamp. What does the scanner say about the other one?"))
	else:
		if not c.met("lab"):
			lines.append(Journal.t("See the two pieces of glass on our shared bench? One powers the lamp I use to spot tiny cracks."))
		if state == "issue":
			lines.append(Journal.t("Here, take this field scanner. Which piece could we lift without putting out the lamp?"))
		else:
			lines.append(Journal.t("Try your scanner on the glass at our shared bench. Which piece can we spare?"))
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
