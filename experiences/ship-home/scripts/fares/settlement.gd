# SPDX-License-Identifier: GPL-3.0-or-later
extends RefCounted
## The relay crew can leave a working camp without commissioning a port.
## At an existing port the same work supports an actual incoming specialist.
const Duty = preload("res://scripts/registry/duty.gd")
const Lang = preload("../game_language.gd")
const Jobs = preload("../vocations/roles.gd")
const HANDED_OVER := 1
const PLANNED := 2
const SUPPLIED := 3
const OPEN := 4
const RETURNING := 5
const ACTIONS := ["relay_report", "camp_supply", "resettle", "branch", "reverse_line", "branch_trade"]
const SUPPLIES := ["ice", "copper", "weave"]
var records: Dictionary[int, int] = {}


static func t(line: String) -> String:
	return Lang.t(line, "settlement-duty")


static func why(world, action: String) -> String:
	match action:
		"charter", "resettle": return Duty.why(world, "resettlement")
		"connect", "branch", "reverse_line": return Duty.why(world, "outpost")
	return ""


func phase(id: int) -> int:
	return records.get(id, 0)


func filed(id: int) -> bool:
	return phase(id) == HANDED_OVER


func payload() -> Array:
	var out := []
	for id: int in records:
		out.append((id << 3) | records[id])
	return out


func restore(book, sites: Dictionary, guests, raw: Variant) -> bool:
	if not raw is Array or raw.size() > book.LIMIT:
		return false
	var next: Dictionary[int, int] = {}
	for packed in raw:
		if not book.number(packed) or packed < 24 * 8 or packed >= book.LIMIT * 8:
			return false
		var id := int(packed) >> 3
		var stage := int(packed) & 7
		if next.has(id) or stage < HANDED_OVER or stage > RETURNING:
			return false
		if stage == HANDED_OVER:
			if sites.get(id) != 7:
				return false
		elif not book.Yards.valid_site(book, sites, id) or (stage >= OPEN and not guests.records.has(id)):
			return false
		next[id] = stage
	records = next
	return true


static func present(book, ship, id: int) -> bool:
	var v = ship.frontier
	var trip = ship.flight.expedition
	if ship.store.frontier != book or ship.profile == "" or ship.profile != ship.store.owner or ship.paused:
		return false
	if not book.at_site(ship, id) or v.ship != ship or v.nearby() not in ["desk", "town"]:
		return false
	if trip.moving() or not trip.plan or trip.region != trip.plan.id or trip.selected < 0 or trip.selected >= trip.plan.echoes.size():
		return false
	var echo: Dictionary = trip.plan.echoes[trip.selected]
	return id == book.site(trip.region, trip.selected) and echo.kind == "island" and echo.key == v.entry.key


# The quay exchanges the village's output for the specialist's product.
# The superintendent can reverse that flow. Neither direction replaces
# the two original offers, moves a passenger or resets a shipment timer.
func pair(book, entry: Dictionary, id: int) -> Array:
	var goods := [book.goods_for(entry)[1], book.Passengers.exchange(book, entry, id)[1]]
	if phase(id) == RETURNING:
		goods.reverse()
	return goods


static func route_text(book, goods: Array) -> String:
	return book.t(book.Hold.GOODS[goods[0]][0]) + " ×1  →  " + book.t(book.Hold.GOODS[goods[1]][0]) + " ×1"


static func arrival(book, ship, id: int) -> String:
	var guests = book.passengers
	if guests.target == id:
		return guests.direction(ship, id)
	if guests.target >= 0:
		return t("Finish the current passenger trip first.")
	var trip = ship.flight.expedition
	var stops: Array = book.connected(trip.plan, trip.selected)
	if stops.is_empty():
		return book.Passengers.garden("Call a specialist") + "  ·  " + book.t("Village office")
	return t("Meet %s at %s") % [book.Passengers.person(id), book.address(book.site(trip.region, stops[0]))]


static func _pay_block(book, world, fee: int) -> String:
	if world.captain_credits > 2147483647 - fee:
		return t("No room for the payment.")
	if world.available_credits(book.TARIFF) < fee:
		return book.Freight.rate_text("Port short of funds · Retry later (%d cr)") % fee
	return ""


# Display text is never a term of a contract. Compare the actual site,
# role, pending stage, cargo and payment, then use only the fresh copy.
static func matches(current: Dictionary, shown: Dictionary) -> bool:
	if current.is_empty():
		return false
	for key: String in current:
		if key != "settlement_hint" and current[key] != shown.get(key):
			return false
	return true


# No balance, inventory or appointment is reserved by reading the desk.
# The caller compares this detached quote again before touching any goods.
func offer(book, ship, id: int, action: String, good := "") -> Dictionary:
	var v = ship.frontier
	var world = ship.flight.avionics.world
	var state: int = book.state(id)
	var camp := state >= 4 and state <= 7
	var at: String = v.nearby()
	var stage := phase(id)
	if not camp and not book.Yards.valid_site(book, book.sites, id):
		return {}
	if action != "camp_supply" and good != "":
		return {}
	var pay := 0
	var hint := ""
	var reason := why(world, action)
	match action:
		"relay_report":
			if state != 7 or stage != 0 or at != "desk":
				return {}
			var wage: int = Jobs.JOBS.electrician.pay
			hint = _pay_block(book, world, wage)
			if hint == "":
				pay = wage
				hint = t("Hand over the relays and the job’s done. We’ll still take supplies at the camp.")
		"camp_supply", "branch_trade":
			if at != "desk":
				return {}
			if action == "camp_supply":
				if good not in SUPPLIES:
					return {}
				pay = Jobs.JOBS.courier.pay
				hint = t("We’ll take one unit from your hold and pay you on the spot.")
				reason = _pay_block(book, world, pay)
			else:
				if stage < OPEN or not book.passengers.records.has(id):
					return {}
				hint = book.Passengers.caption(book, id)
			var drift = ship.store.drift
			var wait: int = book.waiting(ship, id)
			var item: String = good if action == "camp_supply" else pair(book, v.entry, id)[0]
			if not world.devices.online():
				reason = book.Freight.t("Install the compression module on the lower deck first.")
			elif wait > 0:
				reason = book.t("Next shipment in %d s") % wait
			elif drift.stock.get(item, 0) < 1:
				reason = book.t("Bring 1 %s in the hold") % book.t(book.Hold.GOODS[item][0])
			elif world.now > 2147483647 - book.PERIOD or (drift.deadlines.size() >= 4096 and not drift.deadlines.has(book.key(id))):
				reason = book.t("Hold full")
		"resettle":
			if camp or stage != 0 or at != "town":
				return {}
			hint = t("We’ll handle the paperwork for %s here. Then bring supplies to the quay.") % book.Passengers.person(id)
		"branch":
			if stage not in [PLANNED, SUPPLIED] or at != "desk":
				return {}
			hint = route_text(book, pair(book, v.entry, id))
			if reason == "":
				if stage == PLANNED:
					reason = t("Once reception is arranged, deliver one unit of supplies to the quay.")
				elif not book.passengers.records.has(id):
					reason = arrival(book, ship, id)
		"reverse_line":
			if stage < OPEN or at != "desk" or not book.passengers.records.has(id):
				return {}
			var goods := pair(book, v.entry, id)
			goods.reverse()
			hint = route_text(book, goods)
		_:
			return {}
	return {"owner": ship.profile, "site": id, "at": at, "action": action, "phase": stage, "state": state,
			"good": good, "pay": pay, "funded": reason == "", "settlement_hint": reason if reason != "" else hint}
