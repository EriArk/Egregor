# SPDX-License-Identifier: GPL-3.0-or-later
extends RefCounted
## The chart stays visible above this small dispatch slip. Its connection
## becomes a solid line only when the destination signs for the relay.
const Desk = preload("terminal_desk.gd")
const Terminal = Desk.Terminal
const Slip = Terminal.Slip
const Sheet = preload("../fares/choice_sheet.gd")
const Paper = Sheet.Paper


static func t(text: String) -> String:
	return Terminal.t(text)


static func _route(p, left: String, right: String, state: int) -> void:
	var start := Vector2(245., 461.)
	var finish := Vector2(494., 461.)
	Sheet.words(p, Rect2(50., 440., 179., 42.), left, 23, Paper.HEAD, 900, HORIZONTAL_ALIGNMENT_CENTER)
	Sheet.words(p, Rect2(507., 440., 187., 42.), right, 23, Paper.HEAD, 900, HORIZONTAL_ALIGNMENT_CENTER)
	if state < Terminal.FITTED:
		p.draw_dashed_line(start, finish, Paper.MUTED, 3., 9.)
	else:
		p.draw_line(start, finish, Paper.HEAD, 4., true)
	for point: Vector2 in [start, finish]:
		p.draw_circle(point, 10., Paper.HEAD, true, -1., true)
		var present := state >= (Terminal.ABOARD if point == start else Terminal.FITTED)
		p.draw_circle(point, 6., Paper.HONEY if present else Paper.CREAM, true, -1., true)
	var centre := start.lerp(finish, .5)
	p.draw_circle(centre, 23., Paper.SELECTED if state == Terminal.RUNNING else Paper.BLUE, true, -1., true)
	Paper.Icons.draw(p, "ship" if state == Terminal.RUNNING else "cargo", centre, 27., Paper.HEAD)


static func paint(v, h, p) -> void:
	var berths = h.book(v)
	var office: Terminal = berths.terminal
	var state := office.phase(v.id)
	var island := Desk.destination(v)
	var row: Array = v.menu.back() if v.confirm else v.menu[v.cursor]
	var title := t("Branch terminal · A") if state == Terminal.VACANT else t("My terminal")
	var terms := ""
	var costs := ""
	var status := ""
	var tint := Paper.FERN
	if state == Terminal.VACANT:
		var own: bool = row[0] == Slip.HOLD
		var base: String = v.Log.t("%d cr") % Slip.FRAME
		var wiring: String = t("1 relay") if own else v.Log.t("%d cr") % Slip.WIRING
		terms = t("Station work %s  ·  Wiring %s") % [base, wiring]
		var world = v.ship.flight.avionics.world
		costs = t("Total %s  ·  Available %s") % [v.Log.t("%d cr") % Slip.price(own), v.Log.t("%d cr") % world.captain_credits]
		status = t("Deliver the relay, then come back to open the line. You own just the terminal.")
		var why := Terminal.mandate(world)
		if not why.is_empty():
			status = why + "  ·  " + t("The public ferry is open to all.")
			tint = Paper.PEACH
		elif v.contact == "sky_map":
			status = t("Place the order with the harbourmaster.")
	else:
		var slip := office.receipt(v.id)
		terms = Desk.result(v, v.id)
		costs = t("Paid %s") % (v.Log.t("%d cr") % slip.paid)
		costs += "  ·  " + (t("My relay") if slip.supplied else t("Yard relay"))
		status = t("Take the sealed relay to the trade post or the village office.")
		if state == Terminal.FITTED:
			status = t("The village signed for the relay. Dispatch the first run at the relief map.")
		elif state == Terminal.RUNNING:
			status = t("The public ferry now serves %s.") % v.Log.address(berths.line(v.id))
	if not h.error.is_empty():
		status = h.error
		tint = Paper.PEACH
	var effect := t("Barter · 1 village every 120 s · 2 every 180 s each")
	Paper.card(p, Rect2(24., 367., 700., 329.))
	Paper.pill(p, Rect2(45., 383., 657., 48.), Paper.HEAD)
	Sheet.words(p, Rect2(61., 385., 240., 44.), title, 22, Paper.CREAM)
	Sheet.words(p, Rect2(304., 385., 382., 44.), effect, 18, Paper.CREAM, 800, HORIZONTAL_ALIGNMENT_RIGHT)
	_route(p, v.Log.address(v.id), v.Log.address(island), state)
	Sheet.words(p, Rect2(53., 491., 638., 48.), terms, 22, Paper.DARK)
	p.draw_dashed_line(Vector2(51., 544.), Vector2(695., 544.), Paper.RULE, 1.6, 6.)
	Sheet.words(p, Rect2(53., 550., 638., 50.), costs, 22, Paper.HEAD)
	Paper.pill(p, Rect2(44., 607., 658., 70.), tint)
	Sheet.words(p, Rect2(60., 610., 624., 64.), status, 21, Paper.DARK, 800, HORIZONTAL_ALIGNMENT_CENTER)
