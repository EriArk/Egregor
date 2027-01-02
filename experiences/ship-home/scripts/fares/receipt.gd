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


# This page explains the player's job. The co-op's internal split belongs
# to the saved contract. Only the actual pilot share is spendable.
static func launch_card(book, ticket: Dictionary) -> Dictionary:
	var split: Dictionary = ticket.shares
	var charter: bool = ticket.mode=="charter"
	var address: String = book.address(ticket.rate.route.receiver)
	var message := copy("The co-op will take the settlers and their equipment straight to the island. You can stay here.") if charter else copy("Tow the settlers’ shuttle from any station to this beacon and help them ashore.")
	var note := ""
	var amount: String
	if charter:
		amount=t("Pay %d cr") % split.charge
	else:
		if split.own_fuel:note=copy("Bring your own fuel for the jump and approach.")
		amount=t("Pilot +%d cr") % split.captain if ticket.funded else copy("Escort on hold")
	if not ticket.funded:
		note=book.LaunchDesk.reason(ticket)
	return {"address":address,"message":message,"note":note,"amount":amount}


# This inspector is part of the same counter as the choices. Its geometry
# never changes with the selected fare, its funding or the decision step.
static func _title(c: Control, icon: String, heading: String) -> void:
	Paper.page_heading(c, RIGHT, icon, heading, true)


static func _amount(c: Control, text: String, warning := false, paying := false) -> void:
	var tint := Paper.PEACH if warning else Paper.SOFT if not paying else Paper.SUN
	Paper.pill(c, PAYMENT, tint)
	Sheet.words(c, PAYMENT.grow_individual(-14., 0., -14., 0.), text, 25,
			Paper.ROSE if warning else Paper.HEAD if not paying else Color("634220"), 1000, HORIZONTAL_ALIGNMENT_CENTER)


static func _route(c: Control, address: String) -> void:
	Paper.pill(c, ROUTE, Paper.BLUE.lerp(Paper.CREAM, .24))
	Paper.Icons.draw(c, "course", ROUTE.position + Vector2(32., 36.), 28., Color("264f69"))
	Sheet.words(c, ROUTE.grow_individual(-60., -2., -18., -2.), address, 22, Color("234b61"), 950)


static func paint_pass(c: Control, book, order: Dictionary, action: String) -> void:
	var pilot: bool = order.mode == "escort"
	var title := copy("Your flight")
	var caption := copy("No pilot fee")
	var text: String = book.t("Dock at any station, then choose “Collect the launch” in your journal.")
	if action == "load":
		text = copy("Bring your own fuel for the jump and approach.") if order.shares.own_fuel else copy("Take the shuttle in tow and bring the settlers to the beacon.")
	elif action == "land":
		text = copy("The crew will set up camp here.")
	elif action == "cancel":
		text = copy("The crew will no longer be assigned to this island.")
	if pilot:
		caption = copy("Pay forfeited · %d cr") % order.shares.captain if action == "cancel" else t("Pilot +%d cr") % order.shares.captain
	_title(c, "friends", title)
	_route(c, copy("Destination · %s") % book.address(order.site))
	Sheet.words(c, Rect2(RIGHT.position.x, 306., RIGHT.size.x, 139.), text, 23, Paper.DARK, 850)
	_amount(c, caption, pilot and action == "cancel")


# A port code is one word even on the narrow page. Keep the original
# address for navigation, saved terms, spoken prompts and matching.
static func _address_line(line: String, code: String) -> String:
	return line.replace(code, code.replace("–", "–\u2060").replace(" ", "\u00a0"))


static func paint(c: Control, book, ticket: Dictionary, action := "") -> void:
	var funded: bool = ticket.get("funded", true)
	var q: Dictionary = ticket.rate
	var launch := ticket.has("shares")
	if not launch:
		var freight: Dictionary = book.freight.paper(book, ticket, action)
		_title(c, "cargo", freight.cargo)
		var text := _address_line(freight.instruction, book.address(ticket.source))
		text = _address_line(text, book.address(ticket.receiver))
		Sheet.words(c, Rect2(RIGHT.position.x, 204., RIGHT.size.x, 230.), text, 26, Paper.DARK, 850)
		_amount(c, freight.amount, freight.warning)
		return
	var offer:=launch_card(book,ticket)
	_title(c, "friends", t("%d settlers") % q.route.passengers)
	_route(c, offer.address)
	Sheet.words(c, Rect2(RIGHT.position.x, 306., RIGHT.size.x, 139.), offer.message, 23, Paper.DARK, 850)
	if not offer.note.is_empty():Sheet.words(c, TERMS, offer.note, 19, Paper.HEAD if funded else Paper.ROSE, 850)
	_amount(c, offer.amount, not funded, ticket.mode=="charter")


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
			return t("Pilot +%d cr") % offer.shares.captain if offer.funded else copy("Escort on hold")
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
