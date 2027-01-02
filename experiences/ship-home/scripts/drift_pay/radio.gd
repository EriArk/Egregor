# SPDX-License-Identifier: GPL-3.0-or-later
extends RefCounted
## One quote for a full first visit. No second payment for the radio,
## looted items, a slow decoder or a detour. Never charge an actual wallet.
const Rate = preload("rate.gd")
const Haul = Rate.Haul
const Duty = preload("../registry/duty.gd")
# Keep the receiver independent of the promised amount. Loading it here
# would introduce a dependency cycle via Siskin and DriftOrders.
const TRANSFER := [180, 375, 600]
const TUNING := 20
const EVA_MPS := 6.0
const PER_SECOND := {"recorder":1.8, "power":3.5, "assay":4.5, "rescue":5.0}


# The three linked recorder replies are the investigation proved by
# PilotDeeds. Leave ordinary investigations and station salvage unchanged.
const STUDY_V1 := 1
const STUDY_RATE_V1 := 4.5


static func _echo(order: Dictionary) -> bool:
	return order.get("family") == "recorder" and order.get("slot", 0) < 0 and order.steps.size() == 3


static func qualified(w, order: Dictionary) -> bool:
	if not _echo(order) or not Duty.allows(w, "commission"):
		return false
	return Duty.current(w).can_lead("research", "anomaly_verified")


# Resolve both editions from the signed incident, even after a promotion.
static func study(order: Dictionary, edition: Variant, revision := Rate.REVISION) -> Dictionary:
	if not _echo(order) or not Haul.Fund.whole(edition, STUDY_V1, STUDY_V1):
		return {}
	var result := order.duplicate()
	result.study_v = STUDY_V1
	result.fee = quote(result, revision).fee
	return result


static func local(order: Dictionary) -> int:
	return 27 + ceili(order.distance / 2000.0) + order.seats * 5 + order.steps.size() * 5


static func density(order: Dictionary) -> int:
	var weight := local(order)
	return 2 if weight >= 57 else 1 if weight >= 51 else 0


static func outside(order: Dictionary) -> float:
	return Rate.outside(order)


static func quote(order: Dictionary, revision := Rate.REVISION) -> Dictionary:
	if revision == Rate.REVISION:
		# Unlike an unordered station assay, a decoded trace must be
		# identified, interpreted and sampled in signal order.
		var research: bool = order.family == "assay" or (order.get("study_v") == STUDY_V1 and _echo(order))
		var plan := Rate.estimate(order, research)
		var reception: int = TRANSFER[density(order)] + TUNING
		# The filters can run unattended. Ordinary salvage only hires the
		# operator to acquire the signal. Labs also commission analysis of
		# the entire trace. Neither pays more for drifting off frequency.
		var decoding := Haul.Work.ordinary(reception, 2) if research else Haul.Work.ordinary(TUNING)
		plan.seconds += reception
		plan.decode = reception
		plan.work += decoding
		plan.fee = Haul.Work.settle(plan.work + plan.risk + plan.fuel)
		return plan
	return _v2_quote(order)


static func _v2_quote(order: Dictionary) -> Dictionary:
	var flight := 2.0 * Haul.CruiseLaw.seconds(order.distance)
	var burn := flight * Haul.CruiseLaw.FULL
	var fuel := Haul.Bill.fuel_price(0.0, burn)
	var risk := 2 * Haul.danger(Haul.R.CONTACTS[order.port].sector)
	var kit: Array = Rate.V2_WORK[order.family]
	var field: int = 40 + ceili(outside(order) / EVA_MPS) + int(kit[1]) * order.steps.size()
	var decode: int = TRANSFER[density(order)] + TUNING
	var seconds: int = decode + ceili(flight) + 2 * Haul.BERTH_SECONDS + field
	var gear := int(kit[0]) + 550 * int(order.seats)
	var report: bool = order.get("study_v") == STUDY_V1 and _echo(order)
	var rate := STUDY_RATE_V1 if report else float(PER_SECOND[order.family])
	var fee := 25 * ceili((rate * seconds + fuel + gear + risk) / 25.0)
	if report or order.family == "assay": fee = clampi(fee, 3000, 8000)
	if order.family == "rescue": fee = clampi(fee, 5000, 15000)
	return {"fee":fee, "fuel":fuel, "burn":burn, "seconds":seconds, "flight":ceili(flight),
			"field":field, "decode":decode}
