# SPDX-License-Identifier: GPL-3.0-or-later
extends RefCounted
## A reason to travel, never a booking, a staffed post or a paid shift.
const Census = preload("census.gd")
const Needs = Census.Needs
const JOBS = Census.Jobs.Roles.JOBS
const URGENT := 60
# Explicit passenger kits, independent of catalogue indices. A pump fitter
# can help the local repair shop. Mail and parcels share the courier kit.
const KIT := {
	"botanist": Needs.CLOTH[Needs.PLANTS], "mechanic": 1, "repairer": 1,
	"cartographer": Needs.CLOTH[Needs.CHART], "baker": Needs.CLOTH[Needs.BREAD],
	"postman": 4, "courier": 4, "astronomer": 5,
}


# Stable kit order settles exact ties independently of the UI.
static func _prefer(specialty: bool, urgency: int, minutes: int, best: Dictionary) -> bool:
	if best.is_empty():
		return true
	if specialty != best.specialty:
		return specialty
	if urgency != best.urgency:
		return urgency > best.urgency
	return minutes > best.minutes


# The local allocation has already accounted for commitments, deliveries,
# stock, primary staff and shared duties. Compare work in minutes, not in
# loaves versus letters. A district preference cannot open a filled post.
static func vacancy(entry: Dictionary, report: Dictionary, usual: int) -> Dictionary:
	if not report.ok or report.population == 0 or entry.kind != "island" or report.address != entry.key:
		return {}
	var first := Needs.survey(entry, report.context.links)
	var best := {}
	for key: String in KIT:
		if not report.vacancies.has(key):
			continue
		var role: int = KIT[key]
		var slot := Needs.CLOTH.find(role)
		if slot >= 0 and first.needs[slot] == 0:
			continue
		var row: Dictionary = report.jobs[key]
		var minutes: int = row.vacant * JOBS[key].minutes
		# At a port, freight rounds are also a local speciality.
		var specialty: bool = role == usual or (first.port and "freight" in row.reasons)
		if not _prefer(specialty, row.urgency, minutes, best):
			continue
		best = {"role": role, "key": key, "specialty": specialty, "urgency": row.urgency, "minutes": minutes,
				"vacant": row.vacant, "unstaffed": row.unstaffed, "reasons": row.reasons.duplicate()}
	return best


# Sounding-v1 stores only the endpoints of a trip. Reconstruct the same
# opening conditions on either side, even after a new ferry or workshop.
# On unclaimed land this projects a *serviced* colony. Only the manifest
# checks actual settlement and transport before offering the journey.
static func first_call(entry: Dictionary, trades: Dictionary) -> Dictionary:
	var first := Needs.survey(entry)
	var choice := _pick(entry, first, trades[first.craft])
	choice.forecast = not entry.has("district")
	return choice


static func _pick(entry: Dictionary, first: Dictionary, usual: int) -> Dictionary:
	var slot := Needs.first(first)
	# A time-critical first-shift request comes before regular staffing.
	if slot >= 0 and first.priority[slot] >= URGENT:
		return {"role": Needs.CLOTH[slot], "basis": "urgent", "key": Needs.Roles[slot]}
	var report := Census.plan(entry, first.people, {"trade": true, "tram": entry.has("district")})
	var choice := vacancy(entry, report, usual)
	if not choice.is_empty():
		choice.basis = "vacancy"
		return choice
	# A field lab can ask a visiting astronomer for a timing reference.
	# The open post is still the physicist's. No dome or hire is implied.
	if report.ok and first.science and report.vacancies.has("physicist") and "astronomer" in JOBS.physicist.links:
		return {"role": KIT.astronomer, "basis": "support", "key": "physicist"}
	# Keep the existing visit when local staff can cover the whole period.
	# Never send a counter specialist to a counter with no opening order.
	var home := Needs.CLOTH.find(usual)
	if slot >= 0 and home >= 0 and first.needs[home] == 0:
		return {"role": Needs.CLOTH[slot], "basis": "counter", "key": Needs.Roles[slot]}
	return {"role": usual, "basis": "visit"}
