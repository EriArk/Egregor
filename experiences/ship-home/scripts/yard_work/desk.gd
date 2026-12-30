# SPDX-License-Identifier: GPL-3.0-or-later
extends RefCounted
## One local campaign order. No account debit, transfer of a reserved
## component, or goods in the hold: the clerk sends the part to the slip.
const Logbook = preload("../siskin/notebook.gd")
const Report = Logbook.Report
const Work = Report.Work
const Paper = preload("../world_paper.gd")
const ID := "yard-refit"


static func entry(pc, w, site: int) -> void:
	if site != w.siskin.YARD or not w.siskin.met() or not Logbook.available(pc.ship): return
	if not Logbook.complete(w) and not w.siskin.secured(): return
	var d := Report.describe(w)
	pc.add_entry(Report.t("Siskin · Drive repair"), d.state, d.lead, ID)
	pc.items.back().symbol = "ship"


static func _blocked(pc, w) -> String:
	var h = pc.ship
	if pc.page != pc.LOCAL or not Logbook.available(h) or h.store.pilot.world != w \
			or not h.crew.bridge.personal_ship() or pc.visiting() or h.frontier.active or h.harbour.active \
			or pc.freight_port() != w.siskin.YARD or pc.local_port() != w.siskin.YARD \
			or (pc.terminal >= 0 and pc.terminal != pc.local_port()) \
			or (pc.access.device != "" and not pc.access.valid(h)):
		return Report.t("Dock your ship here to buy the kit.")
	if not h.store.writable or not w.devices.online() or not w.pending_debit.is_empty() \
			or pc.wallet.pending() or pc.workshop.busy or pc.captain_freight.writing:
		return Report.t("Another transfer is in progress.")
	return ""


static func _offer(pc, w) -> Dictionary:
	var offer := Work.quote(w, w.siskin.YARD)
	if offer.is_empty(): return {}
	return {"ticket": offer, "cash": w.captain_credits, "pilot": pc.ship.store.pilot.get_instance_id(),
		"profile": pc.ship.profile, "hull": pc.ship.store.model, "world": w.get_instance_id()}


static func terms(pc, row: Dictionary) -> Dictionary:
	var w = pc.ship.flight.avionics.world
	if not _blocked(pc, w).is_empty() or row.id != ID: return {}
	var live := _offer(pc, w)
	if live.is_empty() or live != row.get("refit") or live.cash < live.ticket.amount: return {}
	return live


static func button(pc, row: Dictionary) -> void:
	var w = pc.ship.flight.avionics.world
	pc.service_second = w.now
	row.line = Report.inventory(w)
	row.report = Report.describe(w, row.line)
	row.measure = row.report.state
	row.body = row.report.lead
	pc.figures.text = row.measure
	pc.description.text = row.body
	row.refit = {}
	row.reason = ""
	if not Work.waiting(w.siskin.book): return
	row.reason = _blocked(pc, w)
	if row.reason != "": return
	var offer := _offer(pc, w)
	if offer.is_empty(): return
	row.refit = offer
	var cost: int = offer.ticket.amount
	if offer.cash < cost: row.reason = Report.t("Not enough local credits. The yard can supply the part.")
	pc.action.show()
	pc.action.disabled = row.reason != ""
	pc.action.text = Report.t("Buy the kit · %d cr") % cost
	pc.notice.text = Report.t("One kit goes straight to Siskin. Your local balance will go from %d to %d cr. The crew can also wait for the yard to supply it.") % [offer.cash, offer.cash - cost] if not pc.action.disabled else row.reason


static func save_campaign(h) -> bool:
	var s = h.store
	var cache := [s.region_state, s.systems, s.suit, s.meadows, s.territories]
	if s.save(h.rows): return true
	s.region_state = cache[0]
	s.systems = cache[1]
	s.suit = cache[2]
	s.meadows = cache[3]
	s.territories = cache[4]
	return false


# Called only by ServicesPaper after reviewing the original ticket.
static func confirm(pc, approved: Dictionary) -> void:
	if not pc.visible or not pc.sheet.visible or not pc.desk.themed or pc.papers.visible: return
	if pc.index < 0 or pc.index >= pc.items.size() or pc.items[pc.index].id != ID: return
	var result := "changed"
	if not approved.is_empty() and terms(pc, pc.items[pc.index]) == approved:
		var w = pc.ship.flight.avionics.world
		result = Work.buy(w, w.siskin.YARD, approved.ticket, func(): return save_campaign(pc.ship))
	pc.refresh()
	var index: int = pc.items.find_custom(func(item): return item.id == ID)
	if index >= 0: pc.select(index)
	if result != "paid":
		pc.ship.notify(Report.t("Couldn’t save. You still have the money and the kit is back on the shelf.") if result == "save" else Report.t("The stock or price changed. Check the new ticket."))


static func draw(panel, w, row: Dictionary) -> void:
	panel.heading(row.name, "work")
	if not row.has("report"): return
	var d: Dictionary = row.report
	var k: Dictionary = w.siskin.book.get("kit", {})
	var legend := Report.t("Lantern shipyard")
	if k.size() and not w.siskin.released() and not w.siskin.taking_home():
		legend = Report.L.t("%d s", "landing") % maxi(0, k.at + Work.FIT - w.now)
	panel.heading_line(195, d.state, legend, Paper.FERN, Paper.HEAD)
	if k.is_empty():
		var line: Dictionary = row.line
		var stock := Report.t("%d free · %d reserved") % [line.free, line.reserved]
		panel.centered(981, 287, stock, 394, 22, Paper.DARK)
		panel.centered(981, 320, d.contact, 396, 20, Paper.HEAD)
		Paper.lines(panel, Rect2(780,340,401,105), d.lead, 21, Paper.DARK)
		if not row.refit.is_empty():
			panel.centered(981, 473, Report.t("Local balance · %d cr") % row.refit.cash, 395, 21, Paper.HEAD)
		var hint: String = row.reason
		if hint == "": hint = Report.t("Wait for the yard to supply a part at no cost.") if not row.refit.is_empty() else d.footer
		Paper.lines(panel, Rect2(780,482,401,52), hint, 19, Paper.MUTED if row.reason == "" else Paper.ROSE)
		return
	panel.centered(981, 288, d.contact, 395, 23, Paper.HEAD)
	var entries := Report.trace(k)
	if entries.is_empty():
		Paper.lines(panel, Rect2(780,308,401,121), d.note, 22, Paper.DARK)
	else:
		for i in entries.size():
			panel.centered(981, 325 + i * 33, entries[i], 397, 20, Paper.DARK)
	panel.draw_dashed_line(Vector2(780,446), Vector2(1181,446), Paper.RULE, 2., 7.)
	if w.siskin.book.has("voyage"):
		Paper.lines(panel, Rect2(780,454,401,109), d.lead, 21, Paper.HEAD)
		panel.centered(981, 589, d.footer, 397, 20, Paper.DARK)
	else:
		Paper.lines(panel, Rect2(780,466,401,128), d.lead, 22, Paper.HEAD)
