# SPDX-License-Identifier: GPL-3.0-or-later
extends RefCounted
## A sealed repeater is part of a works order. It never becomes a tradable
## inventory item or takes the slot of an existing passenger or waybill.
const Rules = preload("../keel_book/rules.gd")
const Duty = preload("../registry/duty.gd")
const VERSION := 1
# Lock the quote to its edition. Later changes to wages in vocations/roles
# must not reprice an installed terminal or invalidate an old campaign.
const FRAME := 460 + 325 + 340 # design engineer, installer, dispatcher
const WIRING := 380 # electrician when the yard supplies the relay
const MASTERY := 5
const YARD := "sky_terminal_yard"
const HOLD := "sky_terminal_hold"
const FIT := "sky_terminal_fit"
const OPEN := "sky_terminal_open"
const FIELDS := ["v", "owner", "rank", "port", "stop", "ordered", "supplied",
		"paid", "balance", "till", "stock", "fitted", "opened"]


# Retrofit an existing building. The quay, flight and public lights are
# already in place. The yard can supply a wired module or fit the pilot's.
static func price(own: bool) -> int:
	return FRAME + (0 if own else WIRING)


static func issue(ship, port: int, stop: int, own: bool) -> Dictionary:
	var store = ship.store
	var world = ship.flight.avionics.world
	var balance: int = world.captain_credits
	var till: int = world.ports[str(store.frontier.TARIFF)].credits
	var stock: int = store.drift.stock.get("relay", 0)
	var charge := price(own)
	return {"v": VERSION, "owner": store.pilot.actor, "rank": Duty.rank(world),
			"port": port, "stop": stop, "ordered": world.now, "supplied": own,
			"paid": charge, "balance": [balance, balance - charge], "till": [till, till + charge],
			"stock": [stock, stock - int(own)], "fitted": [], "opened": []}


static func _transfer(pair: Variant, delta: int) -> bool:
	return pair is Array and pair.size() == 2 and Rules.whole(pair[0]) and Rules.whole(pair[1]) \
			and int(pair[1]) - int(pair[0]) == delta


# Each later handover carries its physical address and world time. The
# original stop need not be the current public route after a diversion.
static func read(book, sites: Dictionary, port: int, raw: Variant) -> Dictionary:
	if not Rules.exact(raw, FIELDS) or not Rules.whole(raw.v, VERSION, VERSION) \
			or not raw.owner is String or raw.owner.is_empty() or Rules.uuid(raw.owner) != raw.owner \
			or not Rules.whole(raw.rank, MASTERY, Duty.Career.Catalog.LETTERS.size() - 1) \
			or not Rules.whole(raw.port, port, port) or not Rules.whole(raw.stop, 24, book.LIMIT - 1) \
			or not book.Berths.allows(book, sites, port, int(raw.stop)) \
			or not Rules.whole(raw.ordered) or not raw.supplied is bool:
		return {}
	var cost := price(raw.supplied)
	if not Rules.whole(raw.paid, cost, cost) or not _transfer(raw.balance, -cost) \
			or not _transfer(raw.till, cost) or not _transfer(raw.stock, -int(raw.supplied)) \
			or not raw.fitted is Array or not raw.opened is Array:
		return {}
	var stop := int(raw.stop)
	var fitted := []
	var opened := []
	if not raw.fitted.is_empty():
		if raw.fitted.size() != 2 or not Rules.whole(raw.fitted[0], stop, stop) \
				or not Rules.whole(raw.fitted[1], int(raw.ordered)):
			return {}
		fitted = [stop, int(raw.fitted[1])]
	if not raw.opened.is_empty():
		if fitted.is_empty() or raw.opened.size() != 2 or not Rules.whole(raw.opened[0], port, port) \
				or not Rules.whole(raw.opened[1], fitted[1]):
			return {}
		opened = [port, int(raw.opened[1])]
	var result := {"v": VERSION, "owner": raw.owner, "rank": int(raw.rank), "port": port,
			"stop": stop, "ordered": int(raw.ordered), "supplied": raw.supplied,
			"paid": cost, "fitted": fitted, "opened": opened}
	for field: String in ["balance", "till", "stock"]:
		result[field] = [int(raw[field][0]), int(raw[field][1])]
	return result


static func last(row: Dictionary) -> int:
	if not row.opened.is_empty():
		return row.opened[1]
	return row.ordered if row.fitted.is_empty() else row.fitted[1]
