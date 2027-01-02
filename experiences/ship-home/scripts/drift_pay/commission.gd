# SPDX-License-Identifier: GPL-3.0-or-later
extends RefCounted
## This is the same persistent orbital escrow as before. The authority's
## contribution leaves its free balance at booking, not at handover.
const Rate = preload("rate.gd")
const OreWords = preload("ore_words.gd")
const Language = preload("../game_language.gd")


static func t(source: String) -> String:
	return Language.t(source, "drift-pay")


# Keep the station's historical commission unless it has a surplus to
# cover the entire job. Public dispatch can cover even a depleted office.
# Leave the next shift and all current obligations covered.
static func terms(w, order: Dictionary, local: int) -> Dictionary:
	if not w.ports.has(str(order.port)):
		return {}
	var free: int = w.new_work_budget(order.port)
	var fee: int = order.fee
	if order.family == "mining":
		# The yard buys the requested material. Dispatch hires the trip,
		# in the same escrow, so a loading mission never pays twice.
		if local <= 0 or local > fee or free < local or not w.authority.covers(fee - local):
			return {}
		return {"v": Rate.REVISION, "fee": fee, "station": local}
	var station := local if free >= local else 0
	if free >= fee + w.STATION_FLOAT or (free >= fee and not w.authority.covers(fee - station)):
		station = fee
	if fee > station and not w.authority.covers(fee - station):
		return {}
	return {"v": Rate.REVISION, "fee": fee, "station": station}


static func valid(row: Variant, order: Dictionary, local: int) -> bool:
	return row is Dictionary and row.size() == 3 and Rate.has_escrow(row.get("v")) \
			and row.get("fee") == order.fee and Rate.Haul.Fund.whole(row.get("station"), 0, order.fee) \
			and int(row.station) in [0, local, order.fee] \
			and (order.family != "mining" or (local > 0 and row.station == local))


static func normalize(row: Dictionary) -> Dictionary:
	return {"v": int(row.v), "fee": int(row.fee), "station": int(row.station)}


static func take(w, site: int, signed: Dictionary) -> bool:
	var support := int(signed.fee) - int(signed.station)
	if support > 0 and not w.authority.spend(support):
		return false
	w.ports[str(site)].credits -= signed.station
	return true


static func refund(w, site: int, signed: Dictionary) -> void:
	var support := int(signed.fee) - int(signed.station)
	# If other receipts have already replenished the fund to its ceiling,
	# the issuing office retains the excess. No money disappears or leaves
	# the region, and no part of a cancellation reaches the pilot.
	var returned: int = w.authority.recycle(support) if support > 0 else 0
	w.ports[str(site)].credits += signed.fee - returned


# The existing board owns buttons, selection, title and amount.
static func goal(order: Dictionary) -> String:
	var port: String = Rate.Haul.R.CONTACTS[order.port].name
	match order.family:
		"mining":
			return OreWords.goal(order)
		"rescue":
			return t("Reach the escape pod. Bring the survivors back to %s. Seats needed · %d") % [port, order.seats]
		"recorder":
			return t("Download the flight log and bring it back to %s.") % port
		"power":
			return t("Repair both faults and return to %s.") % port
		"assay":
			if Rate.Haul.R.CONTACTS[order.port].kind == "island":
				return t("We’re testing a hull alloy. Collect fresh samples from %d marked rocks and bring them back to the yard.") % order.steps.size()
			return t("Collect a sample from each marked rock (%d) and return to %s.") % [order.steps.size(), port]
	return ""


static func watch_block(h) -> String:
	var deeds = h.flight.get("deeds")
	var echoes = h.get("echoes")
	if (deeds and deeds.watch.job != "") or (echoes and echoes.get("watch") and echoes.watch.active()):
		return t("Finish your watch first.")
	return ""
