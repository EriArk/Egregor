# SPDX-License-Identifier: GPL-3.0-or-later
extends RefCounted
## Present the same physical case at the lab and on the captain's board.
## Keys, grant and timetable belong to the world. Only the copy is local.
const Words = preload("../expedition_duty/text.gd")
const NAMES := {"researcher": "Researcher", "pilot": "Pilot", "traverse": "Buggy survey"}
const JOBS := {
	"researcher": "Join two researchers at Pier 03. Hand in two samples from Echo Orchard. The lab pays for the ferry.",
	"pilot": "Fly two researchers to Echo Orchard and back. Hand in the sealed sample case.",
	"traverse": "Fly the team to Echo Orchard. Take the instruments inland by buggy. Bring everyone back and hand in the samples.",
}

static func t(key: String) -> String:
	return Words.Lang.t(key, "field-fee")

static func boarding(w, site: int) -> String:
	var wait: int = w.Trip.wait_for_team(site, w.now)
	return Words.Lang.t("Boarding in %d:%02d", "school-map") % [wait / 60, wait % 60] if wait > 0 else t("Boarding now · Pier 03")

static func offered(pc, w) -> void:
	var mask: int = w.Trip.requested(w)
	var seats: bool = pc.ship.visit_berth() == pc.ship.flight.berth and w.passage.is_empty() \
			and w.seat_limit - w.passengers() >= w.Trip.PEOPLE
	for role: String in NAMES:
		var aboard := role != "researcher"
		var issue: String = w.Trip.funding_problem(w, role)
		var pay: String = Words.t("+%d cr") % w.Trip.Fee.V1[role] if issue.is_empty() else ""
		if aboard and not seats:
			issue = t("Dock your ship here and free two seats.")
		if aboard and not w.devices.online():
			issue = Words.Lang.t(w.devices.HINT, "school-map")
		var carrier := t("Your ship" if aboard else "Aboard Reed")
		var id := "field-research" if not aboard else "field-" + role
		pc.expedition_row(t(NAMES[role]), carrier if pay.is_empty() else carrier + "   /   " + pay,
				t(JOBS[role]), id, role, issue, issue.is_empty())
		pc.items.back().merge({"samples_needed": mask, "field_slot": floori(float(w.now) / w.Trip.SHIFT),
				"field_pay": pay, "field_pair": carrier, "field_title": t(NAMES[role])})

static func filed(pc, w) -> void:
	var e: Dictionary = w.expedition
	var archive := PackedStringArray()
	for i in w.Trip.KEYS.size():
		archive.append("%s · %d" % [Words.sample(i), int(e.archive[i])])
	pc.expedition_row(t("Case filed"), Words.t("+%d cr") % w.Trip.reward(e),
			Words.t("Samples archived. Fee paid.") + "\n" + "   ·   ".join(archive), "field-status")
	pc.items.back().field_title = t("Case filed")
