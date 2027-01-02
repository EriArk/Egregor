# SPDX-License-Identifier: GPL-3.0-or-later
extends RefCounted
## One layout in World Paper units, including all book and chart hits.
const P = preload("../world_paper.gd")
const Book = preload("../pilot_card/spread.gd")
const W = preload("words.gd")
const Card = W.Card
const SkyChart = preload("sky.gd")
const Island = preload("island.gd")
const VISIBLE := 4
const MAP := Rect2(99, 136, 587, 390)
const RIGHT := Rect2(780, 138, 401, 221)
const BROWSE := Rect2(780, 365, 401, 48)
const PRINT := Rect2(153, 280, Card.BODY.size.x, Card.BODY.size.y)
const ZOOM := Rect2(496, 544, 190, 49)
const TAB_ICONS := ["island","chart","work","course"]
var elided := []
var _state := {}
var _areas := {}


static func compact(page: String) -> bool:
	return page in ["island", "atlas"]


static func _tabs(out: Dictionary) -> void:
	var width := P.face().get_string_size(W.book("Threshold Isle"), 0, -1, 20).x
	var origin := Vector2(ceilf(P.HEADER.position.x + width + 96.0), P.HEADER.get_center().y - 0.5 * P.TAB_HEIGHT)
	var span := P.BACK.position.x - 16.0 - origin.x
	for i: int in W.TABS.size():
		out["tab/" + str(i)] = P.tab_area(origin, span, W.TABS.size(), i)


static func _pager(out: Dictionary, area: Rect2, first: int, limit: int) -> void:
	var h := minf(area.size.y, 56.0)
	var y := area.get_center().y - h * 0.5
	if first > 0:
		out.previous = Rect2(area.position.x, y, 74, h)
	if first < limit:
		out.next = Rect2(area.end.x - 74, y, 74, h)


static func targets(page: String, first: int, count: int, expanded: bool, card: Card,
		island: Island, sky: SkyChart, disabled: bool) -> Dictionary:
	var out := {"back":P.BACK_HIT}
	_tabs(out)
	if not disabled:
		out.action = P.ACTION
	if expanded:
		_pager(out, P.DESCRIPTION, card.first, card.limit)
		return out
	var small := compact(page)
	for slot: int in mini(VISIBLE, count - first):
		var box := Rect2(RIGHT.position + Vector2.DOWN * slot * 57.0, Vector2(RIGHT.size.x, 50.0))
		out["row/" + str(first + slot)] = box if small else P.list_area(slot, VISIBLE)
	_pager(out, BROWSE if small else P.DESCRIPTION, first, count - VISIBLE)
	if page == "island":
		out.zoom = ZOOM
		for key: String in island.targets:
			var local: Rect2 = island.targets[key]
			out[key] = Rect2(local.position + MAP.position, local.size)
	elif page == "atlas":
		out.merge(sky.targets)
	return out


func _text(c: Control, box: Rect2, words: String, px: int, ink := P.INK,
		lines := 1, weight := 900, align := HORIZONTAL_ALIGNMENT_LEFT) -> void:
	if words.is_empty():
		return
	var run: Dictionary = Book.compose(words, box, px, weight, lines)
	if run.elided:
		elided.append(words)
	var font := P.face(weight)
	var step: float = font.get_height(run.px)
	var y: float = box.get_center().y + font.get_ascent(run.px) - step * run.lines.size() * 0.5
	for line: String in run.lines:
		c.draw_string(font, Vector2(box.position.x, roundf(y)), line, align, box.size.x, run.px, ink)
		y += step


func _header(c: Control) -> void:
	P.spread(c, W.book("Threshold Isle"), "", W.book("Back"), _state.focus == "back", _state.hot == "back")
	Book.Seal.fold(c)
	for i: int in W.TABS.size():
		var key := "tab/" + str(i)
		var box: Rect2 = _areas[key]
		var ink := P.tab_pill(c, box, _state.tab == i, _state.hot == key, _state.focus == key)
		P.Icons.draw(c, TAB_ICONS[i], box.position + Vector2(24, 23), 23, ink)
		_text(c, box.grow_individual(-43, 0, -11, 0), W.t(W.TITLES[i]), 21, ink, 1, 950)


func _navigation(c: Control, area: Rect2, index: int, count: int) -> void:
	for key: String in ["previous", "next"]:
		if not _areas.has(key):
			continue
		var box: Rect2 = _areas[key]
		var colour := P.command(c, box, false, _state.focus == key, _state.hot == key, _state.pressed == key)
		var dir := 1.0 if key == "next" else -1.0
		var tip := box.get_center() + Vector2.DOWN * dir * 6.0
		c.draw_polyline(PackedVector2Array([tip + Vector2(-12, -12 * dir), tip, tip + Vector2(12, -12 * dir)]),
			colour, 3.5, true)
	var middle := area.grow_individual(-86, 0, -86, 0)
	var meter := Rect2(middle.position.x, middle.get_center().y - 4, middle.size.x - 103, 8)
	P.pill(c, meter, P.LINE)
	meter.size.x = maxf(8.0, meter.size.x * (index + 1.0) / count)
	P.pill(c, meter, P.SEA)
	_text(c, Rect2(middle.end.x - 96, middle.position.y, 96, middle.size.y),
		"%d / %d" % [index + 1, count], 19, P.HEAD, 1, 900, HORIZONTAL_ALIGNMENT_CENTER)


func _list(c: Control, rows: Array, small: bool) -> void:
	for i: int in range(_state.first, mini(rows.size(), _state.first + VISIBLE)):
		var row: Dictionary = rows[i]
		var key := "row/" + str(i)
		var box: Rect2 = _areas[key]
		var active: bool = i == _state.index
		c.draw_style_box(P.row_skin(active, _state.focus == key), box)
		if _state.hot == key and _state.focus != key:
			c.draw_style_box(P.frame(Color.TRANSPARENT, P.SEA, 0, 0, 13, 2), box.grow(-3))
		var centre := Vector2(box.position.x + (28 if small else 34), box.get_center().y)
		var marked: bool = _state.page == "island" and _state.marker == row.key
		var tone: Color = Island.MARK if marked else P.HEAD if active else P.TONES[i % P.TONES.size()]
		c.draw_circle(centre, 18.0 if small else 22.0, P.CREAM if active else P.LIGHTS[i % P.LIGHTS.size()], true, -1, true)
		P.Icons.draw(c, "pin" if marked else row.symbol, centre, 22.0 if small else 26.0, tone)
		if small:
			var suffix: String = row.measure if _state.page == "island" else ""
			var room := 111.0 if not suffix.is_empty() else 14.0
			_text(c, box.grow_individual(-54, -1, -room, -1), row.title, 22, P.INK, 2, 950)
			_text(c, Rect2(box.end.x - 109, box.position.y, 94, box.size.y), suffix,
				19, P.HEAD, 1, 900, HORIZONTAL_ALIGNMENT_RIGHT)
		else:
			var price: String = row.get("price", "")
			var start := box.position + Vector2(68, 3)
			var end := box.end.x - 16
			var amount := 0.0
			if not price.is_empty():
				amount = clampf(ceilf(P.face(950).get_string_size(price, HORIZONTAL_ALIGNMENT_LEFT, -1, 20).x) + 4.0, 94.0, 198.0)
			_text(c, Rect2(start, Vector2(end - start.x - amount - 8, 30)), row.title, 23, P.INK, 1, 950)
			if not price.is_empty():
				_text(c, Rect2(end - amount, start.y, amount, 30), price, 20, P.MUTED if row.kind == "ferry" else P.HEAD, 1, 950, HORIZONTAL_ALIGNMENT_RIGHT)
			elif row.get("done", false):
				P.Icons.draw(c, "shield", Vector2(end - 13, start.y + 15), 21, P.SEA)
			_text(c, Rect2(start + Vector2.DOWN * 30, Vector2(end - start.x, 27)), row.measure, 19, P.MUTED, 1, 850)
	_navigation(c, BROWSE if small else P.DESCRIPTION, _state.index, rows.size())


func _legend(c: Control) -> void:
	var mid: float = ZOOM.get_center().y
	c.draw_circle(Vector2(MAP.position.x + 10, mid), 8, Island.PILOT, true, -1, true)
	c.draw_circle(Vector2(MAP.position.x + 10, mid), 2, P.CREAM)
	_text(c, Rect2(125, mid - 20, 130, 40), Card.paper("You are here"), 18, P.HEAD)
	var at := Vector2(275, mid)
	var marked: bool = _state.marker != ""
	if marked:
		P.Icons.draw(c, "pin", at, 23, Island.MARK)
	else:
		c.draw_line(at - Vector2.RIGHT * 12, at + Vector2.RIGHT * 12, P.GOLD, 7.0)
		c.draw_line(at - Vector2.RIGHT * 12, at + Vector2.RIGHT * 12, P.SUN, 3.0)
	var label := W.place(_state.marker) if marked else W.t("Route preview")
	_text(c, Rect2(292, mid - 24, 193, 48), label, 18, Island.MARK if marked else P.HEAD, 2)
	var ink := P.command(c, ZOOM, false, _state.focus == "zoom", _state.hot == "zoom", _state.pressed == "zoom")
	P.Icons.draw(c, "plus" if _state.whole else "minus", ZOOM.position + Vector2(24, 24), 22, ink)
	_text(c, ZOOM.grow_individual(-43, 0, -12, 0), _state.zoom_text, 18, ink)


func _details(c: Control, row: Dictionary, card: Card) -> void:
	P.page_heading(c, P.CATALOGUE, row.get("detail_icon", row.symbol), row.get("detail_title", row.title))
	var band := Rect2(99, 198, P.CATALOGUE.size.x, 60)
	P.pill(c, band, P.BLUE if row.kind == "ferry" else P.SOFT)
	var line: String = row.route if row.kind == "port" else row.measure
	_text(c, band.grow_individual(-17, -2, -17, -2), line, 22, P.HEAD, 2, 950, HORIZONTAL_ALIGNMENT_CENTER)
	c.draw_set_transform(PRINT.position - Card.BODY.position)
	card.draw(c, P.HEAD)
	c.draw_set_transform(Vector2.ZERO)
	if card.limit > 0:
		_navigation(c, P.DESCRIPTION, card.first, card.limit + 1)
	else:
		var rule := P.DESCRIPTION.get_center()
		c.draw_line(Vector2(P.DESCRIPTION.position.x, rule.y), Vector2(P.DESCRIPTION.end.x, rule.y), P.RULE, 1.5)
		c.draw_circle(rule, 33, P.CREAM)
		Book.Seal.gate(c, rule, 22, P.GOLD)


func _inspector(c: Control, row: Dictionary, small: bool) -> void:
	var waiting: bool = not _state.notice.is_empty()
	if small:
		var title: String = _state.notice if waiting else row.status
		_text(c, Rect2(780, 415, 401, 34), title, 21, P.ROSE if waiting else P.HEAD)
		_text(c, Rect2(780, 451, 401, 76), row.summary, 20, P.INK, 3, 800)
	else:
		P.page_heading(c, P.INSPECTOR, row.symbol, row.title, row.kind == "ferry")
		var strip := Rect2(780, 196, 401, 63)
		c.draw_style_box(P.frame(P.PEACH if waiting else P.SOFT, P.RULE, 0, 0, 16, 0), strip)
		var title: String = _state.notice if waiting else row.status
		_text(c, strip.grow_individual(-12, -2, -12, -2), title, 22, P.ROSE if waiting else P.HEAD, 2, 950)
		_text(c, Rect2(780, 266, 401, 152), row.summary, 23, P.INK, 6, 800)
		c.draw_line(Vector2(780, 425), Vector2(1181, 425), P.RULE, 1.5)
		var note: String = row.get("detail_note", row.measure) if _state.expanded else row.measure
		var warning := false
		if row.kind=="offer":
			var job: Dictionary = row.packet
			warning = not job.blocker.is_empty()
			if warning:note = job.blocker
			elif job.kind in ["survey", "orbit"]:note = W.t("Accept and report back · %s") % W.contact(job.source)
			elif job.kind=="charter":note = job.requirements
			else:note = ""
		_text(c, Rect2(780, 432, 401, 91), note, 21, P.ROSE if warning else P.HEAD, 3)
	var ink := P.command(c, P.ACTION, true, _state.focus == "action", _state.hot == "action",
			_state.pressed == "action", false, _state.disabled)
	_text(c, P.ACTION.grow_individual(-14, 0, -14, 0), _state.verb, 22, ink, 1, 950, HORIZONTAL_ALIGNMENT_CENTER)


func paint(c: Control, state: Dictionary, rows: Array, card: Card, sky: SkyChart) -> void:
	_state = state
	_areas = state.targets
	elided.clear()
	_header(c)
	var small: bool = compact(state.page) and not state.expanded
	var row: Dictionary = rows[state.index]
	if state.expanded:
		_details(c, row, card)
	else:
		match state.page:
			"island":
				c.draw_style_box(P.frame(P.SOFT, P.LINE, 0, 0, 14, 2), MAP.grow(4))
				_legend(c)
			"atlas": sky.draw(c, state)
			_:
				P.page_heading(c, P.CATALOGUE, TAB_ICONS[state.tab], W.t(W.TITLES[state.tab]))
		_list(c, rows, small)
	_inspector(c, row, small)
	P.pill(c, P.FOOTER, P.HEAD)
	P.legend(c, state.hints, Book.STRIP)
