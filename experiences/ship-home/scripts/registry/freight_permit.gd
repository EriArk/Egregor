# SPDX-License-Identifier: GPL-3.0-or-later
extends RefCounted
## At the supplier the pallet can go straight into the hold. A buyer's
## mandate (or booking by radio) ties up their stock until pickup.
const Duty = preload("duty.gd")

static func remote(world) -> bool:
	return Duty.allows(world, "commercial_freight")

static func why(world) -> String:
	return Duty.why(world, "commercial_freight")

static func t(phrase: String) -> String:
	return Duty.Lang.t(phrase, "forwarding")

static func from_buyer(lot: Dictionary, at: int) -> bool:
	return lot.get("stage") == 0 and at >= 0 and lot.get("dest") == at and lot.get("source") != at

static func available(world, source: int, at: int) -> bool:
	return (source >= 0 and at == source) or remote(world)

# The substitute is just a map action, never a hidden reservation. Reject
# a stale press if custody changed while the pilot was reading the offer.
static func inspect_order(pc, row: Dictionary) -> void:
	var lot: Dictionary = row.shipment
	var w = pc.ship.flight.avionics.world
	var can_book := remote(w)
	row.mark_only = not can_book
	pc.action.text = t("Sign for pickup") if can_book else t("Mark supplier")
	if can_book:
		pc.description.text = t("The buyer holds the lot for you. Collect at %s and return here.") % pc.ship.flight.avionics.CATALOG[lot.source].name
	else:
		pc.description.text = t("Advance booking · %s. Load directly at the supplier if the lot is still there.") % why(w)
	pc.figures.text = "%s   ·   +%d %s" % [t("Buyer’s contract"),lot.fee,t("cr")]

static func route(pc, lot: Dictionary) -> void:
	var a = pc.ship.flight.avionics
	if not from_buyer(lot,pc.freight_port()) or not lot.source is int or lot.source < 0 or lot.source >= a.CATALOG.size():
		pc.refresh()
		return
	a.navigate_to(lot.source)
	pc.notice.text = a.reply
