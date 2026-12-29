# SPDX-License-Identifier: GPL-3.0-or-later
extends RefCounted
## Owned by RegionDirector. The Atlas workshop and exchange are desks,
## never the storage backing a regional shipment.
const Records = preload("records.gd")
const Net = Records.Net
const Duty = preload("../registry/duty.gd")
const Words = preload("../game_language.gd")
const SIGN := "sign"
const SEND := "send"
const CANCEL := "cancel"
const CLOSE := "close"
var _serial := 0
var _owner := ""
var _order := {}
var _last := {}
var _writing := false


static func t(key: String) -> String:
	return Words.t(key,"strategic-line")


static func valid(region: Dictionary, districts: Dictionary) -> bool:
	return Records.valid(region,districts)


static func linked(region: Dictionary, book, actor: String) -> bool:
	return Records.linked(region,book,actor)


func restore(region: Dictionary, districts: Dictionary) -> bool:
	if _writing or not valid(region,districts):
		return false
	var data: Dictionary = region.get("strategic",{})
	_serial = int(data.get("serial",0))
	_owner = data.get("owner","")
	_order = Records.decode(data.get("order",{}))
	_last = Records.decode(data.get("last",{}))
	return true


func snapshot() -> Dictionary:
	if _serial == 0:
		return {}
	return {"owner":_owner,"serial":_serial,"order":_order,"last":_last}.duplicate(true)


static func office(shop: int) -> int:
	return shop-shop%6


# Rank is required when taking responsibility, not when honouring or
# relinquishing an existing undertaking. Always require its live owner.
func refusal(w, opening: bool) -> String:
	if opening:
		var why := Duty.why(w,"strategic_contract")
		if not why.is_empty():
			return why
		why = Duty.why(w,"large_operation")
		if not why.is_empty():
			return why
	var pilot = Duty.current(w)
	if not pilot or Duty.rank(w) < 0 or (_owner != "" and pilot.owner != _owner):
		return t("Only the captain who signed can continue.")
	return ""


func _present(ship, w, desk: String, id: int) -> bool:
	var store = ship.store
	var book = store.frontier
	var pilot = store.pilot
	var v = ship.frontier
	if _writing or w.get("strategic") != self or not pilot or not store.writable or ship.paused \
			or ship.profile == "" or store.owner != ship.profile or pilot.profile != ship.profile \
			or not book.available(ship) or not w.captain_duty is WeakRef or w.captain_duty.get_ref() != pilot \
			or pilot.world != w \
			or not v.active or not v.visiting or v.ship != ship or v.id != id or v.contact != desk or v.nearby() != desk:
		return false
	var trip = ship.flight.expedition
	if not trip.plan or trip.moving() or trip.region != trip.plan.id or trip.selected < 0 \
			or trip.selected >= trip.plan.echoes.size() or id != book.site(trip.region,trip.selected):
		return false
	var echo: Dictionary = trip.plan.echoes[trip.selected]
	if echo.key != v.entry.get("key") or echo.kind != v.entry.get("kind"):
		return false
	if desk == "worker":
		return echo.kind == "island" and v.shop != null and Records.workshop(book,id)
	return desk == "exchange" and echo.kind == "station" and v.trade_counter(desk)


# A quote is detached. It names the exact live session, branch, districts
# and lots shown at confirmation. A change in promises invalidates it.
func quote(ship, op: String, path: Array, priority := Net.BOTH) -> Dictionary:
	var w = ship.flight.avionics.world
	var bad := {"error":t("Reopen the order at the right counter.")}
	var reason := refusal(w,op == SIGN)
	if not reason.is_empty():
		return {"error":reason}
	var v = ship.frontier
	var shop: int = v.id if op == SIGN else _order.get("shop",-1)
	if not Records.workshop(ship.store.frontier,shop):
		return bad
	var exchange: bool = op == SEND or (op == CANCEL and v.id == office(shop))
	if not _present(ship,w,"exchange" if exchange else "worker",office(shop) if exchange else shop):
		return bad
	if path.size() != 3 or not path[0] is int or not path[1] is int or not path[2] is int:
		return bad
	if not Net.fits(w.districts,path) or priority < Net.BOTH or priority > 1:
		return bad
	if op != SEND and priority != Net.BOTH:
		return bad
	if op != SIGN and (_order.is_empty() or path != _order.path):
		return bad
	var result := {"op":op,"path":path.duplicate(),"priority":priority,"serial":_serial,"shop":shop,
			"actor":ship.store.pilot.actor,"pilot":ship.store.pilot.get_instance_id(),
			"world":w.get_instance_id(),"desk":v.id}
	match op:
		SIGN:
			if not _order.is_empty() or _serial == Records.MAX:
				return bad
		SEND,CANCEL:
			if _order.has("sent"):
				return bad
		CLOSE:
			if not Net.complete(w.districts,_order):
				return bad
			result.receipt = _order.loads.duplicate(true)
		_:
			return bad
	if op in [SIGN,SEND]:
		if not Net.available(w,path,priority):
			return {"error":t("Output committed. Pick another plan or withdraw.")}
		result.lots = []
		for leg in 2:
			var site: int = path[leg]
			var good: int = w.districts[site].output
			var stock: int = w.ports[str(site)].stock[good]
			var left := stock-Net.batch(w.districts,path,priority,leg)
			result.lots.append({"source":site,"dest":path[leg+1],"good":good,"stock":stock,
					"after":left,"held":w.reserved_exports(site,good),"entries":[]})
	return result


func command(ship, shown: Dictionary) -> String:
	var stale := t("Terms changed. Review the new order.")
	if not shown.get("op") is String or not shown.get("path") is Array or not shown.get("priority") is int:
		return stale
	var current := quote(ship,shown.op,shown.path,shown.priority)
	if current.has("error"):
		return current.error
	if current != shown:
		return stale
	var store = ship.store
	var w = ship.flight.avionics.world
	var prior := [_serial,_owner,_order,_last]
	var cache := [store.region_state,store.systems,store.suit,store.meadows,store.territories]
	_writing = true
	match current.op:
		SIGN:
			_serial += 1
			_owner = current.actor
			_order = {"serial":_serial,"at":w.now,"shop":current.shop,"path":current.path}
		CANCEL:
			_order = {}
		SEND:
			# One commit seals both lots. Only outputs of ordinary districts
			# can be sources. SupplyTrace owns their inputs exclusively.
			_order = _order.merged({"sent":w.now,"priority":current.priority,"loads":current.lots})
			for lot: Dictionary in current.lots:
				w.ports[str(lot.source)].stock[lot.good] = lot.after
		CLOSE:
			_last = _order.merged({"closed":w.now})
			_order = {}
	# Validate our own journal before the shared store snapshots the world.
	if valid({"now":w.now,"strategic":snapshot()},w.districts) and store.save(ship.rows):
		_writing = false
		return ""
	if current.op == SEND:
		for lot: Dictionary in current.lots:
			w.ports[str(lot.source)].stock[lot.good] = lot.stock
	_serial = prior[0]
	_owner = prior[1]
	_order = prior[2]
	_last = prior[3]
	store.region_state = cache[0]
	store.systems = cache[1]
	store.suit = cache[2]
	store.meadows = cache[3]
	store.territories = cache[4]
	_writing = false
	return store.frontier.t("Save failed. Nothing changed.")


# Called directly after the director's normal Life.shift, in the same
# iteration and before post_jobs. No visit, input, live rank or UI clock.
func after_shift(w, site: int, before: int) -> void:
	if _writing or not _order.has("sent") or w.get("strategic") != self:
		return
	var path: Array = _order.path
	var i := 0 if path[1] == site else (1 if path[2] == site else -1)
	if i < 0 or w.now%int(w.districts[site].period) != 0 or w.now < Net.arrival(path,i,_order.sent):
		return
	var lot: Dictionary = _order.loads[i]
	if not lot.entries.is_empty() and lot.entries.back()[0] >= w.now:
		return
	var left := Net.debited(lot)-Net.received(lot)
	if left <= 0:
		return
	var need: int = w.districts[site].need
	var stock: Array = w.ports[str(site)].stock
	var prior: int = stock[need]
	var used := maxi(0,before-prior)
	var gap: int = w.supply_gap(site,need)
	var room: int = w.stock_room(site,need)
	var held: int = w.reserved_exports(site,need)
	var shortage := Net.missing(w.districts[site],prior,held,gap)
	var units := Net.release(left,room,used,shortage)
	if units > 0:
		stock[need] = prior+units
		lot.entries.append([w.now,prior,prior+units,used,gap,room,held])
