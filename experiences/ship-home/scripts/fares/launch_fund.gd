# SPDX-License-Identifier: GPL-3.0-or-later
extends "launch_cash.gd"
## One launch cooperative per personal world. The region counts cash + held.
## The captain's log carries the matching contract, stamps and closing receipt.
## Only the caller's synchronous home write may publish a transition.
const Fares = preload("frontier_fares.gd")
const Duty = preload("res://scripts/registry/duty.gd")
const ESCORT := "escort"
const PERSONAL := "personal"
const CHARTER := "charter"
const REQUESTED := "requested"
const LOADED := "loaded"
const REDEEMED := "redeemed"
const OWN_FUEL := "own_fuel"

var _owner := ""
var _book_id := 0
var _world_id := 0
var _saving := false
# A candidate replaces whole rows, so a failed write can restore the previous
# state by reference. marks[site] = [operator payment (-1 if unused), signed
# settlement (null until landfall), serial]. Zero denotes voluntary service.
var _state := {}


static func _site(book, id: Variant) -> bool:
	return _number(id, book.LIMIT - 1) and book.recognizes(int(id), false)


static func _journal(state: Dictionary) -> Dictionary:
	var rows := []
	var ids: Array = state.marks.keys()
	ids.sort()
	for id: int in ids:
		var mark: Array = state.marks[id]
		rows.append([id, mark[0], mark[1], mark[2]])
	return {"serial": state.serial, "active": state.active.duplicate(true),
			"last": state.last.duplicate(true), "marks": rows}


static func _account(owner: String, state: Dictionary) -> Dictionary:
	var data := {"version": VERSION, "opening": CAPITAL, "serial": state.serial,
			"at": state.at, "cash": state.cash, "held": state.held}
	# Detect mixed saves including a different valid slip with the same total.
	# This is an offline consistency check, not proof for a shared economy.
	data.seal = JSON.stringify([owner, data, _journal(state)]).sha256_text()
	return data


func account() -> Dictionary:
	return {} if _state.is_empty() else _account(_owner, _state)


func payload() -> Dictionary:
	return {} if _state.is_empty() else _journal(_state)


func active() -> Dictionary:
	return {} if _state.is_empty() else _state.active.duplicate(true)


func last() -> Dictionary:
	return {} if _state.is_empty() else _state.last.duplicate(true)


func _bind(owner: String, book, world, state: Dictionary) -> bool:
	if not _state.is_empty() or state.is_empty() or owner.is_empty() or world.has_meta(BINDING):
		return false
	if book.launches != null:
		return false
	_owner = owner
	_book_id = book.get_instance_id()
	_world_id = world.get_instance_id()
	_state = state
	# One runtime reference per Director. No global registry or strong back edge.
	world.set_meta(BINDING, self)
	book.launches = self
	return true


# Invoke exclusively in the new-home branch. Never use as a read fallback.
func start(owner: String, book, world) -> bool:
	if book == null or world == null or world.now != 0 or not book.empty():
		return false
	if book.order != -1 or book.towing or book.passage or not world.launch_account().is_empty():
		return false
	return _bind(owner, book, world, {"serial": 0, "at": 0, "cash": CAPITAL, "held": 0,
			"active": {}, "last": {}, "marks": {}})


# Only for an already validated pre-fund home. Existing colonies count as
# inherited works (serial zero, no flight history, no balance changes).
# Carry an outstanding unpaid escort and its actual ticket with it. No
# retroactive charges or pilot pay. A v11 world can never enter this path.
func inherit_v10(owner: String, book, world) -> bool:
	if book == null or world == null or not world.launch_account().is_empty():
		return false
	var state := {"serial": 0, "at": 0, "cash": CAPITAL, "held": 0,
			"active": {}, "last": {}, "marks": {}}
	for id: int in book.sites:
		if book.state(id) >= 4:
			state.marks[id] = [-1, null, 0]
	if book.order >= 0:
		state.serial = 1
		state.at = world.now
		var phase := REQUESTED
		if book.towing:
			phase = LOADED if book.passage else REDEEMED
		state.active = {"site": book.order, "serial": 1, "accepted": world.now,
				"mode": PERSONAL, "phase": phase, "slip": [], "shares": _shares({}, PERSONAL, false)}
		if phase == REDEEMED:
			state.marks[book.order] = [0, null, 1]
	var decoded := _decode(owner, book, world.now, _account(owner, state), _journal(state))
	return _bind(owner, book, world, decoded)


# q.pay includes the launch and stevedores. The cooperative provides both.
# A retry after a stamp uses the pilot's own fuel. No second ticket or refund.
static func _shares(q: Dictionary, mode: String, own: bool) -> Dictionary:
	if mode == CHARTER:
		return {"in_kind": 0, "captain": 0, "ticket": 0, "reserve": 0,
				"charge": q.total, "own_fuel": false}
	if mode == PERSONAL:
		return {"in_kind": 0, "captain": 0, "ticket": 0, "reserve": 0,
				"charge": 0, "own_fuel": own}
	var p: Dictionary = q.parts
	# The co-op loads the launch. For a new tow the pilot brings the
	# carrier, takes the launch at a station and delivers it to camp.
	# A used pass changes who buys fuel, never the agreed pilot fee.
	var commissioned: bool = q.version == Fares.COMMISSION
	var services: int = p.loading if commissioned else p.mobilisation + p.loading
	var pilot: int = q.net if commissioned else p.time + p.shortage + p.complexity + p.risk
	var fare: int = 0 if own else q.prepaid
	return {"in_kind": services, "captain": pilot, "ticket": fare,
			"reserve": pilot + fare, "charge": 0, "own_fuel": own}


static func _rate(book, id: int, mode: String, slip: Variant) -> Dictionary:
	# No approved hazard premium or cargo appraisal on these assignments.
	var q := Fares.read(book, id, mode, slip)
	if q.is_empty() or q.goods_value != null or q.route.receiver != id:
		return {}
	if q.route.passengers != 3 or q.route.sku != "equipment" or q.route.jumps != 1:
		return {}
	if mode == ESCORT and (q.prepaid != q.parts.fuel or q.prepaid <= 0):
		return {}
	return q


# A detached offer. The caller must supply the current landing, not a site
# copied from the confirmation button. A charter may coexist with an order
# for another island, exactly as in FrontierLog.change.
func quote(owner: String, book, a, id: Variant, mode: String) -> Dictionary:
	if not _current(owner, book, a) or not _site(book, id) or book.state(int(id)) != 3:
		return {}
	if mode not in [ESCORT, PERSONAL, CHARTER] or _state.serial >= LIMIT:
		return {}
	if book.order == id or (mode != CHARTER and book.order >= 0):
		return {}
	var q := {} if mode == PERSONAL else Fares.quote(book, a, int(id), mode)
	if mode != PERSONAL and q.is_empty():
		return {}
	var past: Array = _state.marks.get(int(id), [])
	if not past.is_empty() and past[1] != null:
		return {}
	var own := not past.is_empty() and mode != CHARTER
	var shares := _shares(q, mode, own)
	var w = a.world
	var why := ""
	var shortfall := 0
	if mode == ESCORT:
		shortfall = maxi(0, shares.reserve - _state.cash)
		if shortfall > 0:
			why = "fund"
		elif not _number(w.captain_credits, LIMIT - shares.captain):
			why = "captain_limit"
		elif not own and not _number(w.ports.get(str(book.TARIFF), {}).get("credits"), LIMIT - shares.ticket):
			why = "operator_limit"
	elif mode == CHARTER:
		shortfall = maxi(0, shares.charge - w.captain_credits)
		if not w.pending_debit.is_empty():
			why = "pending_debit"
		elif shortfall > 0:
			why = "credits"
		elif shares.charge > LIMIT - _state.cash - _state.held:
			why = "fund_limit"
	return {"owner": owner, "serial": _state.serial + 1, "site": int(id), "mode": mode,
			"rate": q, "shares": shares, "funded": why.is_empty(), "reason": why, "shortfall": shortfall}


static func _matches(book, state: Dictionary) -> bool:
	var row: Dictionary = state.active
	if row.is_empty():
		return book.order == -1 and not book.towing and not book.passage and state.held == 0
	if book.order != row.site or book.state(row.site) != 3:
		return false
	return book.towing == (row.phase != REQUESTED) and book.passage == (row.phase == LOADED)


func _current(owner: String, book, a) -> bool:
	if _saving or _state.is_empty() or owner != _owner or book == null or a == null or a.world == null:
		return false
	if book.get_instance_id() != _book_id or a.world.get_instance_id() != _world_id or book.launches != self:
		return false
	if not a.world.has_meta(BINDING) or a.world.get_meta(BINDING) != self:
		return false
	return _number(a.world.now) and a.world.now >= _state.at and _number(a.world.captain_credits) and _matches(book, _state)


func _pilot(ship) -> bool:
	var book = ship.store.frontier
	return ship.profile == ship.store.owner and _current(ship.profile, book, ship.flight.avionics) and book.available(ship)


static func _desk(ship, id: int, kind: String) -> bool:
	var v = ship.frontier
	var trip = ship.flight.expedition
	if ship.paused or not v.active or not v.visiting or v.id != id or v.entry.kind != kind or v.nearby() != "desk":
		return false
	if v.ship != ship or trip.moving() or not trip.plan or trip.plan.id != trip.region:
		return false
	if trip.selected < 0 or trip.selected >= trip.plan.echoes.size():
		return false
	var echo: Dictionary = trip.plan.echoes[trip.selected]
	return id == ship.store.frontier.site(trip.region, trip.selected) and echo.kind == kind and v.entry.key == echo.key


static func _station(ship) -> bool:
	return ship.store.frontier.port(ship) or _desk(ship, ship.frontier.id, "station")


# Compare the entire display again, including its owner, number and mode.
# Fares.agree checks the gross budget, pilot headroom for the entire fee
# and port headroom for a charter. The launch belongs to the cooperative.
# The real reserve includes only the agreed carrier and operator shares.
func _confirm(ship, id: Variant, mode: String, shown: Dictionary) -> Dictionary:
	if not _pilot(ship) or not _site(ship.store.frontier, id) or not _desk(ship, int(id), "island"):
		return {}
	var book = ship.store.frontier
	var a = ship.flight.avionics
	# Only a new charter commissions the move. Keep the agreed escort,
	# including its funded passage, independent of later changes of duty.
	if mode == CHARTER and not Duty.allows(a.world, "resettlement"):
		return {}
	var current := quote(ship.profile, book, a, id, mode)
	if current.is_empty() or not current.funded or shown != current:
		return {}
	var slip := []
	if mode != PERSONAL:
		slip = current.rate.inputs + [current.rate.total]
		if _rate(book, int(id), mode, slip) != current.rate:
			return {}
	return {"site": int(id), "serial": current.serial, "accepted": a.world.now,
			"mode": mode, "phase": CHARTER if mode == CHARTER else REQUESTED,
			"slip": slip, "shares": current.shares}


func request(ship, id: Variant, mode: String, shown: Dictionary) -> bool:
	if mode not in [ESCORT, PERSONAL]:
		return false
	var row := _confirm(ship, id, mode, shown)
	if row.is_empty():
		return false
	var next := _state.duplicate()
	next.serial = row.serial
	next.active = row
	next.held = row.shares.reserve
	next.cash -= next.held
	return _commit(ship, next)


func charter(ship, id: Variant, shown: Dictionary) -> bool:
	var row := _confirm(ship, id, CHARTER, shown)
	if row.is_empty():
		return false
	var next := _state.duplicate()
	next.serial = row.serial
	next.cash += row.shares.charge
	_close(next, row, CHARTER, 0, ship.flight.avionics.world.now)
	return _commit(ship, next, row.site, -row.shares.charge)


func _order(ship, id: Variant, serial: Variant) -> bool:
	if not _pilot(ship) or _state.active.is_empty() or not _number(serial) or not _site(ship.store.frontier, id):
		return false
	return id == _state.active.site and serial == _state.active.serial


func collect(ship, id: Variant, serial: Variant) -> bool:
	if not _order(ship, id, serial) or _state.active.phase != REQUESTED or not _station(ship):
		return false
	var next := _state.duplicate()
	next.active = _state.active.duplicate()
	next.active.phase = OWN_FUEL if next.active.shares.own_fuel else LOADED
	return _commit(ship, next)


# Called instead of clearing book.passage in AtlasExpedition.departure.
# Only the active launch ticket gets here, never a yard or passenger stamp.
func redeem(ship, region: Variant, serial: Variant) -> bool:
	var book = ship.store.frontier
	if not _order(ship, book.order, serial) or _state.active.phase != LOADED or not _number(region):
		return false
	var trip = ship.flight.expedition
	if trip.target != region or trip.region == region or trip.reversing or not book.crew_pass(int(region)):
		return false
	var row: Dictionary = _state.active
	var fare: int = row.shares.ticket
	if _state.marks.has(row.site) or _state.held != row.shares.captain + fare:
		return false
	var next := _state.duplicate()
	next.active = row.duplicate()
	next.active.phase = REDEEMED
	next.marks = _state.marks.duplicate()
	next.marks[row.site] = [fare, null, row.serial]
	next.held -= fare
	return _commit(ship, next, -1, 0, fare, true)


# FrontierLog.approach_paid must use this predicate for the launch branch.
# On a retry, towing without a live ticket is not proof of a paid approach.
func approach_paid(id: int) -> bool:
	return not _state.is_empty() and not _state.active.is_empty() and _state.active.site == id and _state.active.phase == REDEEMED


func land(ship, id: Variant, serial: Variant) -> bool:
	if not _order(ship, id, serial) or not _desk(ship, int(id), "island"):
		return false
	var row: Dictionary = _state.active
	if row.phase not in [REDEEMED, OWN_FUEL] or _state.held != row.shares.captain:
		return false
	var next := _state.duplicate()
	next.active = {}
	next.held = 0
	_close(next, row, "land", 0, ship.flight.avionics.world.now)
	return _commit(ship, next, row.site, row.shares.captain)


func cancel(ship, id: Variant, serial: Variant) -> bool:
	if not _order(ship, id, serial) or (ship.store.frontier.towing and not _station(ship)):
		return false
	var next := _state.duplicate()
	next.active = {}
	next.cash += next.held
	next.held = 0
	_close(next, _state.active, "cancel", _state.held, ship.flight.avionics.world.now)
	return _commit(ship, next)


static func _close(next: Dictionary, row: Dictionary, outcome: String, refund: int, at: int) -> void:
	next.last = {"order": row, "outcome": outcome, "refund": refund, "at": at}
	if outcome == "cancel":
		return
	var stamp: int = next.marks.get(row.site, [-1])[0]
	next.marks = next.marks.duplicate()
	next.marks[row.site] = [stamp, row.shares.charge - row.shares.captain, row.serial]


# Apply the candidate once, inside the caller's existing home transaction.
# saved state is sampled after saving.emit, so those snapshots need undo too.
func _commit(ship, next: Dictionary, landed := -1, pilot := 0, operator_pay := 0, jump := false) -> bool:
	var store = ship.store
	var book = store.frontier
	var a = ship.flight.avionics
	var w = a.world
	var depot: Dictionary = w.ports.get(str(book.TARIFF), {})
	if not _number(w.captain_credits + pilot) or not _number(next.held) or not _number(next.cash, LIMIT - next.held):
		return false
	if operator_pay > 0 and not _number(depot.get("credits"), LIMIT - operator_pay):
		return false
	if next.cash + next.held + pilot + operator_pay != _state.cash + _state.held:
		return false
	if jump and not a.save_campaign.is_valid():
		return false
	var old := _state
	var deed = preload("../pilot_deeds/deeds.gd").watch(ship,"launch")
	var saved := [book.order, book.towing, book.passage, book.pin, w.captain_credits,
			depot.get("credits"), store.region_state, store.systems, store.tracked_job]
	_saving = true
	next.at = w.now
	_state = next
	var row: Dictionary = next.active
	book.order = row.get("site", -1)
	book.towing = not row.is_empty() and row.phase != REQUESTED
	book.passage = book.towing and row.phase == LOADED
	if book.towing and not saved[1]:
		book.pin = book.order
	if landed >= 0:
		book.sites[landed] = 4
	w.captain_credits += pilot
	if operator_pay > 0:
		depot.credits += operator_pay
	var ok: bool = a.save_campaign.call() if jump else deed.save()
	if not ok:
		_state = old
		book.order = saved[0]
		book.towing = saved[1]
		book.passage = saved[2]
		book.pin = saved[3]
		if landed >= 0:
			book.sites[landed] = 3
		w.captain_credits = saved[4]
		if operator_pay > 0:
			depot.credits = saved[5]
		store.region_state = saved[6]
		store.systems = saved[7]
		store.tracked_job = saved[8]
	_saving = false
	return ok


# Validate compact, permanent per-site results without rebuilding thousands
# of route plans. Only the active contract and last close need v1 replay.
static func _read_marks(book, state: Dictionary, rows: Variant) -> bool:
	if not rows is Array or rows.size() > book.sites.size():
		return false
	var prior := -1
	var balance := CAPITAL
	var used := {}
	for entry in rows:
		if not entry is Array or entry.size() != 4 or not _site(book, entry[0]) or entry[0] <= prior:
			return false
		var id := int(entry[0])
		if not _number(entry[3], state.serial) or used.has(int(entry[3])):
			return false
		var serial := int(entry[3])
		if serial == 0:
			if not (entry[1] is int or entry[1] is float) or entry[1] != -1 or entry[2] != null or book.state(id) < 4:
				return false
			state.marks[id] = [-1, null, 0]
			prior = id
			continue
		used[serial] = true
		# One ticket costs at most one full v1 tank. A bare charter has none.
		if not _number(entry[1], 400) and not ((entry[1] is int or entry[1] is float) and entry[1] == -1):
			return false
		var fare := int(entry[1])
		var delta: Variant = entry[2]
		if delta == null:
			if fare < 0 or book.state(id) != 3:
				return false
		else:
			if not (delta is int or delta is float) or not (delta >= -LIMIT and delta <= LIMIT):
				return false
			if delta != int(delta) or book.state(id) not in [4, 5, 6, 7, 8]:
				return false
			delta = int(delta)
			if (delta <= 0 and fare < 0) or (delta > 0 and delta < Fares.RATES.launch):
				return false
			balance += delta
		balance -= maxi(0, fare)
		state.marks[id] = [fare, delta, serial]
		prior = id
	for id in book.sites:
		if book.state(id) >= 4 and not state.marks.has(id):
			return false
	return balance == state.cash + state.held


static func _read_order(book, state: Dictionary, raw: Variant) -> Dictionary:
	if not raw is Dictionary or raw.size() != 7 or not _site(book, raw.get("site")):
		return {}
	if not _number(raw.get("serial"), state.serial) or raw.serial < 1 or not _number(raw.get("accepted"), state.at):
		return {}
	if not raw.get("mode") is String or raw.mode not in [ESCORT, PERSONAL, CHARTER]:
		return {}
	if not raw.get("phase") is String or not raw.get("slip") is Array or not raw.get("shares") is Dictionary:
		return {}
	if not raw.shares.get("own_fuel") is bool:
		return {}
	var own: bool = raw.shares.own_fuel
	if raw.mode == CHARTER:
		if own or raw.phase != CHARTER:
			return {}
	elif raw.phase not in ([REQUESTED, OWN_FUEL] if own else [REQUESTED, LOADED, REDEEMED]):
		return {}
	var id := int(raw.site)
	var q := {}
	var slip := []
	if raw.mode == PERSONAL:
		if not raw.slip.is_empty():
			return {}
	else:
		q = _rate(book, id, raw.mode, raw.slip)
		if q.is_empty():
			return {}
		slip = q.inputs + [q.total]
	var shares := _shares(q, raw.mode, own)
	if raw.shares.size() != shares.size():
		return {}
	for key in ["in_kind", "captain", "ticket", "reserve", "charge"]:
		if not _number(raw.shares.get(key)) or raw.shares[key] != shares[key]:
			return {}
	return {"site": id, "serial": int(raw.serial), "accepted": int(raw.accepted),
			"mode": raw.mode, "phase": raw.phase, "slip": slip, "shares": shares}


static func _due(row: Dictionary) -> int:
	return row.shares.captain if row.phase == REDEEMED else row.shares.reserve


static func _read_active(book, state: Dictionary, data: Dictionary) -> bool:
	if not data.is_empty():
		var row := _read_order(book, state, data)
		if row.is_empty() or row.mode == CHARTER or _due(row) != state.held:
			return false
		var mark: Array = state.marks.get(row.site, [])
		if row.shares.own_fuel:
			if mark.is_empty() or mark[2] >= row.serial:
				return false
		elif row.phase == REDEEMED:
			if mark != [row.shares.ticket, null, row.serial]:
				return false
		elif not mark.is_empty():
			return false
		state.active = row
	return _matches(book, state)


static func _read_last(book, state: Dictionary, data: Dictionary) -> bool:
	if data.is_empty():
		if state.serial != int(not state.active.is_empty()):
			return false
		# v10 could already have many paid camps. They carry no escrow and
		# no serial. Before the first close, the only new stamp possible is
		# the redeemed ticket on this one active assignment.
		for id: int in state.marks:
			if state.marks[id][2] == 0:
				continue
			if state.active.get("site") != id or state.active.get("phase") != REDEEMED:
				return false
		return true
	if data.size() != 4 or not _number(data.get("at"), state.at) or not _number(data.get("refund")):
		return false
	var row := _read_order(book, state, data.get("order"))
	if row.is_empty() or row.accepted > data.at or not data.get("outcome") is String:
		return false
	var active_row: Dictionary = state.active
	if not active_row.is_empty():
		if active_row.serial == row.serial:
			return false
		if row.serial < active_row.serial and data.at > active_row.accepted:
			return false
		if row.serial > active_row.serial and (row.mode != CHARTER or row.accepted < active_row.accepted):
			return false
	var mark: Array = state.marks.get(row.site, [])
	if data.outcome == "cancel":
		if row.mode == CHARTER or data.refund != _due(row) or book.state(row.site) != 3:
			return false
		if row.phase == REDEEMED and mark != [row.shares.ticket, null, row.serial]:
			return false
		if row.shares.own_fuel and (mark.is_empty() or mark[2] >= row.serial):
			return false
		if row.phase != REDEEMED and not row.shares.own_fuel and not mark.is_empty() and mark[2] <= row.serial:
			return false
	else:
		if data.refund != 0 or mark.is_empty() or mark[2] != row.serial:
			return false
		if data.outcome == CHARTER:
			if row.mode != CHARTER or mark[1] != row.shares.charge:
				return false
		elif data.outcome == "land":
			if row.phase not in [REDEEMED, OWN_FUEL] or mark[1] != -row.shares.captain:
				return false
			if row.phase == REDEEMED and mark[0] != row.shares.ticket:
				return false
		else:
			return false
	state.last = {"order": row, "outcome": data.outcome, "refund": int(data.refund), "at": int(data.at)}
	return true


# Call with a candidate FrontierLog *after* Log.read, never the previous
# pilot's live log. Reject both an orphan reservation and a missing journal.
static func _decode(owner: String, book, now: Variant, account_data: Variant, data: Variant) -> Dictionary:
	if book == null or owner.is_empty() or money(account_data, now) < 0:
		return {}
	if not data is Dictionary or data.size() != 4 or not _number(data.get("serial")) or data.serial != account_data.serial:
		return {}
	if not data.get("active") is Dictionary or not data.get("last") is Dictionary:
		return {}
	var state := {"serial": int(data.serial), "at": int(account_data.at), "cash": int(account_data.cash),
			"held": int(account_data.held), "active": {}, "last": {}, "marks": {}}
	if not _read_marks(book, state, data.get("marks")) or not _read_active(book, state, data.active):
		return {}
	if not _read_last(book, state, data.last):
		return {}
	var latest: int = maxi(state.active.get("serial", 0), state.last.get("order", {}).get("serial", 0))
	for id: int in state.marks:
		var number: int = state.marks[id][2]
		if state.active.get("serial") == number and state.active.site != id:
			return {}
		latest = maxi(latest, number)
	if latest != state.serial or _account(owner, state).seal != account_data.seal:
		return {}
	return state


static func valid_region(owner: String, book, region: Variant, data: Variant) -> bool:
	if not region is Dictionary:
		return false
	return not _decode(owner, book, region.get("now"), region.get("launch_fund"), data).is_empty()


func restore(owner: String, book, world, account_data: Variant, data: Variant) -> bool:
	if world == null or not _state.is_empty() or not account_data is Dictionary:
		return false
	if account_data != world.launch_account():
		return false
	return _bind(owner, book, world, _decode(owner, book, world.now, account_data, data))
