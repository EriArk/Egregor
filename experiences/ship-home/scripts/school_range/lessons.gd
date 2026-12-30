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
				else t("I’ll set you up with loan gear as soon as Fenlo gets your results.")
		return (rule+" "+next).strip_edges()
	if course.graduated:
		match id:
			"range": return t("Got your eye on the far plate this time, Captain? Rounds are still on us.")
			"ring": return t("Back in the ring, Captain? How about knocking that arm aside this time?")
			"smith": return t("Found a model you like, Captain? Try one at the range. The rounds are on us.")
	if step == "yard":
		return t("That’s the last drill. See the shipyard crane? Brin’s there. Tell him you’re ready for a trial flight.")
	if step == "guard":
		return t("The dummy hits back. Watch the arm. It pulls back before it swings. One good block, dodge or parry will do.")
	if id == "smith":
		if step == "practice":
			return ""
		return t("Keep your money. Syd’ll lend you a carbine at the firing line. Won’t charge you for the rounds either.") if step == "shot" \
				else t("Thinking of buying a blade? Borrow one from Tala in the ring first. You can’t feel the balance by looking at it.")
	if id == "range":
		if step == "shot":
			return t("One stray round can pierce a hull. Borrow a carbine at the line. Pick a plate, steady your sights and give me one clean hit.")
		if step == "blade":
			return t("Hear that plate sing? That’s what I wanted. Tala’s ready for you in the ring.")
		return t("Another round? Pick a lane. I’ll keep you in ammo.")
	match step:
		"shot": return t("Tell you what. One aimed hit at Syd’s range and I’ll lend you a blade. Any plate you like.")
		"blade": return t("Stand too far back and all you’ll cut is air. Toes on the gold line, face the dummy. One cut through the cloth.")
	return t("Fancy another bout? Try a parry just before the arm reaches you.")
