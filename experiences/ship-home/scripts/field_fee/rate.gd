# SPDX-License-Identifier: GPL-3.0-or-later
extends RefCounted
## One grant for a complete Orchard case. Keep every issued edition readable.
const Language = preload("../game_language.gd")
const Plan = preload("../expedition_duty/plan.gd")
const Line = preload("../public_line.gd")
const LEGACY := {"researcher": 16, "pilot": 28, "traverse": 44}
# Three seats fit every sixth Reed leg. At 840 s per repeat, or 1,680 s
# after one missed return, the base case pays 6,429 or 3,214 cr per hour.
# The charter includes both flights. Time, detours and replay add nothing.
const V1 := {"researcher": 1500, "commission": 1650, "expedition": 1800, "pilot": 3000, "traverse": 3600}


static func kind(e: Dictionary) -> String:
	return e.duty.kind if e.has("duty") else e.role


static func terms_v1(e: Dictionary) -> Dictionary:
	var job := kind(e)
	var fee: int = V1[job]
	var lab: int = LEGACY[e.role]
	# JSON restores nested numbers as doubles. Keep this small wire record
	# identical across restarts. All balances and the public quote use int.
	return {"v": 1.0, "kind": job, "slot": float(e.slot), "need": float(e.need),
			"first": e.duty.first if e.has("duty") else "",
			"fee": float(fee), "lab": float(lab), "support": float(fee - lab)}


static func valid(e: Dictionary) -> bool:
	# Before v1 the lab paid the entire fee even on an unboarded duty.
	if not e.has("field_fee"):
		return true
	var row: Variant = e.field_fee
	if not row is Dictionary or not Line.whole(row.get("v")) or row.v != 1:
		return false
	var expected := terms_v1(e)
	if row.size() != expected.size():
		return false
	for key: String in expected:
		if expected[key] is String:
			if not row.get(key) is String:
				return false
		elif not Line.whole(row.get(key)):
			return false
		if row[key] != expected[key]:
			return false
	return true


static func reward(e: Dictionary) -> int:
	if not e.has("field_fee"):
		return LEGACY[e.role]
	return int(e.field_fee.fee)


static func budget(w) -> int:
	# Preserve every invoice and hold, then leave a meal and the next wage.
	return w.new_work_budget(Plan.LAB)


static func problem(w, job: String, fare: int) -> String:
	var base: int = LEGACY.get(job, LEGACY.researcher)
	if budget(w) < base + fare or not w.authority.covers(V1[job] - base):
		return Language.t("This field trip is unavailable for now.", "field-fee")
	return ""


# Only called for a newly built, authorized order. Its full fee now lives
# in Trip.grant; neither a restore nor a filing needs a second appropriation.
static func reserve(w, e: Dictionary, grant: int) -> bool:
	if e.get("phase") != "ready" or not valid(e):
		return false
	var support := reward(e) - int(LEGACY[e.role])
	var lab := grant - support
	if lab < LEGACY[e.role] or budget(w) < lab:
		return false
	if support > 0 and not w.authority.spend(support):
		return false
	w.ports[str(Plan.LAB)].credits -= lab
	return true
