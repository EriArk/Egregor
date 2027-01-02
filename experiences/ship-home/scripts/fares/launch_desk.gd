# SPDX-License-Identifier: GPL-3.0-or-later
extends RefCounted
## Show the detached quote. Confirmation sends that exact offer back to
## the fund. The active launch holds its own copy of the agreed shares.
const Lang = preload("../game_language.gd")


static func t(s: String) -> String:
	return Lang.t(s,"frontier-rates")


static func openings(v, rows: Array) -> void:
	var book = v.ship.store.frontier
	var fund = book.launches
	var owner: String = v.ship.profile
	var a = v.ship.flight.avionics
	if book.order < 0:
		var escort: Dictionary = fund.quote(owner,book,a,v.id,fund.ESCORT)
		if not escort.is_empty():
			var label := t("Escort · +%d cr") % escort.shares.captain if escort.funded else Lang.t("Escort on hold", "fare-paper")
			rows.append(["escort",label,escort])
		var volunteer: Dictionary = fund.quote(owner,book,a,v.id,fund.PERSONAL)
		if not volunteer.is_empty():
			rows.append(["request",book.t("Escort the launch for free"),volunteer])
	else:
		v.notify(book.t("The launch is bound for %s") % book.address(book.order))
	var charter: Dictionary = fund.quote(owner,book,a,v.id,fund.CHARTER)
	if not charter.is_empty():
		rows.append(["charter",book.t("Charter a flight  ·  %d cr") % charter.shares.charge,charter])


static func attach(book, rows: Array) -> void:
	if not book.launches or book.order < 0:
		return
	for item: Array in rows:
		if item[0] in ["land","load","cancel"] and item.size()==2:
			var order: Dictionary = book.launches.active()
			item.append(order)
			if item[0]=="land" and order.get("mode")=="escort":
				item[1]=t("Welcome settlers · +%d cr") % order.shares.captain


static func reason(offer: Dictionary) -> String:
	if offer.has("mandate"):
		return offer.mandate
	match offer.get("reason",""):
		"fund": return Lang.t("The co-op has paused this escort.", "fare-paper")
		"credits": return t("You need %d cr more") % offer.shortfall
		"pending_debit": return t("Finish the bank transfer first.")
	return t("Terms changed. Check the new offer.")


static func help(book, row: Array) -> String:
	if row.size() > 2 and row[2] is Dictionary and row[2].has("settlement_hint"):
		return row[2].settlement_hint
	if row.size()<3 or row[0] not in ["charter","escort","request","load","land","cancel"]:
		return ""
	var q: Dictionary = row[2]
	if not q.get("funded",true):
		return reason(q)
	match row[0]:
		"charter": return book.t("A charter takes the settlers straight to camp. No escort needed.")
		"escort","request":
			if q.shares.own_fuel: return t("Used pass · Fly on your fuel")
			if row[0]=="escort": return t("Any station · Paid on arrival")
			return t("Volunteer · One jump included")
		"load":
			if q.shares.own_fuel: return t("Used pass · Fly on your fuel")
		"cancel":
			if q.mode=="escort": return t("Release the crew and forfeit pay")
		"land":
			if q.mode=="escort": return t("Crew ashore · +%d cr") % q.shares.captain
	return ""


static func load_note(book) -> String:
	if book.launches and book.launches.active().get("shares",{}).get("own_fuel",false):
		return t("Used pass · Fly on your fuel")
	return book.t("The crew covers one jump to the island’s region.")


static func result(book, site: int) -> String:
	if book.launches:
		var row: Dictionary = book.launches.last().get("order",{})
		if row.get("site")==site:
			if row.mode=="escort": return t("Crew ashore · +%d cr") % row.shares.captain
			if row.mode=="charter": return t("Crew ashore · −%d cr") % row.shares.charge
	return book.t("The settlers have arrived")
