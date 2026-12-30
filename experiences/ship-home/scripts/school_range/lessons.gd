# SPDX-License-Identifier: GPL-3.0-or-later
extends RefCounted
## Read the active course each time. Historical receipts which are still
## waiting for a prerequisite cannot open a rack, a target or the ring.
const Layout = preload("../practice_art/layout.gd")
const Contact = preload("../practice_art/contact.gd")
const Sparring = preload("../practice_art/sparring.gd")
const Language = preload("../game_language.gd")


static func t(source: String) -> String:
	return Language.t(source,"range-lessons")


static func phase(course) -> String:
	if course.graduated:
		return "practice"
	if not course.completed("handoff"):
		return "locked"
	if not course.completed("aim_hit"):
		return "shot"
	if not course.completed("strike"):
		return "blade"
	if not (course.completed("block") or course.completed("evade") or course.completed("parry")):
		return "guard"
	return "practice" if course.completed("clearance") else "yard"


static func admits(course, at: String) -> bool:
	if at not in ["range","ring"]:
		return false
	return course.graduated or (course.completed("handoff") and (at == "range" or course.completed("aim_hit")))


static func teaching(course, at: String) -> bool:
	var step := phase(course)
	return (at == "range" and step == "shot") or (at == "ring" and step in ["blade","guard"])


static func free_practice(course, at: String) -> bool:
	return admits(course,at) and not teaching(course,at)


# Use the lab's island-local stand/look contract. Until the player picks
# a real firing line, show the nearest target. Never move a personal pin.
static func guidance(course, feet := Vector3.INF) -> Dictionary:
	var step := phase(course)
	match step:
		"shot":
			var lane := "near"
			if Contact.at_line(feet):
				var best := INF
				for key: String in Layout.LANES:
					var distance := feet.distance_squared_to(Layout.POINTS["line_"+key])
					if distance < best:
						best = distance
						lane = key
			return {"phase":step, "place":"range", "stand":Layout.POINTS["line_"+lane]-Vector3.RIGHT*.5,
					"look":Layout.POINTS["plate_"+lane]}
		"blade","guard":
			var cuff := Sparring.Ring.PIVOT-Vector3.UP*Sparring.CUFF_Y
			return {"phase":step, "place":"ring", "stand":Layout.POINTS.guard,
					"look":Layout.POINTS.dummy if step == "blade" else cuff}
		"yard":
			return {"phase":"bridge", "place":"yard", "stand":Layout.Site.stop("yard")}
	return {}


# Day owns the conversation, choices and speaker. These lines change no
# receipt and work on a return visit without asking for a second lesson.
static func instructor(course, id: String) -> String:
	if id not in ["range","ring","smith"]:
		return ""
	var step := phase(course)
	if step == "locked":
		var next: String = course.current().get("hint","")
		var rule := t("I’ll lend you a blade after one aimed hit at Syd’s range.") if id == "ring" \
				else t("I can lend you gear once Fenlo has your results.")
		return (rule+" "+next).strip_edges()
	if course.graduated:
		match id:
			"range": return t("Back for the far plate, Captain? The rounds are still on us.")
			"ring": return t("Welcome back, Captain. Want to try turning the arm aside this time?")
			"smith": return t("Try your own setup at the range, Captain. We supply the rounds.")
	if step == "yard":
		return t("That’s the last drill. Brin’s waiting by the crane at the shipyard.")
	if step == "guard":
		return t("The dummy hits back. Watch the arm wind up, then block, dodge or parry. One will do.")
	if id == "smith":
		if step == "practice":
			return ""
		return t("Syd has a carbine ready at the line. The loan and the rounds are free.") if step == "shot" \
				else t("Tala has a blade for you on the mat. Try the balance before you buy anything.")
	if id == "range":
		if step == "shot":
			return t("A stray shot can pierce a hull. Take a carbine at the line and aim. One hit on the paint will do.")
		if step == "blade":
			return t("That plate rang out nicely. Tala’s got the ring ready for you.")
		return t("Pick any lane for another round. The ammunition is free.")
	match step:
		"shot": return t("Take aim and hit any plate at Syd’s range. Then I’ll lend you a blade.")
		"blade": return t("Too far and you’ll cut air. Stand on the gold line, face the dummy and cut the cloth once.")
	return t("Fancy another bout? Try a parry just before the arm reaches you.")
