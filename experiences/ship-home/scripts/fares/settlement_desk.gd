# SPDX-License-Identifier: GPL-3.0-or-later
extends RefCounted
## Keep all existing launch and passenger actions in their original menu.
const Work = preload("settlement.gd")


static func _note(text: String) -> Dictionary:
	return {"funded": true, "settlement_hint": text}


static func attach(v, rows: Array, where: String) -> void:
	if v.entry.kind != "island" or where not in ["town", "desk"]:
		return
	var book = v.ship.store.frontier
	var id: int = v.id
	var stage: int = book.settlement.phase(id)
	var state: int = book.state(id)
	if v.level() == 2:
		var hint := Work.t("Bring volatile ice, native copper or carbon weave to the quay.")
		if stage == 0:
			hint = Work.t("Arrange for the specialist at the village office. Anyone can bring supplies to the quay.")
		elif stage >= Work.OPEN:
			hint = Work.route_text(book, book.settlement.pair(book, v.entry, id))
		elif not book.passengers.records.has(id):
			hint = Work.arrival(book, v.ship, id)
		elif stage == Work.SUPPLIED:
			hint = Work.t("The specialist’s here and the supplies are in. Open the post at the quay.")
		rows.append(["settlement", Work.t("Resettlement post"), _note(hint)])
	elif state >= 4:
		if state == 7:
			if not book.settlement.filed(id) and v.nearby() == "desk":
				var receipt: Dictionary = book.settlement.offer(book, v.ship, id, "relay_report")
				var pay := Work.t("Hand over without pay") if receipt.pay == 0 else Work.t("Relay handover · +%d cr") % receipt.pay
				rows.append(["relay_report", pay, receipt])
			rows.append(["connect", book.t("Open the freight line")])
		var tip: String = book.t("Align both relays") if state < 7 else Work.t("Bring volatile ice, native copper or carbon weave to the quay.")
		rows.append(["settlement", Work.t("Camp supplies"), _note(tip)])
	# Annotate the detached menu copy only. Prices, slip and agreement stay
	# untouched, including a charter which is also short of cash.
	for row: Array in rows:
		if row[0] not in ["charter", "connect"]:
			continue
		var denial := Work.why(v.ship.flight.avionics.world, row[0])
		if denial != "":
			if row.size() == 2:
				row.append({})
			var offer: Dictionary = row[2]
			if row[0] == "charter" and offer.get("reason") == "credits":
				denial += " · " + book.LaunchDesk.reason(offer)
			offer.mandate = denial
			offer.funded = false
			offer.settlement_hint = denial


static func open(v) -> void:
	var ship = v.ship
	var book = ship.store.frontier
	var id: int = v.id
	var stage: int = book.settlement.phase(id)
	var rows := []
	if v.level() < 1 or (v.contact == "town" and v.level() != 2):
		v.close_menu()
		return
	if v.contact == "town":
		if stage == 0:
			var plan: Dictionary = book.settlement.offer(book, ship, id, "resettle")
			rows.append(["resettle", Work.t("Organise reception") + " · " + book.Passengers.person(id), plan])
		rows.append(["quay", book.t("Trade post"), _note(Work.t("Bring volatile ice, native copper or carbon weave to the quay."))])
	else:
		if stage >= Work.OPEN:
			var goods: Array = book.settlement.pair(book, v.entry, id)
			rows.append(["branch_trade", Work.route_text(book, goods), book.settlement.offer(book, ship, id, "branch_trade")])
			rows.append(["reverse_line", Work.t("Reverse the line"), book.settlement.offer(book, ship, id, "reverse_line")])
		elif stage >= Work.PLANNED:
			rows.append(["branch", Work.t("Open the post"), book.settlement.offer(book, ship, id, "branch")])
		for good: String in Work.SUPPLIES:
			var quote: Dictionary = book.settlement.offer(book, ship, id, "camp_supply", good)
			var name: String = book.t(book.Hold.GOODS[good][0])
			rows.append(["camp_supply", Work.t("1 %s · +%d cr") % [name, quote.pay], quote])
		if v.level() == 2:
			var help: String = book.Passengers.caption(book, id)
			if stage == 0:
				help = Work.t("Arrange for the specialist at the village office. Anyone can bring supplies to the quay.")
			elif not book.passengers.records.has(id):
				help = Work.arrival(book, ship, id)
			rows.append(["village", book.t("Village office"), _note(help)])
	rows.append(["close", book.t("Back")])
	v.open_menu(rows, v.contact, false)


static func result(book, action: String, shown: Dictionary) -> String:
	match action:
		"resettle": return Work.t("Bring volatile ice, native copper or carbon weave to the quay.")
		"branch": return Work.t("Resettlement post open")
		"reverse_line": return shown.settlement_hint
		"branch_trade": return book.t("Exchange complete")
		"camp_supply": return book.Freight.t("Delivered  ·  +%d cr") % shown.pay
	var note := Work.t("Camp handed over")
	return note + ("  ·  +" + book.t("%d cr") % shown.pay if shown.pay > 0 else "")
