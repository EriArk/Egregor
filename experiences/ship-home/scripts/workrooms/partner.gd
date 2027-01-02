# SPDX-License-Identifier: GPL-3.0-or-later
extends "../artel.gd"
## The wharf's own workshop. A visiting captain may work a shift here
## without founding a company, taking ownership of a ship or hiring staff.
## Only the current workroom has an open till. An idle one pays that float
## back to its port before another address is selected.
const Artel = preload("../artel.gd")
const KEY := "return-flight/other-work"
const FLOAT := 24
const CARRY := "work-carry"
const CREW := "work-pilot"
const BACK := "work-undo"
const LAND := "work-unload"
const SEND := "work-send"
const LOAD := "work-load"
const LEAVE := "work-leave"
const OPS := [CARRY, CREW, BACK, LAND, SEND, LOAD, LEAVE]
const VESSEL := Fleet.HOME
const PHASE := {"pickup":"Loading", "outbound":"Delivering", "unload":"Returning cargo",
	"cancel":"Recalled", "return":"Returning empty"}
var dirty := false
var retry_at := 0


func restore(value: Dictionary) -> void:
	super.restore(value)
	dirty = false
	retry_at = 0
	if book.is_empty(): return
	for row: Dictionary in book.clients.values():
		for key in row:
			if row[key] is float: row[key] = int(row[key])


static func _opening(site: int) -> Dictionary:
	return {"home":site, "mark":0, "cash":FLOAT, "limit":FLOAT,
		"hand":true, "pilot":true, "shifts":0, "runs":0, "sold":0,
		"order":{}, "flight":{}, "journal":[], "clients":{}}


static func resident(site: int, job: String) -> Dictionary:
	var index := (site * 3 + (3 if job == "pilot" else 2)) % NAMES.size()
	return {"name": NAMES[index], "portrait": PORTRAITS[index % PORTRAITS.size()]}


func business_name() -> String:
	return R.CONTACTS[book.home].name


func person(job: String) -> Dictionary:
	var role := resident(book.home, job)
	role.experience = book.runs if job == "pilot" else book.shifts
	return role


func between_orders() -> bool:
	return book.get("order", {}).is_empty() and book.get("flight", {}).is_empty()


func active(site: int) -> bool:
	return book.get("home", -1) == site


func orders(w, site: int) -> Array[Dictionary]:
	var lots: Array[Dictionary] = []
	if not between_orders() or not office(w, site): return lots
	# Quoting is read-only even if the next offer is for another island.
	if not active(site) and w.new_work_budget(site) < FLOAT: return lots
	var preview := Artel.new()
	preview.book = book if active(site) else _opening(site)
	for dest: int in w.PORTS:
		var q := preview.quote(w, dest)
		if not q.is_empty(): lots.append(q)
	lots.sort_custom(func(a, b): return a.pay > b.pay if a.pay != b.pay else a.dest < b.dest)
	return lots


# A lead, not a reservation. Only direct the captain to a real funded
# shift where the local operator can actually take the crates.
func nearby(w, site: int) -> Dictionary:
	var lead := {}
	var best := INF
	for port: int in w.districts:
		if port == site or R.CONTACTS[port].sector != R.CONTACTS[site].sector: continue
		var distance: float = w.distance_between(site, port)
		if distance >= best or (active(port) and book.cash < SHIFT): continue
		for lot in orders(w, port):
			if not w.authority.covers(required(lot)) or schedule(w, port, lot, true).reason != "": continue
			lead = {"dest":port, "reward":packing_fee(lot)}
			best = distance
			break
	return lead


static func packing_fee(order: Dictionary) -> int:
	return SHIFT + int(order.get("income", {}).get("pack", 0))


static func delivery_fee(w, site: int, order: Dictionary) -> int:
	return w.freight_quote(order.units, w.distance_between(site, order.dest)) + int(order.get("income", {}).get("own", 0))


static func required(job: Dictionary) -> int:
	return job.income.pack + Income.reserve(job.income, false)


static func empty_locker(w) -> bool:
	return w.cargo_contract().is_empty() and not w.company.aboard() and not w.trade_office.aboard() \
		and not (w.expedition.get("carrier") == "private" and w.expedition.get("phase") != "done")


# This operator refuels at its own pier. The player's ships still have
# to be parked at a real shipyard to be dispatched by their own firm.
func schedule(w, site: int, lot: Dictionary, start: bool) -> Dictionary:
	var preview := Artel.new()
	preview.book = book if active(site) else _opening(site)
	var craft := {"yard":site, "hull":VESSEL}
	var bid := preview._plan(w, craft, lot.dest, 0 if start else int(lot.spent), SHIFT if start else 0)
	var spent: int = SHIFT if start else lot.spent
	if bid.reason == "" and bid.cost + spent >= lot.pay: bid.reason = "margin"
	return bid


func terms_for(w, op: String, site: int, dest: int) -> Dictionary:
	if op not in OPS or not w.pending_debit.is_empty(): return {}
	var head := {"op":op,"site":site,"dest":dest,"home":book.get("home",-1),
		"sold":book.get("sold",0),"cash":book.get("cash",0),"shifts":book.get("shifts",0)}
	if op in [CARRY, CREW]:
		var match_lot: Dictionary = {}
		for item: Dictionary in orders(w, site):
			if item.dest == dest:
				match_lot = item
				break
		if match_lot.is_empty() or (active(site) and book.cash < SHIFT): return {}
		if not w.authority.covers(required(match_lot)): return {}
		head.lot = match_lot
		head.packing = packing_fee(match_lot)
		if op == CARRY:
			if not w.devices.online() or not empty_locker(w): return {}
			head.delivery = delivery_fee(w, site, match_lot)
		else:
			head.bid = schedule(w, site, match_lot, true)
			if head.bid.reason != "": return {}
		return head
	if book.is_empty() or book.order.get("dest") != dest: return {}
	var o: Dictionary = book.order
	head.lot = o.duplicate(true)
	if op == BACK:
		if book.flight.get("phase") not in ["pickup", "outbound"]: return {}
		head.trip = book.flight.duplicate()
		return head
	if not book.flight.is_empty(): return {}
	if op == LAND:
		if not aboard() or site != dest: return {}
		head.delivery = delivery_fee(w, book.home, o)
		return head
	if not active(site): return {}
	if op == LEAVE:
		if not aboard(): return {}
		return head
	if o.stage != "ready": return {}
	if op == LOAD:
		if not w.devices.online() or not empty_locker(w): return {}
		head.delivery = delivery_fee(w, book.home, o)
	elif op == SEND:
		head.bid = schedule(w, site, o, false)
		if head.bid.reason != "": return {}
	else:
		return {}
	return head


func _visit(w, site: int) -> void:
	if active(site): return
	var clients: Dictionary = book.get("clients", {})
	if not book.is_empty(): w.ports[str(book.home)].credits += book.cash
	w.ports[str(site)].credits -= FLOAT
	book = _opening(site)
	book.clients = clients
	var former: Dictionary = clients.get(str(site), {})
	book.shifts = former.get("shifts", 0)
	book.runs = former.get("runs", 0)
	book.sold = former.get("sold", 0)


func _pack_at_counter(w, site: int, job: Dictionary) -> bool:
	# Settle the wage and protect a possible delivery before moving the float.
	if w.workshop != self or not w.authority.spend(required(job)): return false
	_visit(w, site)
	if not _pack(w, site, job, false): return false
	var o: Dictionary = book.order
	o.spent = SHIFT
	o.expenses.packing = SHIFT
	book.shifts += 1
	book.cash -= SHIFT
	w.captain_credits += packing_fee(o)
	if not book.clients.has(str(site)):
		book.clients[str(site)] = {"met":w.now, "first":-1, "last":-1, "dest":-1, "units":0,
			"shifts":0, "runs":0, "sold":0, "signed":0}
	book.clients[str(site)].shifts = book.shifts
	return true


func apply(w, site: int, approval: Dictionary) -> bool:
	if approval.is_empty() or approval != terms_for(w, approval.get("op",""), site, approval.get("dest",-1)): return false
	var op: String = approval.op
	if op in [CARRY, CREW] and not _pack_at_counter(w, site, approval.lot): return false
	match op:
		CARRY, LOAD, LEAVE: return carry(w, site)
		CREW, SEND:
			_launch(w, approval.bid)
			return true
		BACK: return recall(w)
		LAND: return deliver(w, site)
	return false


func settle(w, delegated: bool) -> void:
	var home: int = book.home
	# Only the domestic freight is taken from the resident operator.
	# The protected balance is released by Artel.settle at this same handover.
	var pay: int = 0 if delegated else w.freight_quote(book.order.units, w.distance_between(home, book.order.dest))
	super.settle(w, delegated)
	var r: Dictionary = book.receipt
	if pay:
		book.cash -= pay
		w.captain_credits += pay
		r.expenses.delivery = pay
		r.spent += pay
	var client: Dictionary = book.clients[str(home)]
	if client.first < 0: client.first = w.now
	client.last = w.now
	client.signed += 1
	client.runs = book.runs
	client.sold = book.sold
	client.dest = r.dest
	client.units = r.units
	dirty = true


func tick(w) -> void:
	if book.is_empty() or book.flight.is_empty(): return
	var step: String = book.flight.phase
	super.tick(w)
	if step != book.flight.get("phase",""): dirty = true


func holding_slot() -> int:
	return 42


func track(w, sector: int) -> Dictionary:
	var route := super.track(w, sector)
	if not route.is_empty():
		route.name = person("pilot").name + " · " + R.CONTACTS[book.home].name
		route.origin = book.flight.origin
		route.status = PHASE[book.flight.phase]
	return route


# A customer can still remember the skipper years after that till closed.
# Persist one bounded card per actual port, independent of the message log.
static func valid_clients(b: Dictionary, now: int, ports: Dictionary, districts: Dictionary) -> bool:
	if b.is_empty(): return true
	if b.has("agreement") or b.mark != 0 or not b.hand or not b.pilot or b.limit != FLOAT: return false
	if not b.get("clients") is Dictionary or b.clients.size() > districts.size(): return false
	if not b.clients.has(str(int(b.home))): return false
	if not b.flight.is_empty() and (b.flight.yard != b.home or b.flight.hull != VESSEL): return false
	if not b.order.is_empty():
		if b.order.stage == "packing" or not b.order.has("expenses") or b.order.expenses.packing != SHIFT: return false
	if b.has("receipt") and b.receipt.expenses.packing != SHIFT: return false
	for key in b.clients:
		if not key is String or not key.is_valid_int() or str(int(key)) != key: return false
		var address := int(key)
		if not districts.has(address) or address == R.BAZAAR_CONTACT or not ports.has(address): return false
		var c: Variant = b.clients[key]
		if not c is Dictionary or c.size() != 9 or not number(c.get("met"), 0, now): return false
		if not number(c.get("shifts"), 1, 2147483647) or not number(c.get("signed"), 0, int(c.shifts)): return false
		if not number(c.get("runs"), 0, int(c.signed)) or not number(c.get("sold"), int(c.signed), 2*int(c.signed)): return false
		if c.signed == 0:
			if c.get("dest") != -1 or c.get("units") != 0 or c.get("first") != -1 or c.get("last") != -1: return false
		else:
			if not number(c.get("dest"), 0, R.CONTACTS.size()-1) or not buyer(ports, address, int(c.dest)): return false
			if not number(c.get("units"), 1, 2) or not number(c.get("first"), int(c.met), now): return false
			if not number(c.get("last"), int(c.first), now): return false
		if address == b.home:
			if c.shifts != b.shifts or c.runs != b.runs or c.sold != b.sold: return false
			if c.signed + int(not b.order.is_empty()) != c.shifts: return false
			if b.has("receipt") and (b.receipt.at != c.last or b.receipt.dest != c.dest or b.receipt.units != c.units): return false
			if b.order.is_empty() and not b.has("receipt"): return false
		elif c.signed != c.shifts: return false
	return true
