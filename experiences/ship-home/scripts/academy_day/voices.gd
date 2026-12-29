# SPDX-License-Identifier: GPL-3.0-or-later
extends RefCounted
## Island speakers supply pages and optional replies for Talk.begin().
## Reading these lines never records a meeting, a lesson or a grant.
const GameLanguage = preload("../game_language.gd")
const Plan = preload("syllabus.gd")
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
		"register": "Orri’s under the awning. Sign in there, then come see me.",
		"intro": "Step into the ring. When you rank up, come back to the capsules below for an upgrade.",
		"again": "We call it pseudomatter. How does it feel to you?",
		"stable": "Steady now! When you rank up, take the west ramp down to the upgrade capsules.",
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
		"intro": "See the turquoise sail? The entrance is right under it. Come through when you’re ready.",
		"again": "Your training book remembers where you left off. Pick up wherever you like.",
		"arrived": "You found us! Tavi can help with the suit. Pick any lesson you like.",
		"captain": "Back for practice? Pick any exercise. Your pilot card stays yours.",
		"ready": "All done! Brin’s by the shipyard crane. You can sign for your Wayfarer there.",
	},
	"court": {
		"name": "Tavi",
		"intro": "Let’s get that suit on. I can show you the moves if you like.",
		"jump": "Both feet on solid ground? Give me a jump!",
		"dash": "Try a dash in midair. Give yourself room to land!",
		"grapple": "Hook the orange hub. Let the line pull you along.",
		"boots": "Lock your boots on the blue strip and follow the curve.",
		"invert": "Keep your boots on the curve. Feel the ground turn with you?",
		"glide": "See the high ring? Fly over with short bursts from your pack.",
		"touchdown": "Ease off over the high ring. Land with both feet inside.",
		"back": "That’s the suit course done! Lunch or Fenlo’s lab? Your call.",
		"again": "You’ve cleared the course! Fancy another run for fun?",
		"ready": "That’s everything! Brin’s waiting by the crane with your Wayfarer.",
	},
	"lab": {
		"name": "Fenlo",
		"intro": "One piece keeps my lamp on. Can you scan the loose one?",
		"again": "Look for the glass with no line to the lamp on your scanner.",
		"reading": "The tray takes glass or readings. Bag full? Just send the reading.",
		"both": "At the tray, hand in the glass or send the reading and keep it.",
		"accepted": "Got it. And look, we can still see each other!",
		"source": "That one powers my lamp. Try scanning the other piece.",
		"glass": "Easy to mix them up by eye. See what your scanner makes of them.",
		"ready": "My lamp’s still on and you’re all done! See Brin by the crane for your ship.",
	},
	"smith": {
		"name": "Rusk",
		"intro": "Fancy trying a blade or a gun? Gear is free at the ring and the range.",
		"again": "Every maker leaves a mark. Look right by the grip.",
		"armed": "Want to try another model? The loan ends when you leave the practice area.",
		"ready": "All set, pilot. Brin’s got your ship down by the crane.",
	},
	"range": {
		"name": "Syd",
		"intro": "Aim a practice gun from the line. One hit on any of the three plates counts.",
		"again": "Near or far, one aimed hit with a gun will do. Rounds are on us.",
		"hit": "Right on target! Want another round? Ammo’s on us.",
		"ready": "Nice shooting! Time to pick up your Wayfarer from Brin by the crane.",
	},
	"ring": {
		"name": "Tala",
		"intro": "Land a blade hit on the dummy. For defence, one block, dodge or parry will do.",
		"again": "Watch the hinge. Try a block, a dodge or a parry. Pick one!",
		"guard": "Good cut! For the next swing, take your pick. Block, dodge or parry.",
		"strike": "Nice defence! See the lines on the mat? Step in until your blade hits the dummy.",
		"done": "You’ve got the cut and the defence! Want to spar some more?",
		"parry": "Nicely turned. That’s one blow the mat won’t feel.",
		"ready": "Well fought! Brin’s by the crane. Go claim your Wayfarer.",
	},
	"yard": {
		"name": "Brin",
		"register": "Sign in with Orri under the awning. Then I’ll have a hull number for you.",
		"intro": "Your %s is under the crane. With your pass, go straight to the gangway lift.",
		"again": "I reckon the old joint picks up the portal’s vibration. Feel it?",
		"frame": "Your number’s %s. We’ll check it at the gangway lift. Got your pass?",
		"found": "Centre seat on the bridge. You can choose the little fox’s name and voice later.",
		"ready": "She passed her trials! Sign here when you’re ready to take your Wayfarer home.",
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


# Follow the same order as Tavi’s demonstration, including early landings.
static func _court(done: Dictionary) -> String:
	for row: Dictionary in Plan.GOALS.values():
		if row.chapter == "suit":
			for fact: String in row.facts:
				if not done.has(fact):
					return "intro" if fact == "equip" else fact
	return "again" if done.has("handoff") else "back"


static func _topic(place: String, seen: bool, done: Dictionary, issued: bool, ready: bool) -> String:
	if ready and not issued and PEOPLE[place].has("ready"):
		return "ready"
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
			if not done.has("register"): return "register"
			if done.has("stabilize"): return "stable"
		"dorm":
			if done.has("neighbour"): return "neighbour"
		"cafe":
			if done.has("rest") and not done.has("handoff"): return "rested"
		"archive":
			if done.has("sketch"): return "sketch"
		"academy":
			if issued: return "captain"
			if not done.has("reach"): return "intro"
			return "again" if done.has("equip") else "arrived"
		"court":
			return _court(done)
		"lab":
			if done.has("handoff"): return "accepted"
			if done.has("scan"): return "both" if done.has("collect") else "reading"
			if done.has("source"): return "source"
		"smith":
			if done.has_all(["blade", "firearm"]): return "armed"
		"range":
			if done.has("aim_hit"): return "hit"
		"ring":
			if Plan.achieved("guard", done):
				if not done.has("strike"): return "strike"
				return "parry" if done.has("parry") else "done"
			if done.has("strike"): return "guard"
		"yard":
			if issued: return "captain"
			if done.has("dock"): return "docked"
			if done.has("match_hull"): return "found"
			if done.has("hull"): return "frame"
			return "intro" if done.has("register") else "register"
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
	elif topic in ["hit", "parry", "guard", "strike", "done", "accepted", "back", "captain", "ready"]:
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
