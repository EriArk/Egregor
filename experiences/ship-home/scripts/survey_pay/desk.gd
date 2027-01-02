# SPDX-License-Identifier: GPL-3.0-or-later
extends RefCounted
## One action for the research desk and the dispatch board. Both read the
## same signed price as the journal. Re-check the selected chart on use.
const Terms = preload("terms.gd")

static func owner(h) -> bool:
	return h.store.writable and not h.crew.bridge.guest and not h.flight.remote_helm \
		and h.store.pilot != null and h.store.pilot.active() and h.store.pilot.profile == h.profile \
		and h.store.pilot.world == h.flight.avionics.world

static func list_jobs(pc) -> void:
	var a = pc.ship.flight.avionics
	var book = a.world.survey
	var site: int = pc.freight_port()
	for id: int in book.BRIEFS:
		var brief: Array = book.BRIEFS[id]
		if book.reports.has(str(id)) or (book.active != id and (book.active >= 0 or site != brief[0])):
			continue
		var tip: String = pc.desk.t(brief[2])
		var office: String = a.CATALOG[brief[0]].name
		var detail := tip + "\n" + Terms.t("Map 20 of 25 cells. Return to %s.") % office
		detail += "\n" + pc.desk.t("%d–%d m") % [book.MIN_ALT, book.MAX_ALT] + " · " + Terms.t("Sensors on · Normal thrust")
		var status: String = pc.desk.t("Commission available")
		var count: int = book.surveyed(book.progress(id))
		if book.active == id:
			status = pc.desk.t("Ready to file") if book.ready() else pc.desk.t("%d / %d cells") % [count, book.SIDE * book.SIDE]
		elif book.deferred.has(str(id)):
			status = pc.desk.t("Resume   ·   %d / %d cells") % [count, book.SIDE * book.SIDE]
		if book.active != id and not book.funded(id):
			status = Terms.t("Check back later")
		pc.add_entry(pc.desk.t(brief[1]) + " · " + a.CATALOG[id].name, status, detail, "sounding-" + str(id))
		pc.items.back().survey_offer = book.quote(id)
		pc.items.back().survey_pilot = pc.ship.store.pilot.get_instance_id() if pc.ship.store.pilot else 0

static func select(pc, row: Dictionary) -> void:
	var book = pc.ship.flight.avionics.world.survey
	var id := int(row.id.trim_prefix("sounding-"))
	var local: bool = owner(pc.ship) and not pc.visiting()
	if local:
		book.watch(pc, id)
	pc.action.show()
	pc.action.disabled = not local or row.get("survey_offer") != book.quote(id)
	if book.active == id and not (book.ready() and pc.freight_port() == book.BRIEFS[id][0]):
		pc.action.text = pc.desk.t("Open journal")
		pc.action.disabled = false
		return
	pc.action.text = pc.desk.t("File chart") if book.active == id else (
		Terms.t("Resume survey") if book.deferred.has(str(id)) else pc.desk.t("Accept"))
	if not book.funded(id):
		pc.action.disabled = true
		pc.notice.text = Terms.t("Check back later. Your chart is safe.") if book.progress(id) else Terms.t("Check back later")

static func change(h, op: String, id: int, site: int, write: Callable) -> bool:
	if not owner(h):
		return false
	var old_region: Dictionary = h.store.region_state
	var systems: Dictionary = h.store.systems
	if h.flight.avionics.world.survey.commit(op, id, site, write):
		return true
	h.store.region_state = old_region
	h.store.systems = systems
	return false

static func activate(pc, id: int) -> void:
	var h = pc.ship
	var book = h.flight.avionics.world.survey
	if pc.index < 0 or pc.index >= pc.items.size() or not book.BRIEFS.has(id):
		return
	var row: Dictionary = pc.items[pc.index]
	if row.id != "sounding-" + str(id) or not row.has("survey_offer") or row.survey_offer != book.quote(id) \
			or not h.store.pilot or row.get("survey_pilot") != h.store.pilot.get_instance_id():
		pc.refresh()
		pc.notice.text = pc.desk.t("Commission unavailable")
		return
	var site: int = pc.freight_port()
	var filing: bool = book.active == id
	if filing and not (book.ready() and site == book.BRIEFS[id][0]):
		h.menu.desk_journal("chart/" + str(id))
		return
	if not owner(h) or pc.visiting() or site != book.BRIEFS[id][0] or not book.funded(id):
		pc.notice.text = Terms.t("Check back later. Your chart is safe.") if filing else pc.desk.t("Commission unavailable")
		return
	var deed = pc.Deeds.watch(h, "survey", id)
	var write := Callable(pc, "save_order").bind(-1, deed)
	if not change(h, "file" if filing else "take", id, site, write):
		pc.refresh()
		pc.notice.text = Terms.t("Could not save. Try again.")
		return
	pc.refresh()
	if filing:
		pc.notice.text = pc.desk.t("Chart filed   ·   +%d credits") % book.paid(id) + "\n" + pc.desk.t(book.BRIEFS[id][3])
	else:
		var chosen: int = pc.items.find_custom(func(item): return item.id == "sounding-" + str(id))
		if chosen >= 0:
			pc.select(chosen)
		pc.notice.text = pc.desk.t("Survey accepted  ·  Start → Journal")

static func later(h, id: int, op: String) -> String:
	var book = h.flight.avionics.world.survey
	if not owner(h) or not book.deferred.has(str(id)) or op not in ["resume", "cancel"]:
		return Terms.t("Check the chart again.")
	if op == "resume":
		if book.active >= 0:
			return Terms.t("Set aside your current chart first.")
		if not book.funded(id):
			return Terms.t("Check back later. Your chart is safe.")
	elif book.reserved(id) == 0:
		return Terms.t("Check the chart again.")
	var write := Callable(h.store, "save").bind(h.rows)
	return "" if change(h, op, id, book.BRIEFS[id][0], write) else Terms.t("Could not save. Try again.")
