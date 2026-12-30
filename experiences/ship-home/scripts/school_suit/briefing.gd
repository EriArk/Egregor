# SPDX-License-Identifier: GPL-3.0-or-later
extends RefCounted
## Spoken guidance follows the actual run, including local practice after
## graduation. Reading a page never starts the run or issues a suit.
const Language = preload("../game_language.gd")


static func t(words: String) -> String:
	return Language.t(words,"suit-lessons")


static func pages(id: String, course, phase: String, wearing: bool, dashed: bool, retry: bool) -> Array[String]:
	var lines: Array[String] = []
	if not course.completed("reach"):
		if id == "court":
			lines.append(t("I’m checking the packs. Check in at the Academy entrance before you join me."))
		else:
			lines.append(t("I meet new students under the turquoise sail. Come through the entrance once you’ve settled in."))
		var hint: String = course.current().get("hint","")
		if not hint.is_empty():
			lines.append(hint)
	elif retry:
		if id == "court":
			lines.append(t("That last move didn’t save. Try saving it again here."))
		else:
			lines.append(t("Your last move didn’t save. You can try saving it again with Tavi."))
	elif phase.is_empty():
		if course.graduated:
			lines.append(t("Welcome back, Captain! The practice strip is yours whenever you like."))
		elif not course.completed("scan"):
			var next: Dictionary = course.current()
			if next.get("id") == "scan" and next.get("place") == "dorm":
				lines.append(t("Grab your field scanner from your dorm locker. Then go see Fenlo."))
			else:
				lines.append(t("You’ve cleared the strip! Fenlo needs a hand with a lamp in the lab."))
		elif not course.completed("handoff"):
			lines.append(t("Fenlo is still waiting for your results. Take the sample or its reading to the lab tray."))
		else:
			lines.append(t("Your suit training is complete. You can always come back for another run."))
	elif phase == "equip":
		if id == "court":
			lines.append(t("I’ll fit your training suit. If you miss a platform, the pack can slow your fall."))
		else:
			lines.append(t("Look for the gold ring on the practice strip. Tavi has a training suit for you."))
	else:
		if id == "academy":
			lines.append(t("Back to Tavi’s strip? Here’s where you left off."))
		elif not wearing:
			lines.append(t("I’ll help you back into the suit. We’ll pick up where you left off."))
		lines.append(_step(phase,dashed))
	return lines


static func _step(phase: String, dashed: bool) -> String:
	match phase:
		"jump":
			if dashed:
				return t("Good dash! Now jump from solid ground on the strip.")
			return t("Jump on the strip, then dash in the air. Watch the battery as you move.")
		"dash":
			return t("You’ve got the jump. Once you’re in the air, tap sprint to dash.")
		"grapple":
			return t("Hook the orange hub. Wait for the line to pull you up, then let go.")
		"boots":
			return t("Lock your boots on the blue strip. Keep walking around the bend.")
		"invert":
			return t("Lock your boots again and follow the blue curve until you’re upside down.")
		"glide":
			return t("Face the high ring. Use short bursts from your pack to fly across.")
		"touchdown":
			return t("Fly across to the high ring. Ease off the thrust and land inside it.")
	return ""
