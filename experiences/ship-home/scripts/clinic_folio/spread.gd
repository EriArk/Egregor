# SPDX-License-Identifier: GPL-3.0-or-later
extends "grip_sheet.gd"
## A single spread. The review replaces the catalogue, leaving the original
## comparison visible. No floating confirmation, hints or status overlays.
const VISIBLE := Type.VISIBLE
const STRIP := Type.STRIP
const BODY := {"max_health": "Health", "max_energy": "Energy", "carry": "Carry load",
	"poise": "Poise", "max_mana": "Mana"}
const BODY_ICONS := ["sos", "charge", "cargo", "shield", "wand"]


static func slots(count: int) -> int:
	return clampi(count, 3, VISIBLE)


static func targets(pages: Pages, step: String, count: int, first: int, bench: Practical,
		follow_up := false) -> Dictionary:
	if step == "bench":
		return exam_targets(bench)
	if step == "grip":
		return grip_targets()
	var areas := {"back": P.BACK_HIT, "action": P.ACTION}
	if step != "browse":
		if step in ["review", "waiting"] or follow_up:
			areas.cancel = P.DECISION
		return areas
	var tag := P.face().get_string_size(pages.location(), 0, -1, 20).x
	var origin := Vector2(ceilf(P.HEADER.position.x + tag + 96), P.HEADER.get_center().y - P.TAB_HEIGHT * 0.5)
	var span := P.BACK.position.x - origin.x - 16
	for i: int in pages.tabs.size():
		areas["tab/" + str(i)] = P.tab_area(origin, span, pages.tabs.size(), i)
	for i: int in mini(count - first, VISIBLE):
		areas["row/" + str(i + first)] = P.list_area(i, slots(count))
	var y := P.DESCRIPTION.get_center().y - 28
	if first > 0:
		areas.previous = Rect2(L, y, 74, 56)
	if first + VISIBLE < count:
		areas.next = Rect2(P.DESCRIPTION.end.x - 74, y, 74, 56)
	return areas


func paint(canvas: Control, pages: Pages, ui: Dictionary, rows: Array, bench: Practical,
		review: Dictionary, retest: Retest = null, grip: Grip = null) -> void:
	_ui = ui
	_c = canvas
	elided.clear()
	P.spread(canvas, pages.location(), "", Card.t("Back"), ui.focus == "back", ui.hot == "back")
	Seal.fold(canvas)
	if ui.step == "bench":
		_draw_exam(bench)
	elif ui.step == "retest":
		_draw_retest(retest)
	elif ui.step == "grip":
		_draw_grip(grip)
	else:
		var item: Dictionary = rows[ui.index] if ui.step == "browse" else review.item
		if ui.step == "browse":
			_browser(pages, rows)
		else:
			_review(pages, review)
		_inspector(pages, item)
		_button("action", ui.verb, not ui.disabled and (ui.step != "result" or ui.targets.has("cancel")), ui.disabled)
	P.pill(canvas, P.FOOTER, P.HEAD)
	P.legend(canvas, ui.hints, STRIP)
	_c = null
	_ui = {}


func _browser(pages: Pages, rows: Array) -> void:
	for i: int in pages.tabs.size():
		var key := "tab/" + str(i)
		var area: Rect2 = _ui.targets[key]
		var ink := P.tab_pill(_c, area, _ui.tab == i, key == _ui.hot, key == _ui.focus)
		var tab: String = pages.tabs[i]
		P.Icons.draw(_c, Pages.ICONS[tab], area.position + Vector2(25, area.size.y * 0.5), 24, ink)
		_text(area.grow_individual(-46, 0, -12, 0), Pages.label(tab), 22, ink, 1, CENTER, 950)
	var icon: String = Pages.ICONS[pages.tabs[_ui.tab]]
	if _ui.page.contains("/"):
		icon = Card.SYMBOLS[_ui.page.get_slice("/", 1)]
	_heading(Pages.label(_ui.page), icon, true)
	for i: int in range(_ui.first, mini(_ui.first + VISIBLE, rows.size())):
		_draw_row(rows[i], i)
	if rows.size() < 3:
		_ladder(pages)
	_note(rows[_ui.index], rows.size())


func _draw_row(item: Dictionary, i: int) -> void:
	var key := "row/" + str(i)
	var r: Rect2 = _ui.targets[key]
	var chosen: bool = i == _ui.index
	var style := P.row_skin(chosen, _ui.focus == key, item.op == "" and not chosen)
	if _ui.hot == key and not chosen:
		style.bg_color = P.FERN
	_c.draw_style_box(style, r)
	var centre := Vector2(r.position.x + 35, r.get_center().y)
	Type._stamp(_c, item, centre, i)
	var end := r.end.x - 17
	if item.badge != "":
		end -= 87
		var badge := Rect2(end, centre.y - 18, 87, 36)
		P.pill(_c, badge, P.CREAM if chosen else P.LIGHTS[i % P.LIGHTS.size()])
		_text(badge.grow_individual(-5, 0, -5, 0), item.badge, 21, P.TONES[i % P.TONES.size()], 1, CENTER)
	elif item.op in ["open", "route"]:
		end -= 28
		P.Icons.draw(_c, "next", Vector2(end + 14, centre.y), 23, P.HEAD)
	var width := end - r.position.x - 74
	var x := r.position.x + 68
	_text(Rect2(x, centre.y - 30, width, 31), item.title, 23, P.INK, 1, HORIZONTAL_ALIGNMENT_LEFT, 950)
	_text(Rect2(x, centre.y + 1, width, 28), item.sub, 20, P.MUTED)


func _ladder(pages: Pages) -> void:
	var area := P.list_area(2)
	var y := area.get_center().y
	if _ui.count == 1:
		var band := P.list_area(1)
		_text(band, pages.status(), 25, P.HEAD, 1, CENTER)
	var step := area.size.x / Career.Catalog.LETTERS.size()
	_line(L + step * 0.5, y, W - step)
	for i: int in Career.Catalog.LETTERS.size():
		var at := Vector2(L + (i + 0.5) * step, y)
		Seal.medal(_c, at, 25, i, i <= pages.visit.rank)
		if pages.visit.rank >= 0 and i == pages.visit.applied:
			P.pill(_c, Rect2(at + Vector2(-15, 33), Vector2(30, 5)), P.SEA)


func _note(item: Dictionary, count: int) -> void:
	var area := P.DESCRIPTION
	var paged := count > VISIBLE
	if paged:
		area = area.grow_individual(-86, 0, -86, 0)
	for key: String in ["previous", "next"]:
		if not _ui.targets.has(key):
			continue
		var rect: Rect2 = _ui.targets[key]
		var ink := P.command(_c, rect, false, key == _ui.focus, key == _ui.hot, key == _ui.pressed)
		var dy := -6.0 if key == "previous" else 6.0
		var tip := rect.get_center() + Vector2(0, dy)
		_c.draw_polyline(PackedVector2Array([tip + Vector2(-12, -dy * 2), tip, tip + Vector2(12, -dy * 2)]),
			ink, 3, true)
	var note: String = _ui.message if _ui.message != "" else item.note
	var tint: Color = P.ROSE if _ui.message != "" or (item.op == "" and not item.earned) else P.HEAD
	_line(area.position.x, area.position.y, area.size.x)
	_text(Rect2(area.position, Vector2(area.size.x, 55 if paged else 84)), note, 21, tint, 2, CENTER)
	if paged:
		var track := Rect2(area.position.x + 5, area.position.y + 66, area.size.x - 112, 8)
		Type._meter(_c, track, float(_ui.index + 1) / count)
		_text(Rect2(track.end.x + 7, track.position.y - 11, 100, 31),
			"%d / %d" % [_ui.index + 1, count], 20, P.HEAD, 1, CENTER)


func _inspector(pages: Pages, item: Dictionary) -> void:
	_heading(item.heading, item.icon, false)
	match item.panel:
		"body": _body(item)
		"effect": _effect(item)
		"gate": _gate(pages)
		_: _facts(item.facts)
	if item.cost != "":
		var band := Rect2(R, 478, D, 45)
		P.pill(_c, band, P.FERN)
		_text(band.grow_individual(-11, 0, -11, 0), item.cost, 21, P.HEAD, 1, CENTER)


func _facts(facts: Array) -> void:
	var h := (P.ACTION.position.y - 13 - P.LIST_TOP) / maxi(2, facts.size())
	var y := P.LIST_TOP
	for fact: Array in facts:
		_line(R, y, D)
		_text(Rect2(R, y + 4, D, 31), fact[0], 20, P.MUTED, 1, HORIZONTAL_ALIGNMENT_LEFT, 850)
		_text(Rect2(R, y + 36, D, h - 41), fact[1], 23, P.INK, 2 if facts.size() >= 3 else 4)
		y += h


static func number(value: float) -> String:
	return String.num(value, 2)


func _body(item: Dictionary) -> void:
	var altered: bool = item.before != item.after
	_text(Rect2(R, 192, 197, 30), t("Measure"), 19, P.MUTED)
	if altered:
		_text(Rect2(R + 200, 192, 97, 30), t("Before"), 19, P.MUTED, 1, CENTER)
	_text(Rect2(R + 304, 192, 97, 30), t("After") if altered else t("Now"),
		19, P.MUTED, 1, CENTER)
	var i := 0
	for key: String in BODY:
		var y := 226 + i * 49
		var a := number(item.before[key])
		var b := number(item.after[key])
		_line(R, y, D)
		P.Icons.draw(_c, BODY_ICONS[i], Vector2(R + 17, y + 24), 23, P.TONES[i % 4])
		_text(Rect2(R + 40, y, 157, 47), t(BODY[key]), 21)
		if altered:
			_text(Rect2(R + 205, y, 79, 47), a, 23, P.MUTED, 1, CENTER)
			_text(Rect2(R + 285, y, 31, 47), "→" if a != b else "=", 23, P.MUTED, 1, CENTER)
		_text(Rect2(R + 315, y, 80, 47), b, 25, P.HEAD if a == b else P.TONES[2], 1, CENTER, 1000)
		i += 1


func _effect(item: Dictionary) -> void:
	_line(R, 194, D)
	_text(Rect2(R, 198, D, 35), t("Share of normal value"), 20, P.MUTED)
	var prior := Pages.percentage(1.0)
	var after := Pages.percentage(item.factor)
	var previous: bool = item.earned or _ui.step == "result"
	_text(Rect2(R, 237, D, 52), prior + "   →   " + after, 36, P.HEAD, 1, CENTER, 1000)
	var denominator := maxf(1.0, item.factor)
	var track := Rect2(R + 10, 297, D - 20, 9)
	P.pill(_c, Rect2(track.position, Vector2(track.size.x / denominator, 9)), Seal.BRASS)
	P.pill(_c, Rect2(track.position + Vector2(0, 14), Vector2(track.size.x * item.factor / denominator, 9)), P.SEA)
	var why := t("Smaller is better here.") if item.factor < 1.0 else t("Larger is better here.")
	if item.has("mana"):
		why = t("Mana") + "  ·  " + ("" if item.earned else number(item.mana[0]) + " → ") + number(item.mana[1])
	_text(Rect2(R, 325, D, 41), why, 21, P.MUTED, 1, CENTER)
	_line(R, 373, D)
	_text(Rect2(R, 380, D, 39), Career.career_name(item.id), 22, P.TONES[2])
	var rights := Card.t("Upgrades left · %d") % item.available
	if not previous and item.available > 0:
		rights += " → " + str(item.available - 1)
	_text(Rect2(R, 419, D, 45), rights, 21, P.INK)


func _gate(pages: Pages) -> void:
	var gate := pages.visit.gate
	var target: int = gate.target
	var title := Card.t("Next rank · %s") % Pages.rank(target) if target >= 0 else Career.rank_title(gate.rank)
	_text(Rect2(R, 198, D, 43), title, 25, P.TONES[2])
	if target >= 0:
		_text(Rect2(R, 244, D, 38), t("Best three · %s") % pages.leaders, 21, P.MUTED)
		for i: int in 2:
			var y := 292 + i * 62
			_text(Rect2(R, y, 235, 34), Card.t("Qualifying score" if i == 0 else "Major assignments"), 20)
			_text(Rect2(R + 237, y, D - 238, 34), pages.gate_numbers() if i == 0 else pages.major_numbers(),
				22, P.HEAD, 1, RIGHT)
			var total: float = gate.gate if i == 0 else gate.required
			var count: float = gate.score if i == 0 else gate.major.size()
			if total > 0.0:
				Type._meter(_c, Rect2(R, y + 42, D, 8), count / total)
		_text(Rect2(R, 418, D, 103), Pages.privileges(target), 21, P.HEAD, 4)
	else:
		Seal.medal(_c, Vector2(R + D * 0.5, 335), 65, gate.rank)
		_text(Rect2(R, 422, D, 96), Pages.reason(gate.reason), 21, P.HEAD, 3, CENTER)


func _review(pages: Pages, review: Dictionary) -> void:
	var done: bool = _ui.step == "result"
	var trial: bool = review.kind == "trial"
	var title := t("Submit the results?") if trial else t("Review your choice")
	if done:
		title = t("Body limits") if review.kind == "scan" else Card.t("Recorded")
	elif _ui.step == "waiting":
		title = t("Waiting for the centre…") if review.kind == "scan" else Card.t("Saving…")
	_heading(title, review.item.icon, true)
	var band := Rect2(L, 198, W, 131)
	var tone: Color = P.LILAC if trial else P.SOFT
	_c.draw_style_box(P.frame(tone, Color(Seal.BINDING, 0.2), 0, 0, 21), band)
	var centre := Vector2(L + 69, band.get_center().y)
	_emblem(centre, review, done)
	_text(Rect2(L + 140, 206, W - 156, 68), review.title, 26, P.HEAD, 2, HORIZONTAL_ALIGNMENT_LEFT, 1000)
	_text(Rect2(L + 140, 275, W - 156, 42), review.detail, 21, P.INK)
	var y := 336.0
	for i: int in review.lines.size():
		var line: String = review.lines[i]
		var at := Vector2(L + 15, y + 24)
		_c.draw_circle(at, 6.0, P.TONES[i], true, -1, true)
		_text(Rect2(L + 36, y, W - 40, 48), line, 21, P.INK, 2)
		y += 48
	_line(L, 481, W)
	var caption: String = review.amount if trial else (pages.due() if review.kind == "scan" else pages.status())
	_text(Rect2(L, 483, W, 43), caption, 22, P.HEAD, 1, CENTER)
	if _ui.targets.has("cancel"):
		_button("cancel", t("Later") if done else t("Cancel"), false, _ui.step == "waiting")
	else:
		Seal.gate(_c, P.DECISION.get_center(), 20, Seal.BRASS)


func _emblem(at: Vector2, review: Dictionary, done: bool) -> void:
	for i: int in 2:
		var color := Seal.BRASS if i == 0 else Seal.BINDING
		var tilt := 0.36 if i == 0 else -0.36
		var points := PackedVector2Array()
		for j: int in 49:
			var theta := TAU * j / 48.0
			points.append(at + Vector2(57 * cos(theta), 36 * sin(theta)).rotated(tilt))
		_c.draw_polyline(points, Color(color, 0.6), 1.9, true)
		_c.draw_circle(points[6 + 25 * i], 4.3, color, true, -1, true)
	if review.medal > -2:
		Seal.medal(_c, at, 34, review.medal, review.kind != "trial" or done)
	else:
		_c.draw_circle(at, 33, Seal.BINDING, true, -1, true)
		_c.draw_arc(at, 30, 0, TAU, 48, Seal.LIGHT, 1.5, true)
		P.Icons.draw(_c, review.item.icon, at, 35, P.CREAM)
