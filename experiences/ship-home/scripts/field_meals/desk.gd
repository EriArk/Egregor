# SPDX-License-Identifier: GPL-3.0-or-later
extends RefCounted
## The camp desk owns just the two choices. The pantry, payment, career,
## identity and expedition are read again together by Orders on confirmation.
const Orders = preload("orders.gd")
const Life = preload("../district_life.gd")
const Lang = preload("../game_language.gd")
const Career = Orders.Duty.Career
const ITEM := "camp-lunch"
var epoch := 0
var _session := {}
var _first := ""


static func t(source: String) -> String:
	return Lang.t(source,"field-meals")


static func dish(sku: String) -> String:
	for row: Array in Life.MENU:
		if row[0] == sku:
			return Lang.t(row[1],"goods")
	return ""


static func reason(issue: String) -> String:
	match issue:
		"chef":
			var tier: int = Career.Catalog.WORK.craft.keys().find("ration_prepared")
			return t("%s · %d points required") % [Career.career_name("craft"),Career.Catalog.STEPS[tier-1]]
		"portions": return t("Cook and pack two portions in the ship’s galley.")
		"budget": return t("The lab’s thank-you fund is empty.")
		"served": return t("Both researchers have had lunch.")
		"save": return t("Couldn’t save. You still have both portions.")
		"camp": return t("Wait for both researchers at the camp desk.")
		"": return ""
	return t("The order’s changed. Check both plates again.")


func active() -> bool:
	return not _session.is_empty()


func reset() -> void:
	if active():
		epoch += 1
	_session = {}
	_first = ""


func _available(life, reserved := "") -> Array:
	var choices := []
	for item: Array in Life.MENU:
		var sku: String = item[0]
		var n: int = life.meals.get(sku,0) - int(reserved == sku)
		if n > 0:
			choices.append([sku,n])
	return choices


func _session_for(h) -> Dictionary:
	var shown := Orders.quote(h,[])
	if shown.is_empty() or shown.people.is_empty():
		return {}
	shown.menu = _available(h.flight.avionics.world.life)
	return shown


# Called only from the field terminal, after the ordinary case rows.
func append(pc, world) -> void:
	if world.expedition.get("phase") != "field":
		reset()
		return
	var session := _session_for(pc.ship)
	if session != _session:
		reset()
	if session.is_empty():
		return
	var pair: Array = session.trip.get("rations",[])
	var served := not pair.is_empty()
	if not served:
		pair = []
		for entry: Array in session.menu:
			for i in mini(entry[1],2-pair.size()):
				pair.append(entry[0])
	var status := "served" if served else Orders.problem(pc.ship,Orders.quote(pc.ship,pair))
	if status != "":
		reset()
	if not active():
		var info := t("Treat for two") if not served else reason("served")
		_row(pc,ITEM,t("Field kitchen"),info,t("Choose dishes"),session,pair,status)
		return
	# Reserving one portion here is a UI calculation. Back and closing the
	# terminal cannot change inventory, balances, assignments or the map.
	pc.items.clear()
	var seat := int(_first != "")
	for entry: Array in _available(world.life,_first):
		var sku: String = entry[0]
		var dishes := [sku] if seat == 0 else [_first,sku]
		var button := t("Choose for #1") if seat == 0 else t("Treat both · +%d cr") % Orders.FEE
		_row(pc,ITEM+"/"+sku,dish(sku),t("Packed · %d") % entry[1],button,session,dishes,"")


func _row(pc, key: String, title: String, info: String, button: String, session: Dictionary, dishes: Array, issue: String) -> void:
	var confirm := active() and _first != ""
	var quote := Orders.quote(pc.ship,dishes) if confirm else {}
	var row := {"epoch":epoch,"session":session,"dishes":dishes,"quote":quote,"reason":issue,
			"choosing":active(),"confirm":confirm}
	pc.expedition_row(title,info,reason(issue),key,"camp-meal",button,issue.is_empty())
	pc.items.back().meal = row


func _show(pc, key: String, message := "") -> void:
	epoch += 1
	pc.index = 0
	pc.refresh()
	var slot: int = pc.items.find_custom(func(item): return item.id == key)
	if slot >= 0:
		pc.select(slot)
	pc.notice.text = message


func back(pc) -> bool:
	if not active():
		return false
	if _first == "":
		reset()
		_show(pc,ITEM)
	else:
		var previous := _first
		_first = ""
		_show(pc,ITEM+"/"+previous)
	return true


func activate(pc, row: Dictionary) -> void:
	var shown: Dictionary = row.meal
	if shown.epoch != epoch or shown.session != _session_for(pc.ship) or not shown.reason.is_empty() \
			or shown.choosing != active() or (active() and _session != shown.session):
		reset()
		_show(pc,ITEM,reason("changed"))
		return
	if not active():
		_session = shown.session
		_show(pc,ITEM+"/"+_session.menu[0][0])
		return
	if _first == "":
		_first = shown.dishes[0]
		_show(pc,ITEM+"/"+_first)
		return
	if not shown.confirm or shown.dishes[0] != _first:
		return
	var quote: Dictionary = shown.quote
	var issue := Orders.commit(pc.ship,quote)
	if issue != "":
		if issue != "save":
			reset()
		_show(pc,row.id if active() else ITEM,reason(issue))
		return
	var h = pc.ship
	pc.close()
	h.field_camp.serve(h,quote.team,quote.dishes)
	h.notify(t("Thanks from the lab · +%d cr") % quote.fee)
