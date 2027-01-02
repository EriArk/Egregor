# SPDX-License-Identifier: GPL-3.0-or-later
extends RefCounted
## Rows in the existing passenger lounge. The ticket and cash code never
## sees these as fare offers. ServicesPaper owns the second input and Back.
const Orders = preload("orders.gd")
const Rates = Orders.Rates
const R = Orders.R
const LOG := "watch-history"
const TERMS := "No pay or penalties. The watch ends if you reload a save, enter the Atlas, take another job, lose the helm or session, or use autopilot."
const LIMITS := "One flight. Reloading, autopilot, leaving the helm or taking another job cancels the watch."


static func _here(pc) -> bool:
	var h = pc.ship
	var site: int = pc.local_port()
	return pc.page == pc.LOUNGE and not pc.visiting() and site >= 0 and pc.freight_port() == site \
		and h.flight.berth == h.store.berth and (pc.terminal < 0 or pc.terminal == site) \
		and not Orders.Identity.local(h).is_empty() and h.store.pilot.course.graduated \
		and Orders.Duty.current(h.flight.avionics.world) == h.store.pilot.career


static func _bonus(rate: Dictionary) -> String:
	if rate.is_empty() or rate.max <= rate.base:
		return ""
	return Rates.t("Bonus +%d cr for a precise manual landing with no new hull damage.") % (rate.max - rate.base)


static func _terms(row: Dictionary) -> String:
	if row.data.rate.is_empty():
		return Orders.t(TERMS)
	# ServicesPaper covers the list during review. Keep the quoted amount
	# and cancellation terms together there, without pricing a second time.
	var lines := PackedStringArray([row.measure])
	var bonus := _bonus(row.data.rate)
	if not bonus.is_empty():
		lines.append(bonus)
	lines.append(Rates.t(LIMITS))
	return "\n".join(lines)


static func _approach(job: String) -> String:
	if job == Rates.RESCUE:
		return Rates.t("Use communications within 850 m. Close to 50 m at 5 m/s or less to take both aboard.")
	if Orders.jobs[job].has("quiet"):
		var risk := Orders.t("Missile fire. Approach within 400 m with sensors on and cruise off.")
		if job == "convoy_protected":
			risk += " " + Orders.t("Evade or intercept a missile, or disable Jackal.")
		return risk
	return Orders.t("For each bearing, select the contact and point the bow at it. Close by 20 m within the speed and range limits shown.")


static func _ticket(h, job: String) -> Dictionary:
	var run = h.flight.deeds.watch
	return {"key": job, "rate": Rates.quote(job), "crew": run.job, "model": h.flight.hull_type, "stamp": Orders.Identity.local(h)}


static func _block(h, job: String) -> String:
	var current: String = h.flight.deeds.watch.job
	if current == job:
		return ""
	if current != "":
		return Orders.t("Release your current crew before taking another watch.")
	return Orders.available(h, job)


static func rows(pc) -> void:
	if not _here(pc):
		return
	var h = pc.ship
	var w = h.flight.avionics.world
	var done := []
	for key: String in Orders.jobs:
		var line: Dictionary = Orders.jobs[key]
		if w.record.marks.has(Orders.PREFIX + key):
			done.append(key)
		if not Orders.offered(w, key):
			continue
		if line.path.front() != pc.local_port():
			continue
		var blocked := _block(h, key)
		var measure := blocked
		var ticket := _ticket(h, key)
		if blocked == "" and not ticket.rate.is_empty():
			measure = Rates.t("On completion · %d cr") % ticket.rate.base
		elif blocked == "":
			var track := Orders.track(key)
			var stage: int = Orders.Duty.Career.Catalog.WORK[track].keys().find(key)
			measure = Orders.Duty.Career.stage_title(track, stage)
		var text := Orders.task(key)
		if ticket.rate.is_empty():
			text += " " + Orders.t(TERMS)
		pc.add_entry(Orders.title(key), measure, text, "watch-" + key)
		pc.items.back().merge({"watch": key, "data": ticket, "blocked": blocked})
	if not done.is_empty():
		done.sort_custom(func(a, b): return w.record.marks[Orders.PREFIX + a] > w.record.marks[Orders.PREFIX + b])
		pc.add_entry(Orders.t("Port watches"), "%d / %d" % [done.size(), Orders.jobs.size()], "", LOG)
		pc.items.back().merge({"watch": "", "history": done})


static func button(pc, row: Dictionary) -> void:
	if row.id == LOG:
		pc.action.hide()
		return
	pc.action.show()
	pc.action.disabled = false
	if row.blocked != "":
		pc.action.text = Orders.t("Check again")
	elif row.data.crew == row.watch:
		pc.action.text = Orders.t("Release crew")
	elif pc.confirmation.has("watch"):
		pc.action.text = Orders.t("Take the watch")
		pc.notice.text = _terms(row)
	else:
		pc.action.text = Orders.t("Review watch")


static func _refresh(pc, id: String) -> void:
	pc.confirmation.clear()
	pc.refresh()
	var index: int = pc.items.find_custom(func(item): return item.id == id)
	if index >= 0:
		pc.select(index)


static func act(pc, row: Dictionary) -> void:
	if not pc.visible or not _here(pc) or pc.index < 0 or pc.index >= pc.items.size() \
			or pc.items[pc.index] != row or not Orders.jobs.has(row.watch):
		return
	var h = pc.ship
	var key: String = row.watch
	var run = h.flight.deeds.watch
	if row.id != "watch-" + key or pc.local_port() != Orders.jobs[key].path.front() \
			or row.data != _ticket(h, key) or row.blocked != "" or _block(h, key) != "":
		_refresh(pc, row.id)
		return
	if run.job == key:
		run.clear()
	elif pc.confirmation.is_empty():
		pc.confirmation = {"watch": row.data.duplicate(true)}
		pc.draw_selection()
		return
	elif pc.confirmation.get("watch") != row.data or not run.book(h, key):
		_refresh(pc, row.id)
		return
	h._sync_service_deck()
	_refresh(pc, row.id)


static func preview(pc, row: Dictionary) -> Array:
	if row.watch == "" or row.blocked != "":
		return []
	return pc.ship.flight.deeds.watch.group(pc.ship.flight.avionics.world, row.watch)


static func spoken(row: Dictionary) -> String:
	return "  ".join([row.name, row.body, _approach(row.watch), _terms(row)])


static func tile(panel, i: int, row: Dictionary) -> void:
	var penned: bool = row.watch == "" or row.data.crew == row.watch
	var tint: Color = panel.P.BLUE if penned else panel.P.LILAC
	var badge := "✓" if penned else "—" if row.blocked != "" else ""
	var sub: String = "" if row.get("blocked", "") != "" else row.measure
	panel.tile(i, row.name, sub, "list" if row.watch == "" else "ship", tint, panel.PLUM, badge)


static func paint(panel, row: Dictionary) -> void:
	var paper = panel.P
	panel.heading(row.name, "ship", paper.LILAC, panel.PLUM)
	if row.id == LOG:
		var w = panel.pc.ship.flight.avionics.world
		var y := 218
		var until := 0
		for key: String in row.history:
			var line: Dictionary = Orders.jobs[key]
			if line.has("quiet"):
				until = maxi(until, w.record.marks[Orders.PREFIX + key] + line.quiet)
			paper.print_at(panel, Vector2(780, y), Orders.title(key), 211, 19, paper.DARK)
			paper.print_at(panel, Vector2(999, y), R.CONTACTS[line.path.back()].name, 182, 18, paper.HEAD, 2)
			y += 35
		var remaining: int = mini(until, w.pirate_quiet_until) - w.now
		if remaining > 0:
			panel.centered(980, 586, Orders.t("Freight protected for %d s") % remaining, 398, 20, paper.HEAD)
		return
	var plan: Dictionary = Orders.jobs[row.watch]
	var stops := PackedStringArray()
	for id: int in plan.path:
		stops.append(R.CONTACTS[id].name)
	panel.box(Rect2(780, 197, 401, 75), paper.PAPER, paper.RULE, 20)
	paper.lines(panel, Rect2(796, 203, 369, 63), " → ".join(stops), 19, paper.HEAD)
	paper.lines(panel, Rect2(780, 278, 401, 90), Orders.task(row.watch), 21, paper.DARK)
	paper.lines(panel, Rect2(780, 370, 401, 87), _approach(row.watch), 19, panel.OCEAN)
	var note: String = row.blocked
	if note == "":
		if row.data.rate.is_empty():
			note = Orders.t("Crew aboard · one departure") if row.data.crew == row.watch else Orders.outcome(row.watch)
		elif not panel.pc.confirmation.has("watch"):
			note = _bonus(row.data.rate)
	if not note.is_empty():
		panel.divider(461)
		paper.lines(panel, Rect2(780, 466, 401, 64), note, 19, panel.RUST if row.blocked != "" else paper.HEAD)
