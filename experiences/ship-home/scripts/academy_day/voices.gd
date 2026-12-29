# SPDX-License-Identifier: GPL-3.0-or-later
extends RefCounted
## Island speakers supply pages and optional replies for Talk.begin().
## Reading these lines never records a meeting, a lesson or a grant.
const GameLanguage = preload("../game_language.gd")
const PEOPLE = {
	"portal": {
		"name": "Ves",
		"intro": "Easy now. Take my hand. I’ll mind your bag.",
		"again": "Still spinning? Stay a bit. The mat can fit two.",
		"standing": "Steady on your feet already! See that awning? Orri’s there.",
		"hunch": "I reckon the portal listens for footsteps. It hums when the yard fills up.",
		"captain": "Home again, Captain? Mind the mat. I’ve only just straightened it.",
		"roof": "See the old boards? The first arrivals laid them for the next ones.",
		"survey": "The first arrivals laid those boards. Did you see the note in the margin?",
		"blanket": "First job of every shift! Even on sunny days someone lands here soaking wet.",
		"home": "Tumble out of this portal and you’re one of us. Even with six ears.",
	},
	"reception": {
		"name": "Orri",
		"intro": "What should we call you? Have a look in the mirror, too.",
		"again": "Lots of us change our minds at the mirror. That’s why it’s here.",
		"registered": "Asha’s under the ring of lights. Come back for your pass afterwards.",
		"stable": "All set. Uniform, key and pass in the tray. Check the pockets!",
		"pass": "Your picture’s still there. The pass grows up with you.",
	},
	"clinic": {
		"name": "Asha",
		"intro": "Wiggle your fingers. Good. Let’s see how that new body holds together.",
		"again": "We call it pseudomatter. How does it feel to you?",
		"stable": "Steady as a rock. See the chambers below? That’s where I work on upgrades.",
		"body": "Our minds came from other worlds. Pseudomatter gives us bodies here.",
	},
	"dorm": {
		"name": "Pip",
		"intro": "I’m Pip, next door. Your key sticks a bit. Give it a wiggle.",
		"again": "Everyone practises their captain voice in that mirror. Even me.",
		"neighbour": "Hear that? Someone upstairs is learning to land in boots.",
	},
	"cafe": {
		"name": "Nima",
		"intro": "There’s a spot by the window. Want to watch the ships with me?",
		"again": "I can tell a freighter by the way the spoons rattle.",
		"rested": "Off to the lab? Fenlo’s got two bits of glass that look exactly alike.",
	},
	"archive": {
		"name": "Olin",
		"intro": "This is our first sketch of the shore. Look where the path ends.",
		"again": "One Source. So many worlds in our memories. What do you remember?",
		"sketch": "The portal’s older than our first roof. I wonder if it follows a shared dream.",
		"bird": "Look between the short boards by the portal. Can you spot the bird?",
		"tracing": "You found the bird! Hold the sketch up to the light with the tracing on top.",
		"margin": "That bird marks the end of the path. Ask Ves about the note in the margin.",
	},
	"academy": {
		"name": "Kit",
		"intro": "See that sail? Mark the door below it. Now you can wander a little.",
		"again": "Know the drill already? Show me. We’ll pick up where you left off.",
		"arrived": "You found us! Suit first, then Tavi’s yard. Or show Tavi what you know.",
		"captain": "Back for practice? Pick any exercise. Your pilot card stays yours.",
		"ready": "That’s the whole list. Brin has your papers down at the yard.",
	},
	"court": {
		"name": "Tavi",
		"intro": "See that pad above you? In a moment it’ll be under your feet.",
		"again": "If you slip, start from the nearest pad. I do it all the time.",
		"back": "Both feet back on the ground! Lunch or lab? Your call.",
	},
	"lab": {
		"name": "Fenlo",
		"intro": "One piece is yours to take. The other keeps my lamp on.",
		"again": "Watch the line on the scanner. Where does it go?",
		"both": "You spotted the difference already! Leave me the sample or send the reading.",
		"accepted": "Got it. And look, we can still see each other!",
		"source": "Found the feed? Leave that one in place and try the other.",
		"glass": "Easy to mix them up by eye. See what your scanner makes of them.",
	},
	"smith": {
		"name": "Rusk",
		"intro": "Try the weight in your hand. Leave your purse where it is.",
		"again": "Every maker leaves a mark. Look right by the grip.",
		"armed": "Both fit? Good. Bring the loan gear back when you’re done.",
	},
	"range": {
		"name": "Syd",
		"intro": "Pick a target. The near one counts just as much.",
		"again": "The first shot makes room for a round. Try reloading.",
		"hit": "There’s your mark! Come take a closer look when the lane’s clear.",
	},
	"ring": {
		"name": "Tala",
		"intro": "See the three lines? Find the one where your blade just reaches.",
		"again": "Watch the hinge. The dummy always gives itself away.",
		"parry": "Nicely turned. That’s one blow the mat won’t feel.",
	},
	"yard": {
		"name": "Brin",
		"intro": "Take a look at %s under the crane. We’ll meet here again.",
		"again": "I reckon the old joint picks up the portal’s vibration. Feel it?",
		"frame": "Think you can find yours? Here’s the number again. %s.",
		"found": "That’s the one. It’s ours for the trial. Give the fox my regards.",
		"ready": "Locks are snug. Check the number once more and sign when you’re ready.",
		"captain": "Your name on the plate at last. Where to, Captain?",
		"docked": "The ship’s back safe. See what’s left in your training book.",
	},
	"quay": {
		"name": "Idra",
		"intro": "That’s the passenger boat to Alder 06. You can spot it from here.",
		"again": "Our neighbours bring parts. We send back repaired gear.",
		"line": "Remember that line. You can ride home even if your ship’s elsewhere.",
	},
	"council": {
		"name": "Edda",
		"intro": "Try the job board. See who needs a pilot across the water.",
		"again": "Trade and yard orders fill our fund. It pays for your lessons and ship.",
		"jobs": "Found work you like? After handover the choice is yours.",
		"captain": "A job, a visit, a quiet flight? Your receiver can keep a message for later.",
		"badge": "The card’s yours for good. The job board’s open when you fancy a trip.",
	},
	"magic": {
		"name": "Nevi",
		"intro": "Come back after graduation if you’re curious. The water will be here.",
		"again": "Even the wind has a different handwriting every day.",
		"invitation": "Want to see what a drop of mana does to still water?",
		"begin": "Bring your hand close to the water. Let just a drop through.",
		"flow": "A little ripple is plenty. Can you quiet it again?",
		"steady": "Good control. Here, try the balance of this wand.",
		"bound": "That wand’s yours now. Try it on the water.",
		"effect": "See the new pattern? Try a weapon mark next, if you like.",
	},
}


static func _text(source: String) -> String:
	return GameLanguage.t(source, "academy-day-talk")


static func _topic(place: String, seen: bool, done: Dictionary, issued: bool, ready: bool) -> String:
	match place:
		"portal":
			if issued: return "captain"
			if done.has("register"): return "hunch" if seen else "home"
			if done.has("rise"): return "standing"
		"reception":
			if done.has("badge"): return "pass"
			if done.has("stabilize"): return "stable"
			if done.has("register"): return "registered"
		"clinic":
			if done.has("stabilize"): return "stable"
		"dorm":
			if done.has("neighbour"): return "neighbour"
		"cafe":
			if done.has("rest") and not done.has("handoff"): return "rested"
		"archive":
			if done.has("sketch"): return "sketch"
		"academy":
			if issued: return "captain"
			if ready: return "ready"
			if done.has("reach") and not done.has("equip"): return "arrived"
			if done.has("pin"): return "again"
		"court":
			if done.has("return_pad") and not done.has("handoff"): return "back"
		"lab":
			if done.has("handoff"): return "accepted"
			if done.has_all(["scan", "source"]): return "both"
			if done.has("source"): return "source"
		"smith":
			if done.has_all(["blade", "firearm"]) and not done.has("switch_back"): return "armed"
		"range":
			if done.has("aim_hit"): return "hit"
		"ring":
			if done.has("parry"): return "parry"
		"yard":
			if issued: return "captain"
			if ready: return "ready"
			if done.has("dock"): return "docked"
			if done.has("match_hull"): return "found"
			if done.has("hull"): return "frame"
			if not done.has("register"): return "again"
		"quay":
			if done.has("harbor") and not seen: return "line"
		"council":
			if issued: return "captain" if seen else "badge"
			if done.has("contracts"): return "jobs"
		"magic":
			if done.has("weave"): return "again"
			if done.has("effect"): return "effect"
			if done.has("wand"): return "bound"
			if done.has("release"): return "steady"
			if done.has("channel"): return "flow"
			if done.has("guide"): return "begin"
			if issued: return "invitation"
	return "again" if seen else "intro"


static func read(place: String, seen: bool, done: Dictionary, items: Dictionary,
		issued: bool, ready: bool, serial: String) -> Dictionary:
	if not PEOPLE.has(place):
		return {}
	var person: Dictionary = PEOPLE[place]
	var topic: String = _topic(place, seen, done, issued, ready)
	var line: String = _text(person[topic])
	if place == "yard" and topic in ["intro", "frame"]:
		line = line % serial
	var pages: Array[String] = [line]
	var landing := items.has("old_mat")
	var compared := done.has("sketch")
	if place == "portal" and landing and compared:
		pages.append(_text(person.survey))
	elif place == "portal" and not issued and landing:
		pages.append(_text(person.roof))
	elif place == "portal" and topic == "standing":
		pages.append(_text(person.home))
	elif place == "archive" and landing:
		pages.append(_text(person.margin if compared else person.tracing))
	elif place == "archive" and compared:
		pages.append(_text(person.bird))
	elif place == "clinic" and not seen:
		pages.append(_text(person.body))
	elif place == "lab" and topic == "intro" and (items.has("loose_glass") or items.has("lamp_glass")):
		pages.append(_text(person.glass))
	elif place == "yard" and items.has("early_joint") and topic in ["intro", "frame"]:
		pages.append(_text(person.again))
	elif place == "council" and not seen and not issued:
		pages.append(_text(person.again))
	var options: Dictionary = {"mood": "warm", "species": "Citizen"}
	if topic in ["invitation", "hunch", "sketch", "frame"]:
		options.mood = "curious"
	elif topic in ["hit", "parry", "accepted", "back", "captain", "ready"]:
		options.mood = "pleased"
	elif place in ["clinic", "archive", "magic"]:
		options.mood = "quiet"
	if place == "portal" and landing and compared:
		options.choices = [
			{"id": "blanket", "title": _text("“Leave a dry blanket here”?")},
			{"id": "later", "title": _text("Another time")},
		]
	elif topic == "invitation":
		options.choices = [
			{"id": "later", "title": _text("Another time")},
			{"id": "learn", "title": _text("Show me")},
		]
	return {"identity": "academy_day/" + place, "name_tag": _text(person.name),
		"pages": pages, "options": options}
