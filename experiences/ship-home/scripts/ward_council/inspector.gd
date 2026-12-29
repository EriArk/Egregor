# SPDX-License-Identifier: GPL-3.0-or-later
extends "notice.gd"
## Contents of the shop's existing right-hand page. Selection, hint strip,
## clipping, hit regions, Back and confirmation stay with FrontierPanel.
const Paper = preload("../world_paper.gd")
const Sheet = preload("../fares/choice_sheet.gd")
const AREA := Paper.INSPECTOR


static func _line(c: Control, y: float, h: float, text: String, px: int, ink: Color) -> void:
	Sheet.words(c, Rect2(AREA.position.x, y, AREA.size.x, h), text, px, ink, 850, HORIZONTAL_ALIGNMENT_CENTER)


static func _gauge(c: Control, data: Dictionary, index: int) -> void:
	var active: bool = index == data.shift
	var y := 306.0 + 74.0 * index
	var count: int = data.escorts[index]
	var need: int = data.requests[index]
	var span := AREA.size.x - 34.0
	var at := Vector2(AREA.position.x + 17.0, y)
	if active:
		Paper.pill(c, Rect2(at - Vector2(17, 2), Vector2(AREA.size.x, 68)), Paper.FERN)
	var ink := Paper.HEAD if active else Paper.MUTED
	var label := shift(index)
	if active:
		label += " · " + t("Now")
	Paper.print_at(c, at + Vector2.DOWN * 27.0, label, span - 104.0, 20, ink)
	Paper.print_at(c, at + Vector2.DOWN * 27.0, "%d / %d" % [count, need], span, 20, ink, HORIZONTAL_ALIGNMENT_RIGHT)
	var bar := Rect2(at + Vector2.DOWN * 40.0, Vector2(span, 10))
	Paper.pill(c, bar, Paper.RULE)
	bar.size.x *= float(count) / need
	Paper.pill(c, bar, Paper.GOLD if index == 0 else Paper.SEA)


static func paint(c: Control, v, row: Array) -> void:
	var book = v.ship.store.frontier
	var clock: int = v.ship.flight.avionics.world.now
	var pilot = v.ship.store.pilot
	if not pilot or not book.council.valid_for(pilot, clock) or not book.at_site(v.ship, v.id):
		return
	var data: Dictionary = v.ward.reading(v)
	var time := Watch.timetable(v.entry, clock, data)
	var order: Dictionary = row[2].get("offer", row[2].get("order", book.council.pending))
	var job: int = row[2].get("job", order.get("job", -1))
	Paper.page_heading(c, AREA, "friends", resident(v.id), true)
	var caption: String = t(JOBS[job]) if job >= 0 else t("Village escorts")
	if row[0] == "ward_group":
		caption = Career.stage_title(row[2].track, pilot.career.stage(row[2].track))
	if not order.is_empty() and order.peer >= 0:
		caption += "\n" + book.address(order.peer if v.id == order.home else order.home)
	_line(c, 188, 66, caption, 25, Paper.HEAD)
	_line(c, 257, 43, t("Escorted groups / requests"), 19, Paper.MUTED)
	for i in 2:
		_gauge(c, data, i)
	_line(c, 454, 42, t("Next departure in %d s") % time.next, 20, Paper.INK)
	var note := t("Support from neighbours · %d") % data.shared
	if job >= 0:
		var track_id := Watch.track(job)
		var career = pilot.career
		var score: int = career.score(track_id)
		var step := Career.Catalog.level(score)
		var threshold: int = Career.Catalog.STEPS[mini(step, Career.Catalog.STEPS.size() - 1)]
		note = Career.career_name(track_id) + " · %d / %d" % [score, threshold]
	if row[0] in ["ward_step", "ward_apply"] and not row[2].get("cancel", false):
		var preview := order.duplicate()
		if preview.step == 0:
			preview.choice = row[2].option
		var word: int = book.council.word(order.home)
		var final := Watch.installed(preview, word, book.council.word(order.peer))
		var target := final.y if v.id == order.peer else final.x
		var after: Vector2i = v.ward.reading(v, target).escorts
		var gain: Vector2i = after - data.escorts
		note = t("After handoff · Evening +%d · Morning +%d") % [gain.x, gain.y]
	Paper.pill(c, Paper.ACTION, Paper.SOFT)
	Sheet.words(c, Paper.ACTION.grow_individual(-18, 0, -18, 0), note, 19, Paper.HEAD, 900, HORIZONTAL_ALIGNMENT_CENTER)
