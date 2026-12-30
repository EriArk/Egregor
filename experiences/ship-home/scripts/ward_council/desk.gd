# SPDX-License-Identifier: GPL-3.0-or-later
extends "board.gd"
## Visit-owned navigation. The normal shop spread, pointer and Back remain
## the only controls. No saved focus or reference back to a retired shore.
const Crossing = preload("crossing.gd")
const Street = preload("street.gd")
const GUIDE := "ward_walk"
var walk: Crossing
var street: Street
var _stack := []
var _stamp := []
var _error := ""
var _failed: Array = []
var _reading_at := -1
var _readings := {}


func rows(v, out: Array, where: String) -> void:
	if where not in ["town", "desk"] or v.entry.kind != "island" or not v.shore.town:
		return
	var row := entry(v)
	if not row.is_empty():
		out.append(row)


func dismiss() -> void:
	_stack.clear()
	_readings.clear()
	_stamp = []
	_error = ""
	_failed = []


func drop() -> void:
	dismiss()
	walk = null
	if is_instance_valid(street):
		street.hide()
		street.queue_free()
	street = null


func attach(v) -> void:
	drop()
	var council: Ledger = v.ship.store.frontier.council
	council.arrived(v.ship.store.frontier, v.id)
	if not v.shore.town or not council.visible_to(v.ship) or not v.ship.store.frontier.available(v.ship):
		return
	var leg := Crossing.new()
	if leg.begin(v):
		walk = leg
	if not walk and not council.records.has(v.id):
		return
	street = Street.new()
	v.shore.town.people.add_child(street)
	street.mount(v, walk)


func tick(v, dt: float, at: Vector3) -> void:
	if not street or not v.visiting or v.shop or v.garden.room or v.waterfront.on_deck():
		return
	if walk and walk.observe(v):
		street.refresh()
		if v.guide == GUIDE:
			v.ship.sound.cue("relay", -10.0, 0.9 + 0.1 * walk.passed)
			if walk.done():
				v.notify(destination(v.ship.store.frontier, v.ship.store.frontier.council.pending))
	street.update(v, dt, at)


func guide(v, tracked: String) -> String:
	var book = v.ship.store.frontier
	var council: Ledger = book.council
	var next := council.guide(v.id, tracked)
	if next.is_empty() or not council.visible_to(v.ship):
		return ""
	if walk:
		return GUIDE
	if Watch.goal(council.pending) != v.id and book.towing:
		return "ship"
	return next


func tip(row: Array) -> String:
	return _error if not _error.is_empty() and is_same(row, _failed) else row[3]


# Demand includes an island survey. Reuse the same second's readings
# across redraws and choices until the player leaves this counter.
func reading(v, preview := -1) -> Dictionary:
	var flight = v.ship.flight
	var clock: int = flight.avionics.world.now
	if _reading_at != clock:
		_readings.clear()
		_reading_at = clock
	if not _readings.has(preview):
		_readings[preview] = Watch.forecast(v.ship.store.frontier, flight.expedition.plan, v.id, clock, preview)
	return _readings[preview]


func _push(v, choices: Array, reviewing := false) -> void:
	var first: int = v.panel.sheet.first if v.panel.get("sheet") else 0
	_stack.append([v.menu, v.cursor, first])
	var leave := ["close", v.t("Back")]
	if reviewing:
		choices.push_front(leave)
	else:
		choices.append(leave)
	v.open_menu(choices, v.contact, false)
	v.confirm = reviewing
	v.panel.reset()


func back(v) -> bool:
	if _stack.is_empty():
		return false
	var parent: Array = _stack.pop_back()
	v.open_menu(parent[0], v.contact, false)
	v.cursor = parent[1]
	v.panel.reset()
	if v.panel.get("sheet"):
		v.panel.arrange()
		v.panel.sheet.first = clampi(parent[2], 0, v.panel.sheet.limit())
	if _stack.is_empty():
		dismiss()
	return true


func _reject(v, row: Array, reason: String) -> void:
	_error = reason
	_failed = row
	if v.confirm:
		v.cursor = 0
	v.ship.sound.cue("warn", -12.0)
	v.panel.reset()


func _review(v, row: Array, order: Dictionary, option: int, cancel := false) -> void:
	var terms := Orders.intent(v, order.job, order.peer, option, cancel)
	if terms.is_empty() or terms.order != order:
		var hint: String = v.t("Check the current assignment")
		if not cancel and not Watch.accepts(order, option):
			hint = t("Try again.") + " " + clue(order)
		_reject(v, row, hint)
		return
	var label: String = row[1] if cancel else action(order, option)
	var help: String = row[3] if cancel else t(TASKS[order.job])
	_push(v, [["ward_apply", label, terms, help]], true)


func choose(v, row: Array) -> void:
	var stamp := Orders.session(v)
	if row[0] == "ward_open":
		_stamp = row[2].session
	if stamp.is_empty() or stamp != _stamp or v.contact not in ["desk", "town"] or v.nearby() != v.contact:
		v.close_menu()
		v.notify(v.t("Check the current assignment"))
		return
	_error = ""
	_failed = []
	var data: Dictionary = row[2]
	if not data.get("funded", true):
		_reject(v, row, row[3])
		return
	match row[0]:
		"ward_open":
			_push(v, start(v))
		"ward_group":
			_push(v, jobs(v, data.job))
		"ward_pair":
			var other := pairs(v, data.job)
			if not other.is_empty():
				_push(v, other)
		"ward_job":
			if Watch.choices(data.offer) > 1:
				_push(v, actions(data.offer))
			else:
				_review(v, row, data.offer, 0)
		"ward_step":
			_review(v, row, data.offer, data.option)
		"ward_cancel":
			_review(v, row, data, -1, true)
		"ward_apply":
			_apply(v, row)
		"ward_find":
			v.close_menu()
			var council: Ledger = v.ship.store.frontier.council
			v.guide = "desk" if council.pending.is_empty() else guide(v, council.key())
			if data.get("tram", false):
				v.guide = "town"
			elif v.guide.is_empty():
				v.guide = "ship"
			v.notify(row[3])
		"ward_tram":
			var target := Watch.goal(v.ship.store.frontier.council.pending)
			_stack.append([v.menu, v.cursor, 0])
			v.Lines.destinations(v)
			var seat: int = v.menu.find_custom(func(item): return item[0] == "ride" and item[2] == target % 6)
			v.cursor = maxi(0, seat)
		"ward_done":
			v.ship.sound.cue("clear", -12.0)


func _apply(v, row: Array) -> void:
	var terms: Dictionary = row[2]
	var track_id := Watch.track(terms.order.job)
	var pilot = v.ship.store.pilot
	var score: int = pilot.career.score(track_id)
	var error := Orders.change(v, terms)
	if not error.is_empty():
		_reject(v, row, error)
		return
	v.close_menu()
	attach(v)
	var book = v.ship.store.frontier
	var council: Ledger = book.council
	if terms.cancel:
		v.guide = ""
		v.freight_direction()
		v.notify(t("Assignment returned."))
	elif not council.pending.is_empty():
		v.guide = guide(v, council.key())
		v.notify(destination(book, council.pending) + " · " + (book.t("Orbital tram")
				if Watch.goal(council.pending) != v.id else t("Pass both bridge markers in order. Watch for the lights to turn green.")))
	else:
		v.guide = ""
		v.freight_direction()
		var result := forecast_text(reading(v).escorts)
		var total: int = pilot.career.score(track_id)
		if total > score:
			result += " · " + Career.career_name(track_id) + " +%d" % (total - score)
		if Career.Catalog.level(total) > Career.Catalog.level(score):
			result += " · " + t("New choice at Threshold")
		v.notify(result)
	v.ship.sound.cue("clear", -8.0)
