# SPDX-License-Identifier: GPL-3.0-or-later
extends RefCounted
## A voluntary lead, never an automatic flight plan. An actual signature
## survives a change of employer, a second shipment or a return to the yard.
const D = preload("desk.gd")
const KEY = D.Shop.KEY
const Cutter = D.Log
const Routes = preload("../journal_route.gd")
const DELTA := 18


static func t(line: String) -> String:
	return D.t(line)


static func finished(w) -> bool:
	if w.company.book.has("receipt") or w.workshop.book.has("receipt"): return true
	for customer in w.workshop.book.get("clients",{}).values():
		if customer.signed > 0: return true
	return false


static func _signed(w) -> Dictionary:
	# A client card remembers the most recent addressee on that pier.
	var stamp := {}
	var when := 9223372036854775807
	for key in w.workshop.book.get("clients",{}):
		var c: Dictionary = w.workshop.book.clients[key]
		if c.signed > 0 and c.first < when:
			when=c.first
			stamp={"source":int(key),"dest":c.dest,"time":c.last,"signed":c.signed}
	if w.company.book.has("receipt") and w.company.book.receipt.at < when:
		var r: Dictionary=w.company.book.receipt
		stamp={"source":w.company.book.home,"dest":r.dest,"time":r.at,"signed":r.sold,"firm":true}
	return stamp


static func _office(w) -> int:
	var dest := int(w.siskin.book.get("voyage",{}).get("dest",-1))
	if w.workshop.office(w,dest): return dest
	if w.workshop.office(w,DELTA): return DELTA
	for site in w.districts:
		if w.workshop.office(w,site): return site
	return -1


static func _stage(w, past: bool) -> Dictionary:
	if past: return _signed(w)
	var b: Dictionary=w.workshop.book
	if not b.is_empty() and not w.workshop.between_orders():
		return {"source":b.home,"dest":b.order.get("dest",-1),"phase":b.flight.get("phase",""),
			"stage":b.order.get("stage",""),"since":b.flight.get("start",0)}
	if not w.siskin.released():return {}
	var source := _office(w)
	return {"source":source} if source>=0 else {}


static func row(h, past := false) -> Dictionary:
	if not Cutter.available(h):return {}
	var w=h.flight.avionics.world
	if finished(w)!=past:return {}
	var record := _stage(w,past)
	if record.is_empty():return {}
	var source: int=record.source
	var from := D.port(source)
	var pilot := D.worker(source,"pilot")
	var hand := D.worker(source,"hand")
	var goal := source
	var tip := t("%s · Wharf workshop") % from
	var contact := t("Packing bench · %s") % hand
	var note := t("I need a hand on the quay at %s. You pack, I pay. Then tell me if you want the flight as well. If you don’t, I’ve got a pilot here.") % from
	var lead := D.income("Ask at the packing bench. New orders come in as ships arrive.")
	var footer := ""
	var ink := "bench"
	if past:
		goal=-1
		ink="stamp"
		tip=t("Signed for at %s") % D.port(record.dest)
		contact=t("Signed delivery")
		note=t("The buyer kept the top copy. On mine there’s a ticket stamp under the total. I’ve seen it before. Same little notch on the left.") if w.siskin.book.has("recorder") else t("Under the total on my copy, someone’s punched a tram ticket. Why waste a ticket punch on a freight bill?")
		lead=t("A second address is stamped on the back, right through the carbon. “Pier 03. Waiting hall. Left window.” That pier has no waiting hall.")
		footer=from+" → "+D.port(record.dest)
	elif record.get("phase","")!="":
		goal=-1
		ink="pilot"
		contact=t("Pilot · %s") % pilot
		tip=t("Helm · Contacts · %s") % pilot
		note=t("I pocketed my pay for the packing. The crates are bound for %s. The pilot checked my knots and asked who’d taught me to tie them.") % D.port(record.dest) if record.phase in ["pickup","outbound"] else t("The pilot’s bringing the crates back. Once they’re on the wharf, I can collect them myself. Nobody’s refunding the fuel.")
		lead=t("I’d like to know whether that was a compliment. The wharf will pay for the return leg even if I call the ship back.") if record.phase in ["pickup","outbound"] else t("The pilot is coming back. Once the crates are ashore you can take them yourself.")
	elif record.get("stage","")=="aboard":
		goal=record.dest
		ink="aboard"
		contact=t("In your hold")
		tip=t("Hand over the cargo") + " · " + D.port(goal)
		note=t("We’ve got the crates aboard for %s. Once we dock I can sign them over under “My business” on the ship’s computer. If plans change, the workshop will take them back.") % D.port(goal)
		lead=t("You’ve already been paid for packing. The delivery to %s is still worth %d cr.") % [D.port(goal),D.Shop.delivery_fee(w,source,w.workshop.book.order)]
	elif record.has("stage"):
		note=t("The crates are still at %s. I can collect them at the packing bench or ask for another flight. I won’t get paid twice for tying the same knot.") % from
		lead=t("You’ve already been paid for packing. The delivery to %s is still worth %d cr.") % [D.port(record.dest),D.Shop.delivery_fee(w,source,w.workshop.book.order)]
	elif h.passage_site()==source and D.beside(h,source) and w.workshop.orders(w,source).is_empty():
		note=t("Every crate on this wharf already has an address. Try the next island, or come back after the buyers have used up a delivery.")
		lead=D.income("Ask at the packing bench. New orders come in as ships arrive.")
	return {"key":KEY,"title":t("Someone else’s trade"),"art":"workshop","ink":ink,"workshop":true,"history":past,
		"goal":goal,"pay":0,"tip":tip,"steps":[[tip,past]],"drop":"","locked":"","contact":contact,
		"note":note,"lead":lead,"footer":footer,"pilot":h.profile,"session":h.store.pilot.get_instance_id(),
		"stamp":record,"pin":h.store.tracked_job}


static func append_pages(book) -> void:
	if book.tab==book.LATER:return
	var page := row(book.ship,book.archive)
	if not page.is_empty():book.pages.append(page)


static func current(h, page: Dictionary) -> bool:
	if page.key!=KEY or not Cutter.available(h) or h.profile!=page.pilot or h.store.pilot.get_instance_id()!=page.session:return false
	var w=h.flight.avionics.world
	return finished(w)==page.history and _stage(w,page.history)==page.stamp


static func act(book, page: Dictionary, slot: int) -> bool:
	return Routes.act(book,page,slot,current(book.ship,page) and not page.history and row(book.ship).get("goal",-2)==page.goal)
