# SPDX-License-Identifier: GPL-3.0-or-later
extends RefCounted
## Rate sheet read directly from the displayed offer or the signed waybill.
## It never queries today's stock or the pilot's current place on the map.
const Lang = preload("../game_language.gd")
const Paper = preload("res://scripts/world_paper.gd")
const Sheet = preload("choice_sheet.gd")
const RIGHT := Paper.INSPECTOR
const ROUTE := Rect2(RIGHT.position.x, 223., RIGHT.size.x, 72.)
const TERMS := Rect2(RIGHT.position.x, 454., RIGHT.size.x, 68.)
const PAYMENT := Paper.ACTION


static func copy(s: String) -> String:
	return Lang.t(s, "fare-paper")


static func t(s: String) -> String:
	return Lang.t(s, "frontier-rates")


static func route_line(book, route: Dictionary) -> String:
	var line: String = book.address(route.source) + "  →  " + book.address(route.receiver)
	if route.collect:
		line = book.address(route.receiver) + "  →  " + line
	return line


static func name_of(trip: Dictionary, serial: int) -> String:
	return t("#%d  ·  Round trip" if trip.collect else "#%d  ·  From town") % serial


static func bonuses(part: Dictionary) -> String:
	if part.shortage>0 and part.complexity>0:
		return t("Maps +%d  ·  Pilotage +%d") % [part.shortage,part.complexity]
	if part.shortage>0:
		return t("Chart shortage +%d") % part.shortage
	if part.complexity>0:
		return t("Pilotage +%d") % part.complexity
	return t("Standard rate")


static func duration(route: Dictionary) -> String:
	if route.hops==0:
		return t("Local  ·  %d m  ·  %d s") % [route.metres,route.seconds]
	return t("Hops %d  ·  %d m  ·  %d s") % [route.hops,route.metres,route.seconds]


static func summary(book, q: Dictionary, funded: bool) -> Array:
	var part: Dictionary = q.parts
	var route: Dictionary = q.route
	var costs := t("Loading %d  ·  Fuel %d") % [part.loading, part.fuel]
	var head := t("Port pays  +%d cr") % q.pay if funded else t("Not funded")
	var label := t("Estimated net  %d cr") % q.net
	var work := t("Ship %d  ·  Time %d") % [part.mobilisation, part.time]
	var extras := bonuses(part)
	var time := duration(route)
	return [route_line(book, route), time, work, extras, costs, t("Est. costs  %d cr") % q.expenses, head, label]


static func focused(v, index := -1) -> Dictionary:
	if v.menu.is_empty():
		return {}
	var item: Array = v.menu.back() if v.confirm else v.menu[index if index >= 0 else v.cursor]
	if item[0] not in ["consign","unload","collect","return_case","decline","escort","charter"] or item.size()<3:
		return {}
	if v.conversation.active() and not v.confirm:
		return {}
	return item[2] if item[2] is Dictionary and not item[2].get("rate",{}).is_empty() else {}


# A volunteer never receives a price quote. Accepted orders have a sealed
# slip instead of a rate. Neither is an invitation to calculate a new fare.
static func passage(v, index := -1) -> Dictionary:
	if v.menu.is_empty() or v.conversation.active():
		return {}
	var row: Array = v.menu.back() if v.confirm else v.menu[index if index >= 0 else v.cursor]
	if row[0] not in ["request", "load", "land", "cancel"] or row.size() < 3:
		return {}
	return row[2] if row[2] is Dictionary and row[2].has("shares") else {}


# A charter spends local credits. A sponsored pilot receives only the
# labour and route premiums. The launch and loading go straight to the crew.
static func launch_lines(book, ticket: Dictionary) -> Array:
	var q: Dictionary = ticket.rate
	var split: Dictionary = ticket.shares
	var lines := summary(book,q,ticket.funded)
	lines[0] = t("Rate basis · %s") % lines[0]
	lines[5] = t("Trip total %d cr") % q.total
	if ticket.mode=="charter":
		lines[6] = copy("Shuttle charter")
		lines[7] = t("Pay %d cr") % split.charge
		lines.append(book.t("A charter takes the settlers straight to camp. No escort needed."))
	else:
		lines[6] = t("In kind %d cr") % split.in_kind
		lines[7] = t("Pilot +%d cr") % split.captain if ticket.funded else copy("Pilot fee · %d cr") % split.captain
		if split.own_fuel:
			lines.append(t("Used pass · Fly on your fuel"))
		else:
			lines.append(copy("Co-op reserve · %d cr including a %d cr jump ticket") % [split.reserve, split.ticket])
	return lines


# This inspector is part of the same counter as the choices. Its geometry
# never changes with the selected fare, its funding or the decision step.
static func _title(c: Control, icon: String, heading: String, description: String) -> void:
	Paper.page_heading(c, RIGHT, icon, heading, true)
	Sheet.words(c, Rect2(RIGHT.position.x + 57., 180., RIGHT.size.x - 57., 35.), description, 19, Paper.MUTED, 800)


static func _amount(c: Control, text: String, warning := false, paying := false) -> void:
	var tint := Paper.PEACH if warning else Paper.SOFT if not paying else Paper.SUN
	Paper.pill(c, PAYMENT, tint)
	Sheet.words(c, PAYMENT.grow_individual(-14., 0., -14., 0.), text, 25,
			Paper.ROSE if warning else Paper.HEAD if not paying else Color("634220"), 1000, HORIZONTAL_ALIGNMENT_CENTER)


static func _route(c: Control, address: String, length: String) -> void:
	Paper.pill(c, ROUTE, Paper.BLUE.lerp(Paper.CREAM, .24))
	Paper.Icons.draw(c, "course", ROUTE.position + Vector2(32., 36.), 28., Color("264f69"))
	var line := ROUTE.grow_individual(-60., -2., -18., -2.)
	if not length.is_empty():
		line.size.y = 36.
		Sheet.words(c, Rect2(line.position + Vector2.DOWN * 33., Vector2(line.size.x, 32.)), length, 18, Paper.INK, 800)
	Sheet.words(c, line, address, 22, Color("234b61"), 950)


static func paint_pass(c: Control, book, order: Dictionary, action: String) -> void:
	var pilot: bool = order.mode == "escort"
	var title := copy("Your flight")
	var caption := copy("No pilot fee")
	var text: String = book.t("Dock at any station, then choose “Collect the launch” in your journal.")
	if action == "load":
		text = t("Used pass · Fly on your fuel") if order.shares.own_fuel else book.t("The crew covers one jump to the island’s region.")
	elif action == "land":
		text = copy("The crew will set up camp here.")
	elif action == "cancel":
		text = copy("The crew will no longer be assigned to this island.")
	if pilot:
		caption = copy("Pay forfeited · %d cr") % order.shares.captain if action == "cancel" else t("Pilot +%d cr") % order.shares.captain
	_title(c, "friends", title, t("Equipment included"))
	_route(c, copy("Destination · %s") % book.address(order.site), "")
	Sheet.words(c, Rect2(RIGHT.position.x, 306., RIGHT.size.x, 139.), text, 23, Paper.DARK, 850)
	if action == "request":
		Sheet.words(c, TERMS, copy("The crew will wait at the station until you collect them."), 19, Paper.MUTED, 800)
	_amount(c, caption, pilot and action == "cancel")


static func paint(c: Control, book, ticket: Dictionary, action := "") -> void:
	var funded: bool = ticket.get("funded", true)
	var q: Dictionary = ticket.rate
	var launch := ticket.has("shares")
	var lines := launch_lines(book, ticket) if launch else summary(book, q, funded)
	var label := t("Equipment included") if launch else name_of(q.route, ticket.serial)
	var heading: String = t("%d settlers") % q.route.passengers if launch else book.freight.good(book, ticket)
	var ending := action in ["return_case", "decline"]
	var note: String = lines[8] if launch else t("No deadline  ·  Free return at pickup")
	if ending:
		lines[6] = lines[7]
		lines[7] = copy("Pay forfeited · %d cr") % ticket.fee
		note = copy("Closing this order releases the reserved fee.")
	_title(c, "friends" if launch else "cargo", heading, label)
	_route(c, route_line(book, q.route), lines[1])
	for j in 5:
		var y := 302. + 28. * j + (7. if j > 2 else 0.)
		var text: String = lines[[2, 4, 3, 5, 6][j]]
		var box := Rect2(RIGHT.position.x + 3., y, RIGHT.size.x - 6., 28.)
		Sheet.words(c, box, text, 19 if j < 3 else 20, Paper.MUTED if j < 3 else Paper.INK, 800 if j < 3 else 950)
	c.draw_dashed_line(Vector2(RIGHT.position.x, 390.), Vector2(RIGHT.end.x, 390.), Paper.RULE, 2., 6.)
	Sheet.words(c, TERMS, note, 19, Paper.HEAD, 850)
	_amount(c, lines[7], not funded or ending, action == "charter")


static func heading(row: Array) -> String:
	match row[0]:
		"escort": return copy("Escort the crew")
		"charter": return copy("Hire a shuttle")
		"request": return copy("Volunteer to escort")
		"load": return copy("Collect the crew")
	return row[1]


static func subtitle(row: Array) -> String:
	if row.size() < 3 or not row[2] is Dictionary:return ""
	var offer: Dictionary = row[2]
	if not offer.has("shares"):return ""
	match row[0]:
		"escort":
			return t("Pilot +%d cr") % offer.shares.captain if offer.funded else t("Not funded")
		"charter":
			return t("Pay %d cr") % offer.shares.charge
		"request":
			return t("Used pass · Fly on your fuel") if offer.shares.own_fuel else t("Volunteer · One jump included")
	return ""


static func commit_label(item: Array) -> String:
	match item[0]:
		"escort": return copy("Confirm escort")
		"consign": return copy("Accept the freight")
	return item[1]
