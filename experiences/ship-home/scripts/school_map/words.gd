# SPDX-License-Identifier: GPL-3.0-or-later
extends RefCounted
## Stable addresses stay in the model. Only the book translates a place.
const L = preload("../game_language.gd")
const Guide = preload("../academy_day/guide.gd")
const Card = preload("../atlas_card.gd")
const Line = preload("../public_line.gd")
const R = preload("../egregore_regions.gd")
const TABS := ["island", "atlas", "work", "tour"]
const District = preload("../nearshore/district.gd")
const TITLES := ["Walking map", "Atlas", "Jobs & ferry", "Island tour"]
const SYMBOLS := {
	"studios":"ship",
	"forge":"work", "utility":"tune", "residence":"user", "college":"course",
	"campus":"shield", "green":"pin", "depot":"cargo", "embankment":"ticket",
	"portal":"globe", "reception":"ticket", "clinic":"shield", "capsules":"tune",
	"archive":"list", "dorm":"user", "cafe":"tea", "council":"work", "quay":"cargo",
	"alder":"ticket", "yard":"work", "deck":"ship", "academy":"course", "court":"pin",
	"lab":"scan", "lamp":"radar", "magic":"wand", "smith":"tune", "ring":"shield", "range":"radar"
}
const USES := {
	"studios":"Through the arch, left at the broad avenue, then left again. Simulator time is free. Only a real flight counts at the yard.",
	"forge":"See how the yard assembles a Wayfarer. The handover desk stands by the old crane.",
	"utility":"Follow the island grid from its collectors to the reserve banks.",
	"residence":"Take a walk among the homes north of the dormitory.",
	"college":"Two flight simulators sit beneath the tall drums. For your first lesson, look for the turquoise sail.",
	"campus":"Take the upper path west to the suit course.",
	"green":"Stroll through the gardens east of the practice grounds.",
	"depot":"Follow supplies from the waterfront to the warehouses.",
	"embankment":"The footpath between Alder pier and the freight depot.",
	"portal":"The duty post welcomes each new arrival on the patched mat.",
	"reception":"After your checkup, Orri puts your uniform, key and pass in the tray.",
	"clinic":"The ring is for stabilization and check-ups.",
	"capsules":"Gained a rank? Take the west ramp down to the capsules for an upgrade.",
	"archive":"Look for the first sketch of this shore by the old slipway.",
	"dorm":"Find your room and check your appearance in the mirror.",
	"cafe":"Stop for lunch between lessons. The next class can wait.",
	"council":"Read the job board and trace the shipping lane to Lantern Reach.",
	"quay":"Check the public sailing by the scales. Follow the path to the pier.",
	"alder":"Take Alder to the biostation. Your ship and cargo stay behind.",
	"yard":"Brin oversees hull assembly by the old crane.",
	"deck":"The path ends at the gangway, clear of the landing pad.",
	"academy":"The entrance is under the turquoise sail. Tavi fits training suits by the gold ring in the yard.",
	"court":"Try the hook and gravity boots. Fly to the high ring and land inside.",
	"lab":"Scan the loose glass. At the tray, send the reading or hand in the glass.",
	"lamp":"The fixed glass feeds the lamp. Leave it in place.",
	"magic":"Come back after graduation if you want to learn to use a wand.",
	"smith":"Compare the practice weapons and read the maker’s stamp.",
	"ring":"Hit the dummy with a blade. Block, dodge or parry one blow.",
	"range":"Aim a practice gun from the firing line. One hit on any plate is enough."
}


static func t(source: String) -> String:
	return L.t(source, "school-map")


static func book(source: String) -> String:
	return L.t(source, "pilot-card")


static func name_of(source: String) -> String:
	return book(source) if source in ["Threshold Isle", "Nearshore"] else t(source)


static func contact(id: int) -> String:
	return name_of(R.CONTACTS[id].name)


# Only fixed places in the public chart get local names. Other addresses
# may be assigned freely and must round-trip verbatim.
static func port_name(site: int) -> String:
	return contact(site) if site in R.nearshore.berths else R.CONTACTS[site].name


static func place(id: String) -> String:
	if id in District.PLACES:
		return t(District.PLACES[id])
	match id:
		"alder": return t("Alder · Pier %s") % Line.PIERS[Line.ALDER]
		"capsules": return t("Treatment capsules")
		"lamp": return t("Lamp power source")
	return Guide.text(Guide.LANDMARKS.get(id, id)).get_slice(" · ", 0).get_slice("・", 0)


static func tag(id: String) -> String:
	match id:
		"alder": return "Alder " + Line.PIERS[Line.ALDER]
		"capsules": return t("Capsules")
		"lamp": return t("Power cell")
		"lab": return t("Lab")
	return place(id)


static func landmark(id: String) -> String:
	return Guide.text(Guide.LANDMARKS[id]) if Guide.LANDMARKS.has(id) else place(id)


static func product(source: String) -> String:
	var label := L.t(source, "dock")
	if label == source:
		label = L.t(source, "mission")
	if label == source:
		label = L.t(source, "station")
	return t(label) if label == source else label


static func distance(metres: float) -> String:
	return Card.t("%d m") % ceili(metres)


static func credits(value: int) -> String:
	return L.t("%d cr", "ferries") % value
