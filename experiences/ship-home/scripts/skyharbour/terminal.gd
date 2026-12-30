# SPDX-License-Identifier: GPL-3.0-or-later
extends RefCounted
## One independently funded connection per gallery. The public timetable
## may change during construction, during a landing or after commissioning.
const Slip = preload("terminal_receipt.gd")
const Duty = Slip.Duty
const Identity = preload("../pilot_deeds/identity.gd")
const Lang = preload("../game_language.gd")
const PREFIX := "frontier/terminal/"
const EXPRESS := 120
enum { VACANT, ABOARD, FITTED, RUNNING }
var _orders: Dictionary[int, Dictionary] = {}
var _stops: Dictionary[int, int] = {}
var _writing := false
var _marked := -1
var _prior_pin := -1


static func t(text: String) -> String:
	return Lang.t(text, "station-duty")


static func key(port: int) -> String:
	return PREFIX + str(port)


func receipt(port: int) -> Dictionary:
	return _orders[port].duplicate(true) if _orders.has(port) else {}


func phase(port: int) -> int:
	if not _orders.has(port):
		return VACANT
	if not _orders[port].opened.is_empty():
		return RUNNING
	return ABOARD if _orders[port].fitted.is_empty() else FITTED


func stop(port: int) -> int:
	return _orders[port].stop if _orders.has(port) else -1


func station_for(island: int) -> int:
	return _stops.get(island, -1)


func serving(island: int) -> int:
	var port := station_for(island)
	return port if phase(port) == RUNNING else -1


func goal(port: int) -> int:
	return stop(port) if phase(port) == ABOARD else port


# Called on the detached candidate ledger, before first-shift records
# are checked. A public route alone never implies terminal ownership.
func restore_order(book, sites: Dictionary, port: int, raw: Variant) -> bool:
	var row := Slip.read(book, sites, port, raw)
	if row.is_empty() or _orders.has(port) or _stops.has(row.stop):
		return false
	if not _orders.is_empty() and _orders.values()[0].owner != row.owner:
		return false
	_orders[port] = row
	_stops[row.stop] = port
	return true


# Profile.open has verified the campaign, but the duty slot isn't bound yet
# at cold load. A later demotion cannot undo a paid service or commitment.
func valid_for(pilot, clock: Variant) -> bool:
	if _orders.is_empty():
		return true
	if not pilot or not pilot.course.graduated or pilot.actor != pilot.career.owner \
			or not Slip.Rules.whole(clock):
		return false
	for port: int in _orders:
		var row := _orders[port]
		if row.owner != pilot.actor or Slip.last(row) > clock:
			return false
	return true


static func mandate(world) -> String:
	var reason := Duty.why(world, "station")
	return reason if not reason.is_empty() else Duty.why(world, "infrastructure")


# Keep UI information separate from the terms. An offer is a snapshot of a
# session, a service and a price, never permission to use them.
func offer(ship, port: int, action: String) -> Dictionary:
	var book = ship.store.frontier
	var regular: int = book.berths.line(port)
	var island := regular if phase(port) == VACANT else stop(port)
	var own := action == Slip.HOLD
	var amount := Slip.price(own) if action in [Slip.YARD, Slip.HOLD] else 0
	var terms := {"op": action, "port": port, "stop": island, "regular": regular,
			"charge": amount, "session": Identity.local(ship), "ledger": get_instance_id()}
	terms.funded = reason(ship, terms).is_empty()
	return terms


func reason(ship, terms: Dictionary) -> String:
	var store = ship.store
	var book = store.frontier
	var world = ship.flight.avionics.world
	var error: String = book.t("Check the current assignment")
	var port: int = terms.port
	var action: String = terms.op
	var signing := action in [Slip.YARD, Slip.HOLD]
	if self != book.berths.terminal or _writing or ship.paused or not book.available(ship):
		return error
	if signing:
		var why := mandate(world)
		if not why.is_empty():
			return why
	var pilot = store.pilot
	if not pilot or terms.session.is_empty() or terms.session != Identity.local(ship) \
			or not pilot.course.graduated or Duty.current(world) != pilot.career \
			or world.captain_duty.get_ref() != pilot or not valid_for(pilot, world.now):
		return error
	if terms.regular < 0 or not book.Berths.allows(book, book.sites, port, terms.stop):
		return error
	if signing:
		if phase(port) != VACANT or terms.stop != terms.regular:
			return error
		if not world.pending_debit.is_empty():
			return book.LaunchDesk.t("Finish the bank transfer first.")
		var charge := Slip.price(action == Slip.HOLD)
		var office: Dictionary = world.ports.get(str(book.TARIFF), {})
		if not Slip.Rules.whole(office.get("credits"), 0, Slip.Rules.LIMIT - charge) \
				or not Slip.Rules.whole(world.captain_credits) \
				or not Slip.Rules.whole(store.drift.stock.get("relay", 0)):
			return error
		if world.captain_credits < charge:
			return book.LaunchDesk.t("You need %d cr more") % (charge - world.captain_credits)
		if action == Slip.HOLD and not world.devices.online():
			return book.Freight.t("Install the compression module on the lower deck first.")
		if action == Slip.HOLD and store.drift.stock.get("relay", 0) < 1:
			return t("No relay in the hold. Bring one along or let the yard supply it.")
		return ""
	if action == Slip.FIT and phase(port) == ABOARD or action == Slip.OPEN and phase(port) == FITTED:
		return ""
	return error


static func _present(ship, terms: Dictionary) -> bool:
	var v = ship.frontier
	var trip = ship.flight.expedition
	var ashore: bool = terms.op == Slip.FIT
	var address: int = terms.stop if ashore else terms.port
	var slot := address % 6
	if not v.active or not v.visiting or v.ship != ship or v.id != address \
			or v.contact.is_empty() or v.nearby() != v.contact or trip.moving() or not trip.plan \
			or trip.region != floori(address / 6.0) or trip.plan.id != trip.region \
			or trip.selected != slot or slot < 0 or slot >= trip.plan.echoes.size():
		return false
	var entry: Dictionary = trip.plan.echoes[slot]
	if entry.key != v.entry.key or entry.kind != v.entry.kind:
		return false
	if ashore:
		return entry.kind == "island" and v.contact in ["desk", "town"] and not v.harbour.inside() \
				and ship.store.frontier.serviced(trip.plan, slot)
	var counter := "sky_map" if terms.op == Slip.OPEN else "sky_officer"
	return entry.kind == "station" and v.harbour.inside() and v.contact == counter


func change(ship, shown: Dictionary) -> String:
	var book = ship.store.frontier
	var v = ship.frontier
	var error: String = book.t("Check the current assignment")
	if shown.get("op") not in [Slip.YARD, Slip.HOLD, Slip.FIT, Slip.OPEN] \
			or not shown.get("port") is int or self != book.berths.terminal \
			or not v.confirm or v.menu.size() != 2 or not v.menu[1] is Array or v.menu[1].size() != 3 \
			or v.menu[1][0] != shown.op or not is_same(v.menu[1][2], shown):
		return error
	var terms := offer(ship, shown.port, shown.op)
	var why := reason(ship, terms)
	if not why.is_empty():
		return why
	if terms != shown or not _present(ship, terms):
		return error
	var port: int = terms.port
	var world = ship.flight.avionics.world
	var next := receipt(port)
	if terms.op in [Slip.YARD, Slip.HOLD]:
		# Check both live rights at the payment boundary, including a role
		# change while the confirmation sheet was open.
		if not Duty.allows(world, "station") or not Duty.allows(world, "infrastructure"):
			return error
		next = Slip.issue(ship, port, terms.stop, terms.op == Slip.HOLD)
	elif terms.op == Slip.FIT:
		next.fitted = [terms.stop, world.now]
	else:
		next.opened = [port, world.now]
	if Slip.read(book, book.sites, port, next).is_empty():
		return error
	return _commit(ship, next)


func _commit(ship, next: Dictionary) -> String:
	var store = ship.store
	var book = store.frontier
	var world = ship.flight.avionics.world
	var port: int = next.port
	var signing := not _orders.has(port)
	var before := receipt(port)
	var cache := [store.tracked_job, store.region_state, store.systems, store.suit,
			store.meadows, store.territories, store.drift.deadlines.duplicate()]
	var stock: Dictionary = store.drift.stock
	_writing = true
	if signing:
		world.captain_credits = next.balance[1]
		world.ports[str(book.TARIFF)].credits = next.till[1]
		if next.supplied:
			if next.stock[1] > 0:
				stock.relay = next.stock[1]
			else:
				stock.erase("relay")
		_stops[next.stop] = port
	_orders[port] = next
	if phase(port) == RUNNING:
		if store.tracked_job == key(port):
			store.tracked_job = ""
	elif signing and store.tracked_job.is_empty():
		store.tracked_job = key(port)
	if store.save(ship.rows):
		if not signing:
			arrived(book, ship.frontier.id)
		_writing = false
		return ""
	if signing:
		world.captain_credits = next.balance[0]
		world.ports[str(book.TARIFF)].credits = next.till[0]
		if next.supplied:
			stock.relay = next.stock[0]
		_stops.erase(next.stop)
		_orders.erase(port)
	else:
		_orders[port] = before
	store.tracked_job = cache[0]
	store.region_state = cache[1]
	store.systems = cache[2]
	store.suit = cache[3]
	store.meadows = cache[4]
	store.territories = cache[5]
	store.drift.deadlines = cache[6]
	_writing = false
	return book.t("Save failed. Nothing changed.")


func mark(ship, port: int) -> bool:
	var book = ship.store.frontier
	if self != book.berths.terminal or not _orders.has(port) or not book.available(ship) \
			or not valid_for(ship.store.pilot, ship.flight.avionics.world.now):
		return false
	# A settled island has no survey pin. Like a workshop order, this sets
	# only the next Atlas focus. The tracked assignment survives a reload.
	_marked = goal(port)
	_prior_pin = book.pin
	book.focus = _marked
	book.freight.follow = false
	book.yards.follow = -1
	book.passengers.follow = -1
	book.water.follow = -1
	var v = ship.frontier
	if v.active and v.id == port and book.focus == port:
		v.harbour.guide(v)
	return true


func arrived(book, id: int) -> void:
	if _marked == id:
		# The local tram can arrive without opening the Atlas first.
		if book.focus == id:
			book.focus = -1
		_marked = -1


# SectorChart consumes focus on opening the region. Remember the exact
# address for its signal picker until landing or a different manual mark.
func bearing(book, region: int, echoes: Array[Dictionary]) -> int:
	if _marked < 0:
		return -1
	if book.focus not in [-1, _marked] or book.pin != _prior_pin or book.freight.follow \
			or book.yards.follow >= 0 or book.passengers.follow >= 0 or book.water.follow >= 0:
		_marked = -1
		return -1
	var slot := _marked % 6
	if floori(_marked / 6.0) != region or slot >= echoes.size():
		return -1
	# A connected colony may occupy slot A in a formerly quiet region.
	var kind := "station" if _orders.has(_marked) else "island"
	return slot if echoes[slot].kind == kind else -1


func active_keys(keys: Dictionary) -> void:
	for port: int in _orders:
		if phase(port) != RUNNING:
			keys[key(port)] = true


func card(book, port: int, archive: bool) -> Dictionary:
	var state := phase(port)
	if state == VACANT or archive != (state == RUNNING):
		return {}
	var row := _orders[port]
	var origin: String = book.address(port)
	var end: String = book.address(row.stop)
	var paid: String = book.t("%d cr") % row.paid
	var cost := t("My relay") if row.supplied else t("Yard relay")
	var install := t("Fit the relay at %s") % end
	var start := t("Start service at the relief map · %s") % origin
	var steps := [[cost + "  ·  " + paid, true], [install, state >= FITTED], [start, archive]]
	var tip := install if state == ABOARD else start
	if archive:
		tip = end + "  ·  " + book.berths.frequency(row.stop)
	return {"key": key(port), "terminal": port, "frontier": goal(port),
			"title": t("My terminal") + "  ·  " + origin, "tip": tip, "steps": steps,
			"art": "receiver", "goal": -1, "pay": 0, "drop": "", "locked": "",
			"origin": origin, "endpoint": end}


func lookup(book, ship, tag: String, archive: bool) -> Dictionary:
	if self != book.berths.terminal or ship.crew.bridge.guest or ship.flight.remote_helm:
		return {}
	var port := int(tag.trim_prefix(PREFIX))
	return card(book, port, archive) if tag == key(port) else {}


func pages(book, out: Array, archive: bool, compact: bool) -> void:
	for port: int in _orders:
		if archive == (phase(port) == RUNNING):
			out.append({"key": key(port), "field_card": goal(port)} if compact else card(book, port, archive))
