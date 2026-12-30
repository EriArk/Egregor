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
			lines.append(t("I’m checking the packs. Go on through the Academy entrance first. I’ll be here when you get back."))
		else:
			lines.append(t("Once you’ve settled in, come in under the turquoise sail. I like to meet everyone on their first day."))
		var hint: String = course.current().get("hint","")
		if not hint.is_empty():
			lines.append(hint)
	elif retry:
		if id == "court":
			lines.append(t("I saw you do it. The record didn’t save, that’s all. Let’s try saving it again right here."))
		else:
			lines.append(t("That last bit’s missing from the book. Tavi’s still got the reading. You can save it with her."))
	elif phase.is_empty():
		if course.graduated:
			lines.append(t("Good to see you, Captain! Feel like another run? The strip’s yours any time."))
		elif not course.completed("scan"):
			var next: Dictionary = course.current()
			if next.get("id") == "scan" and next.get("place") == "dorm":
				lines.append(t("Fenlo could use a second pair of eyes on that lamp. Your field scanner’s in your dorm locker."))
			else:
				lines.append(t("You made it across! Got a minute for Fenlo? He could use a hand with that lamp of his in the lab."))
		elif not course.completed("handoff"):
			lines.append(t("Fenlo’s waiting for a reading. Send it from the lab tray, or drop the glass in there if you’d rather."))
		else:
			lines.append(t("You’ve earned your mark on the strip. Come back any time you feel like walking on the ceiling again."))
	elif phase == "equip":
		if id == "court":
			lines.append(t("How’s that across the shoulders? Let me adjust it. If you miss a platform, a puff from the pack will slow your fall."))
		else:
			lines.append(t("See the gold ring out in the yard? That’s Tavi beside it. First lesson’s with her. She’ll fit you for a training suit."))
	else:
		if id == "academy":
			lines.append(t("Heading back to Tavi’s strip? Let’s see what’s next…"))
		elif not wearing:
			lines.append(t("Here, let me help you back into the suit. We’ll carry on from the same spot."))
		lines.append(_step(phase,dashed))
	return lines


static func _step(phase: String, dashed: bool) -> String:
	match phase:
		"jump":
			if dashed:
				return t("Good dash! Now jump from solid ground on the strip.")
			return t("Jump from the strip and dash while you’re still in the air. Keep an eye on your charge!")
		"dash":
			return t("Good jump! For the dash, give sprint a quick tap while you’re airborne.")
		"grapple":
			return t("Hook that orange hub. Feel the line lift you? Now let go!")
		"boots":
			return t("Lock your boots onto the blue strip. When it bends, keep walking!")
		"invert":
			return t("Lock your boots back on and walk the blue curve. Keep going till the sky’s under your feet.")
		"glide":
			return t("Turn towards the high ring. Short bursts from the pack will get you across.")
		"touchdown":
			return t("Fly over to the high ring. Once you’re above it, ease off and land inside.")
	return ""
