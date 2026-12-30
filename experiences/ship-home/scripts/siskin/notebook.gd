# SPDX-License-Identifier: GPL-3.0-or-later
extends RefCounted
## One case across the scanner, dispatch, EVA and the arrivals desk.
const Ship = preload("incident.gd")
const KEY := "return-flight/siskin"
const Refit = Ship.Refit
const Report = preload("../yard_work/report.gd")
const R = Ship.R


static func t(line: String) -> String:
	return Ship.text(line)


static func available(h) -> bool:
	return h.profile != "" and h.store.owner == h.profile and is_instance_valid(h.store.pilot) \
		and h.store.pilot.profile == h.profile and not h.crew.bridge.guest and not h.flight.remote_helm \
		and not h.crew.seat


static func sailed(h) -> void:
	var a = h.flight.avionics
	if a.sector != 0 or h.flight.berth != 1 or a.world.siskin.met(): return
	if h.day.trial.active() or not available(h) or not h.store.writable: return
	var prev: Dictionary = a.world.snapshot()
	if not a.world.siskin.meet(a.world): return
	if not h.store.save(h.rows):
		a.world.restore(prev)
		h.store.region_state = prev
		h.notify(t("Radio log could not be saved."))
		return
	h.notify(t("Siskin here. Go ahead, Captain. At this rate we’ll still be loading letters when you get to Lantern."))


# The world can cross a service boundary without a screen or a contract
# button. A normal successful save also drains this flag via store.saved.
static func checkpoint(h, waybill := false) -> void:
	var w = h.flight.avionics.world
	var c = w.workshop if waybill else w.siskin
	if not c.dirty or w.now < c.retry_at or not available(h) or h.store.pilot.world != w: return
	if not h.store.writable or h.day.trial.active() or h.frontier.active or h.harbour.active: return
	if not h.store.save(h.rows):
		if c.retry_at == 0:
			h.notify(preload("../game_language.gd").t("Couldn’t save the waybill. I’ll try again.","workrooms") if waybill else t("Radio log could not be saved."))
		c.retry_at = w.now + w.SERVICE_TIME


static func complete(w) -> bool:
	var b: Dictionary = w.siskin.book
	return b.has("landed") and b.has("recorder")


static func archive(w) -> bool:
	# Landing the people closes the rescue. The freight and the tug have their own clock.
	return complete(w)


static func chapter(w) -> String:
	var c = w.siskin
	var b: Dictionary = c.book
	if not b.has("lost"): return "post"
	if c.taking_home(): return "aboard"
	if b.has("docked") and not b.has("recorder"): return "ashore"
	if b.has("landed"): return "home"
	if c.towing(): return "tow"
	if b.crew == "service": return "service"
	if not c.known(): return "search"
	return "evac"


static func row(h, past := false) -> Dictionary:
	if not available(h): return {}
	var w = h.flight.avionics.world
	if not w.siskin.met() or archive(w) != past: return {}
	var b: Dictionary = w.siskin.book
	var stage := chapter(w)
	var goal := -1
	var ink := "post"
	var contact := ""
	var tip := ""
	var note := ""
	var lead := ""
	match stage:
		"post":
			contact = t("Enno")
			tip = t("Siskin · Echo Orchard → Lantern")
			note = t("“We carry the island mail. Every time we’re late, Veika blames the love letters. Says people ought to write in pencil.”")
			lead = t("The station is expecting %d crates of provisions.") % b.units if b.units else t("Just the mail this time.")
		"search":
			ink = "lost"
			goal = Ship.YARD
			contact = t("Last call from Echo Orchard")
			tip = t("Find Siskin · Radio or dispatch")
			note = t("Enno should have called in by now. Every so often a weak carrier breaks through near the orchard. Could be his emergency set.")
			lead = t("I can tune in on the bridge or ask Sola at Lantern Station for a fix.")
			if not w.devices.online("radio-scanner"):
				lead = t("The scanner has no board. Sola at Lantern Station can give me a fix.")
		"evac":
			ink = "lost"
			goal = R.SISKIN
			contact = t("Aboard Siskin")
			tip = t("Reach the airlock · Spacewalk")
			note = t("Enno and Veika can’t get the pod open. The last thing I heard was Enno shouting a warning about the live panel.")
			if not b.has("decoded") and b.step == 0: note = t("I have Siskin’s position, but the crew aren’t answering. I’ll have to see for myself what’s happened aboard.")
			lead = t("I’ll need a suit to get through the airlock. If the feed’s burnt out I want a look at it before I touch a switch.")
			if b.step == 1:
				lead = t("The casing has melted through. I can cut power to the damaged line at the switchboard.")
			elif b.step == 2:
				lead = t("The breaker is open. Now I can use the Mender to bridge the reserve battery without taking a shock.")
			elif b.step >= 3:
				note = t("The emergency circuit will run the pod, but it won’t get Siskin home. That job needs a shipyard.")
				lead = t("The pod has power again. I can reach it and the recorder through the shaft to the upper deck.")
				if b.step == 4: lead = t("The lock has power. I can take both of them aboard or call the rescuers on the radio beside the pod.")
		"aboard":
			ink = "evac"
			goal = Ship.YARD
			contact = t("Enno and Veika")
			tip = t("Two aboard · Dock at Lantern")
			note = t("The two of them are safe in my cabin. A medic is waiting for us at Lantern Station.")
		"service", "tow":
			ink = "home"
			goal = Ship.YARD
			contact = t("Rescue service")
			tip = t("Lantern Station · Rescue berth")
			note = t("The rescue crew has the pod. They’ll bring both of them to Lantern Station.")
			if b.has("landed"): note = t("Enno and Veika are ashore. The tug is bringing Siskin in.")
			if not b.has("recorder"): lead = t("Sola will have the recorder when the tow comes in.")
		"ashore":
			ink = "home"
			goal = Ship.YARD
			tip = t("Lantern · Ask Sola for the log")
			contact = t("Back at the station")
			note = t("The rescue crew beat me to it. Enno and Veika are safe. Sola has their flight recorder.")
			lead = t("There was another voice on that channel. Whose?")
		"home":
			ink = "home"
			tip = t("Two safe at Lantern Station")
			contact = t("Flight recorder")
			if b.crew == "landed": note = t("I brought Enno and Veika to the station. The medic met them at the lift.")
			else: note = t("The rescue crew brought Enno and Veika to Lantern. They both made it.")
	if b.has("recorder") and stage in ["home", "aboard", "tow", "service"]:
		lead = t("Right after the ticket punch, someone calls out a seat by the left window. Whose voice was that on a two-person ship?")
	return {"key":KEY,"title":t("Radio Silence"),"art":"siskin","ink":ink,"siskin":true,"stage":stage,
		"goal":goal,"pay":0,"tip":tip,"steps":[[tip,past]],"drop":"","locked":"","contact":contact,
		"note":note,"lead":lead,"pilot":h.profile,"session":h.store.pilot.get_instance_id(),
		"stamp":b.duplicate(true),"pin":h.store.tracked_job}


static func repair(h, past := false) -> Dictionary:
	if not available(h): return {}
	var w = h.flight.avionics.world
	if not complete(w) or w.siskin.released() != past: return {}
	var detail := Report.describe(w)
	return {"key":Refit.KEY,"title":Report.t("The Price of Delivery"),"art":"siskin","ink":"line" if past else "repair",
		"siskin":true,"refit":true,"stage":detail.state,"goal":-1 if past else Ship.YARD,
		"pay":0,"tip":detail.tip,"steps":[[detail.tip,past]],"drop":"","locked":"",
		"contact":detail.contact,"note":detail.note,"lead":detail.lead,"footer":detail.footer,
		"pilot":h.profile,"session":h.store.pilot.get_instance_id(),
		"stamp":w.siskin.book.duplicate(true),"pin":h.store.tracked_job}


static func append_pages(book) -> void:
	if book.tab == book.LATER: return
	var entry := row(book.ship, book.archive)
	if not entry.is_empty(): book.pages.append(entry)
	var order := repair(book.ship, book.archive)
	if not order.is_empty(): book.pages.append(order)


static func current(h, page: Dictionary) -> bool:
	return available(h) and page.key in [KEY, Refit.KEY] and page.pilot == h.profile and page.session == h.store.pilot.get_instance_id() \
		and page.stamp == h.flight.avionics.world.siskin.book


static func act(book, page: Dictionary, slot: int) -> bool:
	var h = book.ship
	var fresh: bool = current(h, page) and (repair(h) if page.key == Refit.KEY else row(h)).get("goal", -2) == page.goal
	return preload("../journal_route.gd").act(book, page, slot, fresh)


static func notes(book, page: Dictionary) -> void:
	book.text(Vector2(693,166),page.contact,27,book.INK,436)
	book.Paper.lines(book,Rect2(693,186,436,127),page.note,22,book.INK)
	book.draw_dashed_line(Vector2(693,326),Vector2(1125,326),book.Paper.LINE,2.,6.)
	book.Paper.lines(book,Rect2(693,342,436,127),page.lead,21,book.TEAL)
	if book.message != "": book.Paper.lines(book,Rect2(693,468,436,62),book.message,18,book.PLUM)
	elif page.get("footer", "") != "":
		book.text(Vector2(693,499),page.footer,18,book.PLUM,430)
	elif not page.stamp.get("lot","").is_empty():
		book.text(Vector2(693,499),t("Waybill %s") % str(page.stamp.lot).to_upper(),18,book.PLUM,430)
