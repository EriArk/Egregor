# SPDX-License-Identifier: GPL-3.0-or-later
extends RefCounted
## Pavilion 01. Use the resident key for the portrait, voice and saved seat alike.
const L := preload("../game_language.gd")
const Case := preload("../search_party/case.gd")
const Ticket := preload("../orchard_passage.gd")
const TISA := "orchard/tisa"
const LIO := Case.PERSON
const SELLA := Ticket.PARTY + "/0"
const FLORIST := "orchard/florist"
const BORO := "orchard/boro"
const NEMI := "orchard/nemi"

# Only these pairs can survive the priority cut. Nemi fills the last empty seat.
const PAIRS := {
	LIO: [SELLA, FLORIST, BORO],
	SELLA: [FLORIST, BORO],
	FLORIST: [BORO],
	BORO: [NEMI]
}
# Match search_party/survivor, orchard_encounter and the nursery shift at Pier 03.
const PEOPLE := {
	TISA: {"model":"Chef_Female", "role":"kitchen", "uniform":Color("b54b32")},
	LIO: {"model":"Casual_Male", "role":"botany", "uniform":Color("28756f")},
	SELLA: {"model":Ticket.MODEL, "role":"attendant", "uniform":Ticket.COAT},
	FLORIST: {"model":"Casual_Female", "role":"attendant", "uniform":Color("61a465")},
	BORO: {"model":"OldClassy_Male", "role":"fitter", "uniform":Color("356383")},
	NEMI: {"model":"Casual_Female", "role":"courier", "uniform":Color("b97227")}
}
const TITLES := {
	TISA: "Tisa",
	LIO: "Lio Tei",
	SELLA: "Sella",
	FLORIST: "Florist",
	BORO: "Boro",
	NEMI: "Nemi"
}
const ARRIVALS := {
	TISA: "I’m Tisa, the cook at the café. I’ve got the best view from here.",
	LIO: "I knew that rustle! Just like the grass by the spring.",
	SELLA: "Remember my two saplings? One’s put out a new leaf.",
	FLORIST: "Ah, it’s you! I almost asked how many stems you wanted.",
	BORO: "Boro. I fix the winches on the pier. That squeak’s the bench.",
	NEMI: "I’m Nemi. I deliver letters down at the pier. This seat taken?"
}
const DISHES := {
	TISA: {
		"greens": "Listen to that snap! How did you get those leaves all the way here that crisp?",
		"fillet": "Look, the fish comes away in flakes. That’s just when I’d have taken it off the heat.",
		"game": "Can I have that corner of the steak? Yes, that one, with all the crust.",
		"milk": "How do you get a pancake off the pan without a mark on it? My first one always sticks.",
		"bread": "There’s that lovely tang again. I wonder if they’d spare a little starter from the Atoll for my café."
	},
	LIO: {
		"greens": "See where the leaf curls? Right along the vein. Even in a salad it does that!",
		"fillet": "Oh, I know this fish! I’ve drawn it dozens of times. I’ve never had it on a fork before.",
		"game": "I know that little sprig on the steak. It grows right at the edge of my boot prints.",
		"milk": "Hold that pancake still a moment. If you go by the brown spots, we’ve got a whole chart of the islands!",
		"bread": "I started timing the ants the moment that crumb fell. Look, they’ve found it already."
	},
	SELLA: {
		"greens": "I used to pick out the tender leaves like these when I packed Nila’s lunch.",
		"fillet": "You know what I’d put alongside this fish? One thin slice of sour apple.",
		"game": "Oh, that smell takes me right back under the oldest apple tree. That’s where we used to grill our steaks.",
		"milk": "Nila rolls hers up the moment it hits the plate. Me, I go round the edge first, picking off the lace.",
		"bread": "So this is the bread in Nila’s letters. Now I see why she keeps the heel for herself."
	},
	FLORIST: {
		"greens": "Hold on, let me see that leaf. Two of those round a bunch of daisies… Oh, go on, eat it.",
		"fillet": "I’ve got flowers right under my nose and all I can smell is that gorgeous fish.",
		"game": "That sprig on the steak? I’d have charged extra for it.",
		"milk": "Tuck this edge of the pancake in and… a rose! Oops, there goes a petal.",
		"bread": "Don’t tell my flowers, but even my best bouquet can’t compete with a loaf fresh out of the oven."
	},
	BORO: {
		"greens": "What was that crunch? Oh, the salad. Thought I’d have to go back out to the winch.",
		"fillet": "See that? Took the fish apart with one fork. Anyone tried that on a winch?",
		"game": "Could’ve left my knife in the toolbox. Look, I can cut this steak with the side of my fork.",
		"milk": "Look at that pancake. Perfect circle. You use a compass?",
		"bread": "Now that’s a proper crust. I like a bit of resistance."
	},
	NEMI: {
		"greens": "Catch my salad! The wind’s got it. That leaf’s halfway to the pier already!",
		"fillet": "Grill fish like this and you can leave the address off the envelope. I love it! I’d follow my nose from the pier.",
		"game": "For a steak like this I’d take the long route home every day.",
		"milk": "Look, two folds and I’ve got a letter. Who’s got a stamp?",
		"bread": "I’d know that bread anywhere. It gets a mailbag of its own or every letter in town will smell of it."
	}
}
# The guests taste the same finished dish. Only the cook speaks of preparing it.
const PANTRY := {
	"greens": "See those tiny leaves on top? I picked them out of your greens one by one. Too pretty to chop.",
	"fillet": "Your fish barely had time to sizzle before I took it off the grill. Here, try this bit.",
	"game": "I gave that game you brought a little rest before I cut it. See where all the juice stayed?",
	"milk": "That milk of yours was almost cream. I made the pancakes a little thicker. How do you like them?"
}
const HOUSE := {
	TISA: "Cups out already? Then we’re ready for my house salad. Those leaves were still growing a minute ago.",
	LIO: "Every time Tisa makes this salad I try to name all the leaves. There’s the one that always gets me!",
	SELLA: "Oh, Tisa, you saved me the tender hearts again. How do you always remember?",
	FLORIST: "Tisa, that salad’s a bouquet. I could tie a ribbon round it.",
	BORO: "Blindfold me and I’ll tell you it’s Tisa’s salad the minute somebody takes a bite."
}


static func guests(w) -> Array:
	var ids := [TISA]
	var row: Dictionary = w.record.search_party
	var field: bool = Case.valid(row, w.now)
	# Both endings leave Lio available by the spring once the report is in.
	if field and Case.stage(row) == "done" and not w.guest_parties.has(LIO):
		ids.append(LIO)
	# A replay never brings the permanent passenger back from Glass Atoll.
	var m: Dictionary = w.record.memories
	if m.has("met") and not m.has("boarded") and not m.has("arranged") and not m.has("arrived") \
			and not w.guest_parties.has(Ticket.PARTY) and not w.replays.has(Ticket.CASE):
		ids.append(SELLA)
	if ids.size() < 3 and field and row.has("witness") and not w.guest_parties.has(FLORIST):
		ids.append(FLORIST)
	if ids.size() < 3:
		ids.append(BORO)
	if ids.size() < 3:
		ids.append(NEMI)
	return ids


static func valid(ids: Variant) -> bool:
	if not ids is Array or ids.size() != 3:
		return false
	for id: Variant in ids:
		if not id is String:
			return false
	return ids[0] == TISA and PAIRS.has(ids[1]) and ids[2] in PAIRS[ids[1]]


static func spec(ids: Array) -> Dictionary:
	if not valid(ids):
		return {}
	var people := []
	for id: String in ids:
		var person: Dictionary = PEOPLE[id].duplicate()
		person["key"] = id
		people.append(person)
	return {"biome":"orchard", "people":people}


static func title(id: String) -> String:
	return L.t(TITLES.get(id, ""), "supper-company")


static func kind(id: String) -> String:
	return "Citizen" if PEOPLE.has(id) else ""


static func reaction(id: String, sku: String, source: String) -> String:
	if not DISHES.has(id) or not DISHES[id].has(sku):
		return ""
	if source == "house":
		return L.t(HOUSE.get(id, DISHES[id].greens), "supper-company") if sku == "greens" else ""
	if source == "pantry" and id == TISA and PANTRY.has(sku):
		return L.t(PANTRY[sku], "supper-company")
	if source in ["meals", "pantry"]:
		return L.t(DISHES[id][sku], "supper-company")
	return ""


static func arrival(id: String) -> String:
	return L.t(ARRIVALS.get(id, ""), "supper-company")
