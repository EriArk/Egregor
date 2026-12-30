# SPDX-License-Identifier: GPL-3.0-or-later
extends RefCounted
## Job ids, stage order, permissions, evidence and displayed thresholds all
## come from the same professional catalogue as the captain's certificate.
const Career = preload("../registry/career.gd")
const L = preload("../game_language.gd")
const CLIENT := "rift/watch"
const HELP := "assist"
const BRIEF := {
	HELP: "With a weapon, hit in both waves. Land two different moves and get a kill, or kill the Warden and one other foe. With a wand, land a spell in each wave.",
	"air_defence": "While a foe charges a blast, jump and strike them with your weapon. A diving strike also counts.",
	"party_guarded": "Stop a blast for each scout. Kill or stagger the attacker while the scout’s in the red circle.",
	"retreat_covered": "On the way back, move past the scout’s red circle towards the post. Stop the caster with your weapon.",
	"expedition_protected": "Use your weapon to stop a blast aimed at a scout and kill at least one wisp. Kill the Warden last, also with your weapon.",
	"spell_combined": "Cross two different elemental trails on the ground. Hit an enemy with the blend.",
	"hazard_dispersed": "When a scout’s in a red circle, interrupt the attacker with a spell. Try Frost.",
	"ward_held": "Keep the Link on the Warden until it runs out. The Warden must stay alive and in sight.",
	"flow_balanced": "Dispel a blast threatening a scout. Land hits with two spell forms and three elements. One element must be a blend."
}
const HINT := {
	HELP: "Cover the scouts",
	"air_defence": "Strike from the air",
	"party_guarded": "Intercept for both scouts",
	"retreat_covered": "Counter towards the post",
	"expedition_protected": "Guard · Warden last",
	"spell_combined": "Mix two ground traces",
	"hazard_dispersed": "Dispel a red circle",
	"ward_held": "Link to the Warden",
	"flow_balanced": "Dispel · 2 forms · 3 elements"
}


static func t(key: String) -> String:
	return L.t(key, "rift-watch")


static func jobs(track: String) -> Array:
	if track not in ["ground", "magic"]:
		return []
	return Career.Catalog.WORK[track].keys().slice(1, Career.Catalog.STEPS.size() + 1)


static func track_of(job: String) -> String:
	for id in ["ground", "magic"]:
		if job in jobs(id):
			return id
	return ""


# A completed watch keeps its proof if the pilot puts the focus away.
static func owns_wand(p) -> bool:
	return p != null and p.get("course") != null and p.get("gear") != null \
			and p.course.has_wand() and p.gear.has_wand()


static func wand(p) -> bool:
	return owns_wand(p) and p.gear.carries_wand()


static func allowed(p, job: String) -> bool:
	return _eligible(p, job, false)


static func can_report(p, job: String) -> bool:
	return _eligible(p, job, true)


static func _eligible(p, job: String, reporting: bool) -> bool:
	if not p or not p.get("course") or not p.get("gear") or not p.course.graduated or p.gear.in_range():
		return false
	if job == HELP:
		return true
	var track := track_of(job)
	if track.is_empty() or not p.get("career") or not p.career.can_lead(track, job):
		return false
	if track == "magic":
		return owns_wand(p) if reporting else wand(p)
	return true


static func next(p) -> int:
	var clients: Dictionary = p.career.snapshot().clients
	if not clients.has(CLIENT) and clients.size() >= Career.Ledger.MAX_CLIENTS:
		return 0
	var last := int(clients.get(CLIENT, [0])[0])
	return last + 1 if last < Career.Ledger.MAX_SERIAL else 0


static func title(job: String) -> String:
	return t("Escort a scout") if job == HELP else Career.event_name(job)
