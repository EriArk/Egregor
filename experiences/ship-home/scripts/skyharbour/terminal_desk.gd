# SPDX-License-Identifier: GPL-3.0-or-later
extends RefCounted
## Existing gallery, village counter, touch targets and confirmation sheet.
## No flight controls, guide or message from the public ferry are consumed.
const Terminal = preload("terminal.gd")
const Slip = Terminal.Slip
const VIEW := "sky_terminal_view"
const BACK := "sky_terminal_back"


static func t(text: String) -> String:
	return Terminal.t(text)


static func entry(v, h, rows: Array) -> void:
	var berths = h.book(v)
	if berths.line(v.id) < 0:
		return
	var label := t("Commission a terminal · A") if berths.terminal.phase(v.id) == Terminal.VACANT else t("My terminal")
	rows.append([VIEW, label, v.id])


static func _order(v, port: int, action: String, label: String) -> Array:
	var desk: Terminal = v.ship.store.frontier.berths.terminal
	var terms := desk.offer(v.ship, port, action)
	if terms.charge > 0:
		label += "  ·  " + v.Log.t("%d cr") % terms.charge
	return [action, label, terms]


static func island(v, rows: Array, where: String) -> void:
	if where not in ["desk", "town"] or v.entry.kind != "island":
		return
	var desk: Terminal = v.ship.store.frontier.berths.terminal
	var port := desk.station_for(v.id)
	if port >= 0 and desk.phase(port) == Terminal.ABOARD:
		rows.append(_order(v, port, Slip.FIT, t("Install the shore relay")))


static func _sheet(v, h) -> void:
	var desk: Terminal = h.book(v).terminal
	var rows := []
	match desk.phase(v.id):
		Terminal.VACANT:
			if v.contact == "sky_officer":
				rows.append(_order(v, v.id, Slip.YARD, t("Order with yard relay")))
				rows.append(_order(v, v.id, Slip.HOLD, t("Use 1 relay from hold")))
			else:
				rows.append(["sky_show", h.label("sky_officer"), v.id, "sky_officer"])
		Terminal.ABOARD:
			rows.append(["sky_show", h.label("sky_door"), v.id, "sky_door"])
		Terminal.FITTED:
			if v.contact == "sky_map":
				rows.append(_order(v, v.id, Slip.OPEN, t("Dispatch the first run")))
			else:
				rows.append(["sky_show", h.label("sky_map"), v.id, "sky_map"])
	rows.append([BACK, h.t("Back to the watch"), v.id])
	h.Desk.menu(v, rows, v.contact)
	h.room.focus(v, "chart")


static func visible(v) -> bool:
	if v.menu.size() < 2:
		return false
	return v.menu.back()[0] in [Slip.YARD, Slip.HOLD, Slip.OPEN] if v.confirm else v.menu[-2][0] == BACK


static func destination(v) -> int:
	var row: Array = v.menu.back() if v.confirm else v.menu[0]
	if row[0] in [Slip.YARD, Slip.HOLD, Slip.OPEN]:
		return row[2].stop
	var berths = v.ship.store.frontier.berths
	var island: int = berths.terminal.stop(v.id)
	return island if island >= 0 else berths.line(v.id)


static func result(v, port: int) -> String:
	var berths = v.ship.store.frontier.berths
	var desk: Terminal = berths.terminal
	var stop := desk.stop(port)
	match desk.phase(port):
		Terminal.ABOARD:
			return t("Fit the relay at %s") % v.Log.address(stop)
		Terminal.FITTED:
			return t("Start service at the relief map · %s") % v.Log.address(port)
		Terminal.RUNNING:
			return v.Log.address(stop) + "  ·  " + berths.frequency(stop)
	return ""


static func hint(v, h, row: Array) -> String:
	var desk: Terminal = h.book(v).terminal
	if row[0] == VIEW:
		if desk.phase(v.id) != Terminal.VACANT:
			return result(v, v.id)
		var why := Terminal.mandate(v.ship.flight.avionics.world)
		if not why.is_empty():
			return why + "  ·  " + t("The public ferry is open to all.")
		return t("Give this village a line of its own in case the public ferry changes course.")
	if row[0] == BACK:
		return h.Desk.line(v, h)
	var terms: Dictionary = row[2]
	var reason := desk.reason(v.ship, terms)
	if not reason.is_empty():
		return reason
	match row[0]:
		Slip.FIT:
			return t("Take the signed plan back to %s. You’ve paid for both ends.") % v.Log.address(terms.port)
		Slip.OPEN:
			return t("Even if the public ferry changes route, your line to %s stays open.") % v.Log.address(terms.stop)
		Slip.HOLD:
			return t("Pay once. We’ll seal 1 relay from your hold for %s.") % v.Log.address(terms.stop)
	return t("Pay here once. That covers the work at the station and ashore.")


static func _refused(v, h, message: String) -> void:
	# The panel hides world notices while a menu owns focus.
	if h.inside():
		_sheet(v, h)
		h.error = message
	else:
		v.close_menu()
		v.notify(message)


static func choose(v, h, row: Array) -> void:
	if v.ship.paused or row.size() != 3 or v.contact.is_empty() or v.nearby() != v.contact:
		return
	h.error = ""
	var action: String = row[0]
	if action in [VIEW, BACK]:
		if v.contact not in ["sky_officer", "sky_map"] or not h.inside() or row[2] != v.id:
			return
		if action == BACK:
			h.Desk.open(v, h, v.contact)
		elif h.book(v).line(v.id) >= 0:
			_sheet(v, h)
		return
	if action not in [Slip.YARD, Slip.HOLD, Slip.FIT, Slip.OPEN] or not row[2] is Dictionary:
		return
	var desk: Terminal = h.book(v).terminal
	var terms: Dictionary = row[2]
	if not terms.get("port") is int or terms.get("op") != action:
		return
	if not v.confirm:
		var fresh := desk.offer(v.ship, terms.port, action)
		var reason := desk.reason(v.ship, fresh)
		if fresh != terms or not reason.is_empty():
			if reason.is_empty():
				reason = v.Log.LaunchDesk.t("Terms changed. Check the new offer.")
			_refused(v, h, reason)
			return
		v.open_menu([["close", v.t("Back")], row], v.contact, false)
		v.confirm = true
		v.panel.reset()
		return
	var error := desk.change(v.ship, terms)
	if not error.is_empty():
		_refused(v, h, error)
		return
	if action == Slip.FIT:
		v.close_menu()
		v.notify(result(v, terms.port))
	else:
		if v.guide in ["", v.contact]:
			v.guide = "sky_signal" if h.book(v).incoming(v.id) >= 0 else "sky_door"
		h.room.song.touch("chart")
		_sheet(v, h)
