# SPDX-License-Identifier: GPL-3.0-or-later
extends RefCounted
## Admission keys identify responsibilities, not evidence of completing them.
## All points are contact IDs. Only the last point is a landing.
const Commission = preload("../combat_pay/commission.gd")
const Rates = Commission.Rates
const Rescue = preload("../derelict_rescue.gd")
const Identity = preload("../pilot_deeds/identity.gd")
const Duty = preload("../registry/duty.gd")
const Language = preload("../game_language.gd")
const R = preload("../egregore_regions.gd")
const PREFIX := "watch/"
const LINES := {
	"precision_dock": {"title": "Orchard bearing", "path": [0, 1, 0], "seats": 1,
		"task": "Take the orchard bearing without landing, then return for a precise manual docking."},
	"damaged_return": {"title": "Alternate field", "path": [2, 7, 19], "seats": 1,
		"task": "Take the relay bearing. Slow down on approach to the island and land by hand with no new hull damage."},
	"blind_approach": {"title": "Relay handover", "path": [0, 1, 7, 2], "seats": 1,
		"task": "Take bearings on the orchard, then the relay. Use the Landing panel in simulation mode to dock precisely by hand."},
	"fleet_recovery": {"title": "Second approach", "path": [16, 14, 2, 16], "seats": 2,
		"task": "Take the atoll bearing. With Prism’s clearance, close to 600 m and pull out past 875 m without landing. Dock precisely by hand on return."},
	"threat_intercepted": {"title": "Shield patrol", "path": [17, R.JACKAL, 17], "seats": 1,
		"task": "Intercept or evade a missile, or disable Jackal. Bring the lookout back to the Exchange.", "quiet": 60},
	"convoy_protected": {"title": "Kiln relief", "path": [17, R.JACKAL, 20], "seats": 2,
		"task": "Protect both relief workers from Jackal. On approach to Kiln Caldera, cover 20 m at 10 m/s or less in the marked band, then land.", "quiet": 90},
	"crew_returned": {"title": "Homeward guard", "path": [11, 20, R.JACKAL, 17], "seats": 2,
		"task": "At Kiln, close by 20 m at ≤10 m/s. Evade or intercept a missile, or disable Jackal. Bring both crew members to the Exchange with no new hull damage.", "quiet": 120},
	"corridor_secured": {"title": "Clear passage", "path": [17, R.JACKAL, 12, 2], "seats": 2,
		"task": "In one pass, intercept one missile and evade another, or disable Jackal. Take the garden bearing, jump to Prism and dock.", "quiet": 180}
}
# A hunt requires a disable. Evading remains sufficient on a shield patrol.
# Lark uses the story manifest, not a second set of watch passengers.
const DISPATCH := {
	Rates.HUNT: {"title": "Hunt the Jackal", "path": [17, R.JACKAL, 17], "seats": 1,
		"task": "Disable Ash Jackal and bring your lookout back. Dodging alone won’t stop the pirate.", "quiet": 90},
	Rates.RESCUE: {"title": "Save the Lark crew", "path": [0, Rescue.POD, Rescue.INFIRMARY], "seats": 2,
		"task": "Hail the capsule. Bring both survivors to Lantern Biostation. No cargo required."}
}
const RENEWABLE := [Rates.HUNT, "convoy_protected"]
static var jobs := LINES.merged(DISPATCH)


static func t(source: String) -> String:
	return Language.t(source, "port-watch")


static func valid_stream(key: String) -> bool:
	return key.begins_with(PREFIX) and jobs.has(key.trim_prefix(PREFIX))


static func track(job: String) -> String:
	if job == Rates.RESCUE:
		return "rescue"
	return "space" if jobs[job].has("quiet") else "pilot"


static func requirement(job: String) -> String:
	return "threat_intercepted" if job == Rates.HUNT else job


static func task(job: String) -> String:
	return Rates.t(jobs[job].task) if job in DISPATCH else t(jobs[job].task)


static func offered(w, job: String) -> bool:
	if job == Rates.RESCUE:
		return w.rescue_story in ["silent", "answered"] and not w.replays.has(w.Replay.LARK) \
				and not w.record.marks.has("lark") and not w.record.marks.has(PREFIX + job)
	# A new hunt or relief party requires a fresh departure after
	# the previous protection has expired. Career proofs stay unique.
	return job in RENEWABLE or not w.record.marks.has(PREFIX + job)


static func allowed(h, job: String) -> bool:
	if not jobs.has(job) or Identity.local(h).is_empty():
		return false
	var p = h.store.pilot
	return p.course.graduated and Duty.current(p.world) == p.career \
			and (job == Rates.RESCUE or p.career.can_lead(track(job), requirement(job)))


static func other_work(h, job := "") -> bool:
	var w = h.flight.avionics.world
	var lark: bool = job == Rates.RESCUE
	var seats: int = w.Deck.LARK_CREW if lark and w.lark_phase() == "aboard" else 0
	var shared = h.computer.captain_freight
	var atlas = h.store.frontier
	if h.training.lesson != "" or h.training.voyage or h.day.trial.active() or h.store.pilot.gear.in_range() \
			or not h.store.recall.is_empty() or h.frontier.active or h.harbour.active \
			or atlas.towing or not atlas.freight.bill.is_empty() or w.pier_freight.get("held", 0) > 0 \
			or (w.get("trade_office") and w.trade_office.aboard()) or (w.get("company") and w.company.aboard()) or (w.get("workshop") and w.workshop.aboard()) \
			or w.passengers() != seats or not w.passage.is_empty() or w.cargo_contract() != "" \
			or w.survey.active >= 0 or not w.orbital.job.is_empty() or w.expedition.get("phase", "done") != "done" \
			or (not lark and w.lark_phase() == "answered") or w.cat_phase() in ["found", "aboard", "called"] \
			or h.flight.avionics.assisting >= 0:
		return true
	if shared.profile == h.profile and (not shared.active.is_empty() or shared.service.get("status") == "active"):
		return true
	# Unsigned offers are ordinary port advertisements, including the one
	# generated by opening the very same lounge.
	for ticket: Dictionary in w.fare_offers.values():
		if ticket.has("slot"):
			return true
	return false


static func patrol(a) -> String:
	if a.sector != R.CONTACTS[R.JACKAL].sector:
		return t("Find Jackal in Cinder Drift.")
	if a.raid.active(a):
		return t("That contact is a raider. Break off before looking for Jackal.")
	if a.hostile_id != R.JACKAL or not a.contact_present(R.JACKAL):
		return t("No Jackal patrol on the Exchange–Kiln lane.")
	if a.disabled_time > 0:
		return t("Jackal disabled · %d s of helm time left") % ceili(a.disabled_time)
	if not a.enabled[2]:
		return t("Power the sensors to track Jackal.")
	return ""


static func available(h, job: String) -> String:
	var a = h.flight.avionics
	var row: Dictionary = jobs[job]
	if not allowed(h, job):
		if job == Rates.RESCUE:
			return t("Watch cancelled")
		return t("Requires %s") % Duty.Career.stage_title(track(job), Duty.Career.Catalog.WORK[track(job)].keys().find(requirement(job)))
	if not offered(a.world, job):
		return t("Watch cancelled")
	if other_work(h, job) or h.flight.expedition.pending >= 0 or h.flight.expedition.away():
		return t("Finish the other assignment first.")
	if row.seats > a.world.seat_limit:
		return t("Crew seats needed · %d") % row.seats
	if job in RENEWABLE:
		var last: int = a.world.record.marks.get(PREFIX + job, -row.quiet)
		if last + row.quiet > a.world.now:
			return t("Freight protected for %d s") % (last + row.quiet - a.world.now)
	if job == Rates.RESCUE and (a.enabled.size() < 4 or not a.enabled[3]):
		return Rates.t("Power communications to hail the capsule.")
	var rate := Rates.quote(job)
	if not rate.is_empty() and not Commission.available(a.world, "combat/port/" + job, rate):
		return Rates.t("Watch unavailable for now")
	if row.has("quiet"):
		return patrol(a)
	if 7 in row.path and not a.enabled[2]:
		return t("Power the sensors for the relay.")
	return ""


static func title(job: String) -> String:
	return Rates.t(jobs[job].title) if job in DISPATCH else t(jobs[job].title)


static func outcome(job: String) -> String:
	if job == Rates.RESCUE:
		return Rates.t("Both survivors reached the clinic")
	if jobs[job].has("quiet"):
		return t("Freight protected for %d s") % jobs[job].quiet
	return t("Approach readout unlocked · %s") % R.CONTACTS[jobs[job].path.back()].name
