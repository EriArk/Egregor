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

# A map pin has no custody or payment. An empty socket blocks accepting,
# never viewing the supplier. Both activation and drawing use this test.
static func needs_hold(row: Dictionary) -> bool:
	if row.get("mark_only",false):
		return false
	if row.get("operation","") in ["load","reserve"] or row.get("freight_op","") in ["load","reserve"]:
		return true
	if row.get("freight_op")=="accept" and row.get("station_pickup",{}).get("kind") in ["transship","tanker"]:
		return true
	return row.get("id")=="native-freight" and row.has("shipment") and row.shipment.stage in [0,1]

static func inspect_order(pc, row: Dictionary) -> void:
	var lot: Dictionary = row.shipment
	var w = pc.ship.flight.avionics.world
	var can_book := remote(w)
	row.mark_only = not can_book
	pc.action.text = t("Sign for pickup") if can_book else t("Mark supplier")
	if can_book:
		const Place = preload("../school_map/words.gd")
		var name: String = pc.ship.flight.avionics.CATALOG[lot.source].name
		if lot.source in Place.R.nearshore.berths and name == Place.R.CONTACTS[lot.source].name:
			name = Place.port_name(lot.source)
		pc.description.text = t("The buyer holds the lot for you. Collect at %s and return here.") % name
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
