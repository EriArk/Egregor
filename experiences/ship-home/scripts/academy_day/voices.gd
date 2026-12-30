# SPDX-License-Identifier: GPL-3.0-or-later
extends RefCounted
## Island speakers supply pages and optional replies for Talk.begin().
## Reading these lines never records a meeting, a lesson or a grant.
const GameLanguage = preload("../game_language.gd")
const Plan = preload("syllabus.gd")
const PEOPLE = {
	"portal": {
		"name": "Ves",
		"intro": "Hey, can you hear me? Easy, no rush to get up. I’m Ves, on portal duty. See that ring above us? It just spat you out onto this mat. You’re on Threshold. How do you feel?",
		"again": "Still spinning? Stay a bit. The mat can fit two.",
		"standing": "On your feet already? There’s Orri’s place, the red building right by the mat.",
		"hunch": "Listen to the portal hum when the yard fills up. I reckon it’s listening too, to the sound of our footsteps.",
		"captain": "Welcome home, Captain! Easy on the mat, will you? I’ve only just got it straight.",
		"roof": "See those old boards? The first wanderers laid them so the next lot would have somewhere to land.",
		"survey": "The first wanderers laid those boards. Did you happen to read the note in the margin?",
		"blanket": "That’s the one! First thing I do every shift. Sun blazing overhead and down comes someone wet through to the socks.",
		"home": "See that door with a light on each side? That’s reception. Orri’ll find you a room and point you to the doctor. Here, take my hand when you’re ready.",
		"lost": "I… I don’t remember how I got here.",
		"wait": "Hang on. Give me a minute.",
		"go": "Take Ves’s hand",
		"about": "And the people on this island? Who are they?",
		"recall": "Took me half a day to remember my own name when I came through. We’re all wanderers here. We came through the same gate, from different worlds.",
		"island": "Well, you’re looking at one. We built the place between us. Most of us fly ships. I mend them down at the yard. Tuesdays, I catch people falling out of the sky.",
		"prompt": "Talk to Ves",
		"ease": "When the spinning stops, Ves will help you up.",
	},
	"reception": {
		"name": "Orri",
		"intro": "I’m Orri. Let’s see about a room for you. What name shall I put down? Do you remember yours?",
		"wayfarer": "You can. I’ve already put your name on the order. After practice at the Academy, you’ll take a Wayfarer out on trial. Bring it back, sign the papers at the yard and it’s yours.",
		"memory": "Then tell me what you’d like to be called. Suppose I come to the dorm looking for you. Who do I ask for?",
		"doctor": "All set, %s. Go see Asha, our doctor. She checks everyone who comes through. I’ve seen a man sprint across the yard and faint five minutes later.",
		"next": "You’ll find her by the glowing ring in the clinic. Once she sends me the results, come straight back for your uniform, room key and Academy pass.",
		"ship": "Could I get a ship of my own here?",
		"later": "I’ll go see Asha.",
		"registered": "Still looking for Asha? Our doctor’s by the glowing ring in the clinic. Come back for your things after the checkup.",
		"stable": "Asha’s sent the results. Let me get your things.",
		"pass": "Your pass works now. And that key? It’s for your own room in the dorm.",
		"captain": "There you are, Captain! Well? How was the flight?",
	},
	"clinic": {
		"name": "Asha",
		"register": "Have you given Orri your name yet? Stop at reception by the portal first, then come back and I’ll examine you.",
		"intro": "I’m Asha, the doctor. Is the room still spinning? Let’s see how the crossing treated you.",
		"again": "Ready now? Right in the middle of the ring, please.",
		"stable": "There we go. Everything looks fine. If your sight starts to blur again, come straight back to me.",
		"upgrade": "Back for an upgrade? You’ll find the capsules at the foot of the west ramp.",
		"recover": "I’ve sent the results over to Orri. You can go back to reception for your things now.",
		"body": "See that ring? That’s my scanner. Stand right in the middle for me and keep still till the light goes out.",
	},
	"dorm": {
		"name": "Pip",
		"intro": "I’m Pip. I live next door. Leave the key in your pocket. Took me ages to work out where it went. Nowhere!",
		"again": "Go on, try your captain voice in the mirror. We all do it. Me too.",
		"neighbour": "Hear that thump? Somebody upstairs is practising landings in boots. Right over my head.",
	},
	"cafe": {
		"name": "Nima",
		"intro": "Come sit by the window with me. You can watch the ships come in from here.",
		"again": "I can tell when a freighter’s coming with my eyes shut. The spoons give it away.",
		"rested": "Going to the lab? Wait till you see Fenlo’s glass. Two pieces, and I can’t tell them apart.",
	},
	"archive": {
		"name": "Olin",
		"intro": "Here, have a look at the very first sketch of our shore. Where does that path end?",
		"again": "Just one Source, and between us we remember so many worlds. What’s the first thing you remember?",
		"sketch": "Before we had a single roof, the portal was already here. Do you suppose it follows a dream we all share?",
		"bird": "Look between those short boards by the portal. Do you see a little stone bird?",
		"tracing": "Ah, you found our bird! Lay the tracing over the sketch and hold them up to the light.",
		"margin": "See how the path stops right at the bird? Ves can tell you about that scribble in the margin.",
	},
	"academy": {
		"name": "Kit",
		"intro": "See the turquoise sail? The entrance is right under it. Come through when you’re ready.",
		"again": "Lose your place? Let’s have a look in your training book. We can pick up right where you left off.",
		"arrived": "Welcome to the Academy! See that gold ring out in the yard? Tavi’s there fitting people for suits.",
		"captain": "Another go, Captain? Pick a drill. Even if you land on your nose, you keep your pilot card.",
	},
	"court": {
		"name": "Tavi",
		"intro": "Want me to show you how to run the course in the suit?",
		"jump": "Both feet on solid ground? Give me a jump!",
		"dash": "Try a dash in midair. Give yourself room to land!",
		"grapple": "Hook the orange hub. Let the line pull you along.",
		"boots": "Lock your boots on the blue strip and follow the curve.",
		"invert": "Keep your boots on the curve. Feel the ground turn with you?",
		"glide": "See the high ring? Fly over with short bursts from your pack.",
		"touchdown": "Ease off over the high ring. Land with both feet inside.",
		"back": "That’s the suit course done! Lunch or Fenlo’s lab? Your call.",
		"again": "You’ve cleared the course! Fancy another run for fun?",
	},
	"lab": {
		"name": "Fenlo",
		"intro": "One piece keeps my lamp on. Can you scan the loose one?",
		"again": "Look for the glass with no line to the lamp on your scanner.",
		"reading": "The tray takes glass or readings. Bag full? Just send the reading.",
		"both": "At the tray, hand in the glass or send the reading and keep it.",
		"accepted": "That’s the loose piece. The other one’s still feeding my lamp.",
		"source": "That one powers my lamp. Try scanning the other piece.",
		"glass": "Easy to mix them up by eye. See what your scanner makes of them.",
	},
	"smith": {
		"name": "Rusk",
		"intro": "You can learn a lot from the grip. Want to try one? The range lends out guns and the ring lends out blades, all free.",
		"again": "Right by the grip, see that? Every smith has a mark of their own.",
		"armed": "Want to see how another one feels in your hand? Try it here. Loan gear goes back on the rack when you leave the practice area.",
	},
	"range": {
		"name": "Syd",
		"intro": "Three plates. Pick one. Take a carbine at the line and keep your sights on it as you fire. One hit’s enough.",
		"again": "Take your time lining up the shot. I only need one hit, and the rounds are on us.",
		"hit": "Right on target! Want another round? Ammo’s on us.",
	},
	"ring": {
		"name": "Tala",
		"intro": "Land a blade hit on the dummy. For defence, one block, dodge or parry will do.",
		"again": "See the arm pull back? That’s your cue. Block, dodge or parry. Once will do.",
		"guard": "Good cut! Here comes the reply. Block it, dodge it or turn it aside with your blade.",
		"strike": "Nice defence! See the lines on the mat? Step in until your blade hits the dummy.",
		"done": "You’ve got the cut and the defence! Want to spar some more?",
		"parry": "Nicely turned. That’s one blow the mat won’t feel.",
	},
	"yard": {
		"name": "Brin",
		"register": "I can give you a hull number as soon as I’ve got a name on the order. See Orri at reception, by the portal.",
		"intro": "See %s under the crane? We’re still putting those engines through their paces. Finish up at the Academy and give me a call from the lift.",
		"again": "Feel that tremor in the old joint? My bet is it’s picking up the hum of the portal.",
		"frame": "You’re clear to board %s. See the round lift under the hull? Up you go. I’ll be on the yard channel.",
		"found": "On the bridge, take the seat in the middle. The little fox? You can pick a name and a voice for her later.",
		"ready": "She’s passed her trials. Here, see that line? Put your name there when you’re ready and this Wayfarer goes home with you.",
		"captain": "She’s all yours now, Captain. Where are you taking her?",
		"docked": "Well, she’s back in one piece. Before I can sign her over, we’d better see what’s still open in your training book.",
	},
	"quay": {
		"name": "Idra",
		"intro": "See that boat from here? That’s the passenger run to Alder 06.",
		"again": "Our neighbours bring us parts. On the way back we load up the gear we’ve fixed for them.",
		"line": "Remember that ferry. If you ever find yourself a long way from your ship, you can still get home on it.",
	},
	"council": {
		"name": "Edda",
		"intro": "Come have a look at the board. Who needs a pilot on the far side of the water today?",
		"again": "Ever wonder who pays for your lessons and the ship? We all do. The money comes into our fund from trade and shipyard orders.",
		"jobs": "Got your eye on a job already? Once the yard hands over your ship, you decide which ones to take.",
		"captain": "Off on a job, Captain? Visiting someone? Or just out for a flight? That message on your receiver will keep.",
		"badge": "That pilot card’s yours to keep. When you feel like taking a job, you know where the board is.",
	},
	"magic": {
		"name": "Nevi",
		"intro": "Curious? Come and see me after graduation. The water can wait.",
		"again": "Look at the lines the wind leaves on the water. Different handwriting every day.",
		"invitation": "Still as a mirror, isn’t it? I bet you one drop of mana will send a ripple all the way to the rim. Want to try without getting a finger wet?",
		"begin": "Hold your hand just above the water. Now let a single drop of mana through.",
		"flow": "There they go! Now let go while you’ve still got mana to spare. Let’s see if we can get our mirror back.",
		"steady": "There you are. I can see your face again, and you’ve still got mana to spare. Here, see how this wand sits in your hand.",
		"bound": "It’s yours. Remember the ripple you made by hand? Try casting at the water with your wand now.",
		"effect": "I love the pattern that leaves on the water. Fancy trying it on metal? Mark the plate with Prism. Let your wand answer before the mark fades.",
	},
}


static func _text(source: String) -> String:
	return GameLanguage.t(source, "academy-day-talk")


# Follow the same order as Tavi’s demonstration, including early landings.
static func _court(done: Dictionary, wearing: bool) -> String:
	for row: Dictionary in Plan.GOALS.values():
		if row.chapter == "suit":
			for fact: String in row.facts:
				if not done.has(fact) and not (fact == "equip" and wearing):
					return "intro" if fact == "equip" else fact
	return "again" if done.has("handoff") else "back"


static func _topic(place: String, seen: bool, done: Dictionary, issued: bool, ready: bool,
		wearing: bool, upgrading: bool) -> String:
	match place:
		"portal":
			if issued: return "captain"
			if done.has("register"): return "hunch"
			if done.has("rise"): return "standing"
		"reception":
			if issued: return "captain"
			if done.has("badge"): return "pass"
			if done.has("stabilize"): return "stable"
			if done.has("register"): return "registered"
			return "intro"
		"clinic":
			if not done.has("register"): return "register"
			if upgrading and done.has("badge"): return "upgrade"
			if done.has("stabilize"): return "stable"
			return "intro"
		"dorm":
			if done.has("neighbour"): return "neighbour"
		"cafe":
			if done.has("rest") and not done.has("handoff"): return "rested"
		"archive":
			if done.has("sketch"): return "sketch"
		"academy":
			if issued: return "captain"
			if not done.has("reach"): return "intro"
			return "again" if wearing or done.has("equip") else "arrived"
		"court":
			return _court(done, wearing)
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
			if ready: return "ready"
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
		issued: bool, ready: bool, serial: String, wearing := false, upgrading := false) -> Dictionary:
	if not PEOPLE.has(place):
		return {}
	var person: Dictionary = PEOPLE[place]
	var topic: String = _topic(place, seen, done, issued, ready, wearing, upgrading)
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
	elif place == "archive" and landing:
		pages.append(_text(person.margin if compared else person.tracing))
	elif place == "archive" and compared:
		pages.append(_text(person.bird))
	elif place == "clinic" and topic == "stable" and not done.has("allot") and not items.has("stable_report"):
		pages.append(_text(person.recover))
	elif place == "clinic" and topic == "intro":
		if items.has("scanner_brief"):
			pages = [_text(person.again)]
		else:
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
			{"id": "learn", "title": _text("Let me try")},
		]
	return {"identity": "academy_day/" + place, "name_tag": _text(person.name),
		"pages": pages, "options": options}
