# SPDX-License-Identifier: GPL-3.0-or-later
extends RefCounted
## Rows in the existing passenger lounge. The ticket and cash code never
## sees these as fare offers. ServicesPaper owns the second input and Back.
const Orders = preload("orders.gd")
const R = Orders.R
const LOG := "watch-history"
const TERMS := "No pay or penalties. The watch ends if you reload a save, enter the Atlas, take another job, lose the helm or session, or use autopilot."
const LANE := "Jackal patrols Exchange–Kiln. Leave cruise and close to under 400 m. You can intercept or evade without firing. Shield hits don’t count."


static func _here(pc) -> bool:
	var h = pc.ship
	var site: int = pc.local_port()
	return pc.page == pc.LOUNGE and not pc.visiting() and site >= 0 and pc.freight_port() == site \
		and h.flight.berth == h.store.berth and (pc.terminal < 0 or pc.terminal == site) \
		and not Orders.Identity.local(h).is_empty() and h.store.pilot.course.graduated \
		and Orders.Duty.current(h.flight.avionics.world) == h.store.pilot.career


static func _ticket(h, job: String) -> Dictionary:
	var run = h.flight.deeds.watch
	return {"key": job, "crew": run.job, "model": h.flight.hull_type, "stamp": Orders.Identity.local(h)}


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
	for key: String in Orders.LINES:
		var line: Dictionary = Orders.LINES[key]
		if w.record.marks.has(Orders.PREFIX + key):
			done.append(key)
			continue
		if line.path.front() != pc.local_port():
			continue
		var track := Orders.track(key)
		var stage: int = Orders.Duty.Career.Catalog.WORK[track].keys().find(key)
		var blocked := _block(h, key)
		var measure := Orders.Duty.Career.stage_title(track, stage) if blocked == "" else blocked
		var text := Orders.t(line.task) + " " + Orders.t(TERMS)
		pc.add_entry(Orders.title(key), measure, text, "watch-" + key)
		pc.items.back().merge({"watch": key, "data": _ticket(h, key), "blocked": blocked})
	if not done.is_empty():
		done.sort_custom(func(a, b): return w.record.marks[Orders.PREFIX + a] > w.record.marks[Orders.PREFIX + b])
		pc.add_entry(Orders.t("Port watches"), "%d / %d" % [done.size(), Orders.LINES.size()], "", LOG)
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
		pc.notice.text = Orders.t(TERMS)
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
			or pc.items[pc.index] != row or not Orders.LINES.has(row.watch):
		return
	var h = pc.ship
	var key: String = row.watch
	var run = h.flight.deeds.watch
	if row.id != "watch-" + key or pc.local_port() != Orders.LINES[key].path.front() \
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


static func tile(panel, i: int, row: Dictionary) -> void:
	var penned: bool = row.watch == "" or row.data.crew == row.watch
	var tint: Color = panel.P.BLUE if penned else panel.P.LILAC
	var badge := "✓" if penned else "—" if row.blocked != "" else ""
	panel.tile(i, row.name, row.measure, "list" if row.watch == "" else "ship", tint, panel.PLUM, badge)


static func paint(panel, row: Dictionary) -> void:
	var paper = panel.P
	panel.heading(row.name, "ship", paper.LILAC, panel.PLUM)
	if row.id == LOG:
		var w = panel.pc.ship.flight.avionics.world
		var y := 218
		var until := 0
		for key: String in row.history:
			var line: Dictionary = Orders.LINES[key]
			if line.has("quiet"):
				until = maxi(until, w.record.marks[Orders.PREFIX + key] + line.quiet)
			paper.print_at(panel, Vector2(780, y), Orders.title(key), 211, 19, paper.DARK)
			paper.print_at(panel, Vector2(999, y), R.CONTACTS[line.path.back()].name, 182, 18, paper.HEAD, 2)
			y += 42
		var remaining: int = mini(until, w.pirate_quiet_until) - w.now
		if remaining > 0:
			panel.centered(980, 586, Orders.t("Freight protected for %d s") % remaining, 398, 20, paper.HEAD)
		return
	var plan: Dictionary = Orders.LINES[row.watch]
	var stops := PackedStringArray()
	for id: int in plan.path:
		stops.append(R.CONTACTS[id].name)
	panel.box(Rect2(780, 197, 401, 75), paper.PAPER, paper.RULE, 20)
	paper.lines(panel, Rect2(796, 203, 369, 63), " → ".join(stops), 19, paper.HEAD)
	paper.lines(panel, Rect2(780, 283, 401, 82), Orders.t(plan.task), 21, paper.DARK)
	var method := Orders.t(LANE) if plan.has("quiet") else Orders.t("For each bearing, select the contact and point the bow at it. Close by 20 m within the speed and range limits shown.")
	paper.lines(panel, Rect2(780, 369, 401, 88), method, 19, panel.OCEAN)
	var note: String = row.blocked
	if note == "":
		note = Orders.t("Crew aboard · one departure") if row.data.crew == row.watch else Orders.outcome(row.watch)
	panel.divider(465)
	paper.lines(panel, Rect2(780, 475, 401, 54), note, 19, panel.RUST if row.blocked != "" else paper.HEAD)
