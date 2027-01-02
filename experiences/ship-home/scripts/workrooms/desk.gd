# SPDX-License-Identifier: GPL-3.0-or-later
extends RefCounted
## Rows for the existing company book. The local wharf can hire the player;
## its ship, reserve and delivery are never added to the captain's fleet.
const Shop = preload("partner.gd")
const Log = preload("../siskin/notebook.gd")
const L = preload("../game_language.gd")
const Ports = preload("../school_map/words.gd")
const MODES := [Shop.CARRY, Shop.CREW]
const NAV := "work-course"
const RECEIPT := "work-signed"
const OWNER := "firm-signed"
const FLIGHT := "work-live"
const CHART := "work-models"
const FLEET_CHART := "fleet-models"
const SHELF := "work-quiet"


static func t(words: String) -> String:
	return L.t(words, "workrooms")


static func income(line: String) -> String:
	return Shop.Income.t(line)


static func price(amount: int) -> String:
	return L.t("%d cr", "services-paper") % amount


static func port(site: int) -> String:
	return L.t(Ports.port_name(site), "insets-paper")


static func worker(site: int, role: String) -> String:
	return t(Shop.resident(site,role).name)


static func beside(h, site: int) -> bool:
	if not h.outside or h.flight.mode != h.flight.Mode.BERTH or h.passage_site() != site: return false
	var room = h.flight.workrooms.get(h.visit_berth())
	return room != null and h.walker.global_position.distance_to(room.target()) < 1.72


static func _allowed(pc, w) -> bool:
	var h = pc.ship
	return Log.available(h) and h.store.pilot.world == w and h.crew.bridge.personal_ship() \
		and not h.frontier.active and not h.harbour.active and not h.day.trial.active()


static func _blocked(pc, w, op: String) -> String:
	if not _allowed(pc, w): return t("Dock your ship here for this job.")
	if op != Shop.BACK and (pc.visiting() or pc.freight_port() < 0 or pc.local_port() != pc.freight_port()):
		return t("Dock your ship here for this job.")
	if op in MODES and not beside(pc.ship, pc.local_port()): return t("Dock your ship here for this job.")
	if not pc.ship.store.writable or not w.pending_debit.is_empty() or pc.wallet.pending() \
			or pc.workshop.busy or pc.captain_freight.writing: return t("Wait until the current transaction finishes.")
	if op in [Shop.CARRY, Shop.LOAD] and not w.devices.online(): return L.t(w.devices.HINT,"school-map")
	if op in [Shop.CARRY, Shop.LOAD] and not Shop.empty_locker(w): return t("Cargo locker in use")
	return ""


static func entry(pc, key: String, name: String, sub: String, words: String, icon: String,
		cmd := "", data := {}, why := "") -> void:
	pc.add_entry(name, sub, words, key)
	pc.items.back().merge({"symbol":icon, "cta":cmd, "why":why, "data":data, "outside_work":true})


static func task(ticket: Dictionary) -> String:
	if ticket.is_empty(): return t("The order has changed. Check the waybill again.")
	match ticket.op:
		Shop.CARRY: return L.t("Pack the crates and deliver them to %s. Part of your pay comes now, the rest on delivery.", "port-tasks") % port(ticket.dest)
		Shop.CREW: return L.t("Pack the crates. The pier pilot will fly them to %s.", "port-tasks") % port(ticket.dest)
		Shop.BACK: return income("The pilot will return the crates. You keep your packing pay.")
		Shop.LAND: return t("Hand over the cargo")
		Shop.LOAD: return t("Load up for %s. You’ll be flying this order yourself.") % port(ticket.dest)
		Shop.SEND: return income("The pier pilot will deliver to %s.") % port(ticket.dest)
		_: return t("The crates stay here. You can pick them up later or leave the flight to the workshop pilot.")


static func reward_for(ticket: Dictionary) -> int:
	return int(ticket.get("packing", 0)) + int(ticket.get("delivery", 0))


# The confirmation reads row.body alone. The book has its own pay field.
static func quote_text(ticket: Dictionary) -> String:
	var reward := reward_for(ticket)
	return task(ticket) + ("\n" + price(reward) if reward > 0 else "")


static func command(pc, w, op: String, lot: Dictionary, title: String, subtitle: String, icon: String, button: String) -> void:
	var site: int = pc.local_port()
	var shop = w.workshop
	var q: Dictionary = shop.terms_for(w,op,site,lot.dest)
	var why := _blocked(pc,w,op)
	var point: int = site if op in MODES else shop.book.home
	if op in MODES and why.is_empty() and shop.active(site) and shop.book.cash < Shop.SHIFT:
		why = income("The pier has no paid shifts right now.")
	if op in MODES and why.is_empty() and not w.authority.covers(Shop.required(lot)):
		why = income("The region can’t fund this order yet.")
	if q.is_empty() and why.is_empty():
		why = t("The order has changed. Check the waybill again.")
		if op in [Shop.CREW,Shop.SEND]:
			var bid: Dictionary = shop.schedule(w,point,lot,op==Shop.CREW)
			if bid.reason=="margin": why=t("The job won’t cover the cost of a pilot. You can fly it yourself.")
			elif bid.reason.begins_with("Wait for fuel"): why=t("The workshop’s ship needs more fuel at the local pump.")
			elif not bid.reason.is_empty(): why=income("The workshop can’t send its pilot. You can fly instead.")
	var reward := reward_for(q)
	if reward > 0: subtitle += " · " + price(reward)
	var value := {"reward":reward, "op":op, "dest":lot.dest, "source":point, "offer":q,
		"lot":lot.duplicate(true), "cash":w.captain_credits, "session":pc.ship.store.pilot.get_instance_id()}
	var key := op+"/"+str(lot.dest)
	entry(pc,key,title,subtitle,quote_text(q) if why=="" else why,icon,button,value,why)


static func phase(f: Dictionary) -> String:
	match f.phase:
		"pickup": return t("Loading at the pier")
		"outbound": return t("On delivery run")
		"return": return t("Returning to port")
		_: return t("Cargo recalled")


static func _current(pc, w, b: Dictionary, site: int) -> void:
	var o: Dictionary = b.order
	var f: Dictionary = b.flight
	var pilot := worker(b.home,"pilot")
	if not f.is_empty():
		var name := pilot + " → " + port(f.target)
		if f.phase in ["pickup","outbound"]:
			command(pc,w,Shop.BACK,o,name,phase(f),"ship",t("Recall shipment"))
		else:
			entry(pc,FLIGHT,name,phase(f),t("The empty ship is coming home. The signed receipt is already in the log.") if f.phase=="return" else t("The pilot is coming back. Once the crates are ashore you can take them yourself."),"ship")
		return
	if o.is_empty(): return
	if o.stage == "aboard":
		if site == o.dest:
			command(pc,w,Shop.LAND,o,port(o.dest),t("In your hold"),"cargo",t("Hand over the cargo"))
		else:
			entry(pc,NAV,port(o.dest),t("In your hold"),t("Take the helm to set course for %s. You can leave the order in storage at the workshop if you change your mind.") % port(o.dest),"course",t("Plot a course"),{"dest":o.dest})
			if site == b.home: command(pc,w,Shop.LEAVE,o,port(b.home),t("On the pier"),"back",t("Return to storage"))
	elif site != b.home:
		entry(pc,NAV,port(b.home),t("On the pier"),t("The crates are still at %s. Pick them up there or ask the workshop to send them along.") % port(b.home),"course",t("Plot a course"),{"dest":b.home})
	else:
		command(pc,w,Shop.LOAD,o,port(o.dest),t("On the pier"),"cargo",t("Load the order"))
		command(pc,w,Shop.SEND,o,pilot,port(o.dest),"ship",t("Call the pilot"))


static func _receipt(pc, b: Dictionary, firm := false) -> void:
	if not b.has("receipt"): return
	var r: Dictionary = b.receipt
	var heading := t("Client’s receipt") if firm else t("Signed delivery")
	var route := port(b.home) + " → " + port(r.dest)
	var reward := Shop.Income.result(b, not firm)
	entry(pc,OWNER if firm else RECEIPT,heading,route,price(reward),"list","",{"receipt":r.duplicate(true),"source":b.home,"reward":reward})


static func comparison(pc, company := false) -> void:
	var label := t("Wayfarer or Bison C6?")
	var state := t("Bison C6 · %s at the shipyard") % price(Shop.Fleet.MODELS[Shop.Fleet.INDUSTRIAL].price)
	if Shop.Fleet.owned(pc.ship.store,Shop.Fleet.INDUSTRIAL):
		state = Shop.Fleet.MODELS[pc.ship.store.model].title + " · " + t(Shop.Fleet.MODELS[pc.ship.store.model].role)
	entry(pc,FLEET_CHART if company else CHART,label,state,t("Want to take a flight while your pilot works? You’ll need another hull. Fuel, cargo, fittings and repairs stay with each ship. Your bag goes with you."),"ship")


static func populate(pc) -> void:
	var w = pc.ship.flight.avionics.world
	var shop = w.workshop
	if not Log.available(pc.ship): return
	var site: int = pc.local_port()
	var b: Dictionary = shop.book
	if not b.is_empty(): _current(pc,w,b,site)
	_receipt(pc,b)
	if shop.between_orders() and beside(pc.ship,site) and shop.office(w,site):
		var offers: Array = shop.orders(w,site)
		var first: int = pc.items.size()
		if offers.is_empty():
			entry(pc,SHELF,worker(site,"hand"),t("Packing bench"),income("The pier has no paid shifts right now."),"work")
		for o: Dictionary in offers:
			var label := t("Orders for %s") % port(o.dest)
			var product: String = L.t(w.districts[site].product,"dock")
			var note: String = "%s ×%d" % [product,o.units]
			command(pc,w,Shop.CARRY,o,label,note,"cargo",t("Pack and load"))
			command(pc,w,Shop.CREW,o,label,note,"ship",t("Pack and dispatch"))
		var open := false
		for i in range(first, pc.items.size()):
			if pc.items[i].data.has("op") and pc.items[i].why.is_empty():
				open = true
				break
		if not open:
			var lead: Dictionary = shop.nearby(w,site)
			if not lead.is_empty():
				entry(pc,NAV,port(lead.dest),income("Packing work at %s · %d cr") % [port(lead.dest),lead.reward],
					income("You can pack at the next pier. Check the order when you arrive."),"course",t("Plot a course"),lead)
	_receipt(pc,w.company.book,true)


static func terms(pc, row: Dictionary) -> Dictionary:
	if pc.page != pc.COMPANY or not row.has("outside_work") or not row.data.has("op"): return {}
	var d: Dictionary = row.data
	var w = pc.ship.flight.avionics.world
	if not _blocked(pc,w,d.op).is_empty() or d.offer.is_empty() or d.cash != w.captain_credits: return {}
	if d.session != pc.ship.store.pilot.get_instance_id(): return {}
	if pc.terminal >= 0 and pc.local_port()!=pc.terminal: return {}
	if pc.access.device!="" and not pc.access.valid(pc.ship): return {}
	if d.offer != w.workshop.terms_for(w,d.op,pc.local_port(),d.dest): return {}
	return d


static func confirm(pc, approved: Dictionary) -> void:
	if not pc.visible or not pc.sheet.visible or not pc.desk.themed or pc.papers.visible: return
	if pc.index < 0 or pc.index >= pc.items.size() or approved.is_empty(): return
	var h = pc.ship
	var w = h.flight.avionics.world
	var live := terms(pc,pc.items[pc.index])
	if live != approved:
		pc.business.refresh_selection()
		h.notify(t("The order has changed. Check the waybill again."))
		return
	var saved: Dictionary = w.snapshot()
	var pending: bool = w.workshop.dirty
	var ship_log: bool = w.siskin.dirty
	var changed: bool = w.workshop.apply(w,pc.local_port(),approved.offer)
	if not changed or not preload("../yard_work/desk.gd").save_campaign(h):
		w.restore(saved)
		w.workshop.dirty = pending
		w.siskin.dirty = ship_log
		pc.business.refresh_selection()
		h.notify(t("Couldn’t save this order. Stock and funds are unchanged.") if changed else t("The order has changed. Check the waybill again."))
		return
	pc.index=0
	pc.refresh()
