# SPDX-License-Identifier: GPL-3.0-or-later
extends RefCounted
## One unfolded sheet, in the exact shop/book coordinate system.
const P = preload("../world_paper.gd")
const Entries = preload("entries.gd")
const Career = preload("../registry/career.gd")
const Seal = preload("insignia.gd")
const VISIBLE := 4
const STRIP := Rect2(P.FOOTER.position + Vector2(21, 0), P.FOOTER.size - Vector2(42, 0))
const PHOTO := Rect2(P.CATALOGUE.position, Vector2(184, 211))
const LEFT := P.CATALOGUE.position.x
const RIGHT := P.INSPECTOR.position.x
const WIDTH := P.INSPECTOR.size.x
const TAB_ICONS := ["ticket", "work", "shield", "clock"]
var _focus := ""
var _hot := ""
var _areas := {}


static func targets(page: String, count: int, first: int) -> Dictionary:
	var result := {"back": P.BACK_HIT}
	var tag := P.face().get_string_size(Entries.t("Threshold Isle"), 0, -1, 20).x
	var origin := Vector2(ceilf(P.HEADER.position.x + tag + 96.0), P.HEADER.get_center().y - P.TAB_HEIGHT * 0.5)
	var span := P.BACK.position.x - origin.x - 16.0
	for i: int in Entries.TABS.size():
		result["tab/" + str(i)] = P.tab_area(origin, span, Entries.TABS.size(), i)
	if page == "card":
		result["row/0"] = Rect2(RIGHT, 242, WIDTH, 119)
		result["row/1"] = Rect2(RIGHT, 361 + P.LIST_GAP, WIDTH, 105)
		if count == 3:
			result["row/2"] = P.ACTION
	else:
		for i: int in mini(count - first, VISIBLE):
			result["row/" + str(first + i)] = P.list_area(i, VISIBLE)
		result["action"] = P.ACTION
		var centre := P.DESCRIPTION.get_center()
		if first > 0:
			result["previous"] = Rect2(Vector2(LEFT, centre.y - 28), Vector2(74, 56))
		if first + VISIBLE < count:
			result["next"] = Rect2(Vector2(P.DESCRIPTION.end.x - 74, centre.y - 28), Vector2(74, 56))
	return result


# Shape in the actual font (including CJK fallbacks). Choose the largest
# size that fits, then elide only if an unusually long personal field needs it.
static func compose(words: String, area: Rect2, px: int, weight := 900, lines := 1) -> Dictionary:
	var font := P.face(weight)
	var text := words
	var block: TextParagraph
	if lines > 1:
		block = TextParagraph.new()
		block.break_flags = TextServer.BREAK_MANDATORY | TextServer.BREAK_WORD_BOUND | TextServer.BREAK_ADAPTIVE
	while px >= 16:
		if lines == 1:
			if font.get_height(px) <= area.size.y and font.get_string_size(text, 0, -1, px).x <= area.size.x:
				return {"px": px, "lines": [text], "elided": false}
		else:
			block.clear()
			block.width = area.size.x
			block.add_string(text, font, px)
			if block.get_line_count() <= lines and block.get_line_count() * font.get_height(px) <= area.size.y:
				var parts := []
				var fits := true
				for i: int in block.get_line_count():
					var span := block.get_line_range(i)
					var part := text.substr(span.x, span.y - span.x).strip_edges()
					if font.get_string_size(part, 0, -1, px).x > area.size.x:
						fits = false
					parts.append(part)
				if fits:
					return {"px": px, "lines": parts, "elided": false}
		px -= 1
	px = 16
	var end := text.length()
	while end > 0 and font.get_string_size(text.left(end) + "…", 0, -1, px).x > area.size.x:
		end -= 1
	return {"px": px, "lines": [text.left(end).strip_edges() + "…"], "elided": true}


static func _text(c: Control, box: Rect2, words: String, px: int, ink := P.INK,
		weight := 900, lines := 1, align := HORIZONTAL_ALIGNMENT_LEFT) -> void:
	if words.is_empty():
		return
	var run := compose(words, box, px, weight, lines)
	var font := P.face(weight)
	var height := font.get_height(run.px)
	var y: float = box.get_center().y - height * run.lines.size() * 0.5 + font.get_ascent(run.px)
	for line: String in run.lines:
		c.draw_string(font, Vector2(box.position.x, roundf(y)), line, align, box.size.x, run.px, ink)
		y += height


func paint(c: Control, book: Entries, portrait: Texture2D, state: Dictionary, rows: Array, saving: bool, receipt := {}) -> void:
	_focus = state.focus
	_hot = state.hot
	_areas = state.targets
	P.spread(c, Entries.t("Threshold Isle"), "", Entries.t("Back"), _focus == "back", _hot == "back")
	Seal.fold(c)
	for i: int in Entries.TABS.size():
		var key := "tab/" + str(i)
		var area: Rect2 = _areas[key]
		var ink := P.tab_pill(c, area, i == state.tab, key == _hot, key == _focus)
		P.Icons.draw(c, TAB_ICONS[i], area.position + Vector2(24, P.TAB_HEIGHT * 0.5), 23, ink)
		_text(c, area.grow_individual(-43, 0, -14, 0), Entries.caption(Entries.TABS[i]), 22, ink, 950)
	if state.page == "card":
		_face(c, book, portrait, rows, receipt)
	else:
		_list(c, book, state, rows)
		_inspect(c, rows[state.index], saving)
	P.pill(c, P.FOOTER, P.HEAD)
	P.legend(c, state.hints, STRIP)


func _face(c: Control, book: Entries, portrait: Texture2D, rows: Array, receipt: Dictionary) -> void:
	var permanent := book.form == "pilot"
	var tone := Seal.BINDING if permanent else Seal.COPPER
	P.page_heading(c, P.CATALOGUE, "ticket", book.heading(), not permanent)
	Seal.photo(c, PHOTO, portrait, permanent)
	var x := PHOTO.end.x + 24.0
	var w := P.CATALOGUE.end.x - x
	_text(c, Rect2(x, 190, w, 67), book.pilot.name, 35, P.INK, 1000, 2)
	_text(c, Rect2(x, 258, w, 24), Entries.t("Call sign"), 19, P.MUTED, 850)
	_text(c, Rect2(x, 283, w, 39), book.pilot.callsign, 28, tone)
	c.draw_line(Vector2(x, 326), Vector2(x + w, 326), P.RULE, 1.5)
	Seal.medal(c, Vector2(x + 38, 370), 37, book.rank)
	_text(c, Rect2(x + 87, 331, w - 87, 37), Career.rank_title(book.rank), 24, P.HEAD, 1000)
	_text(c, Rect2(x + 87, 368, w - 87, 40), book.wearing(), 22,
		P.TONES[2] if book.title != "" else P.MUTED, 850)
	var half := (P.CATALOGUE.size.x - 24.0) * 0.5
	for i: int in 2:
		var left := LEFT + i * (half + 24)
		var label := Entries.t("Registration") if i == 0 else Entries.t("Arrival")
		var field: String = book.pilot.registration if i == 0 else book.pilot.appeared
		_text(c, Rect2(left, 422, half, 26), label, 20, P.MUTED, 850)
		_text(c, Rect2(left, 448, half, 39), field, 25, P.INK, 950)
		c.draw_line(Vector2(left, 490), Vector2(left + half, 490), P.RULE, 1.6)
	Seal.plate(c, P.DESCRIPTION, permanent)
	var ship := not book.serial.is_empty()
	var upper := Entries.t("Wayfarer") if ship else Entries.t("Threshold Isle")
	var lower := book.serial if ship else Entries.t("Nearshore")
	_text(c, Rect2(LEFT + 97, 516, 338, 27), upper, 20, Seal.LIGHT)
	_text(c, Rect2(LEFT + 97, 543, 338, 41), lower, 29, P.CREAM, 1000)
	if permanent:
		_metric(c, RIGHT, Entries.t("Rank"), Career.rank_letter(book.rank), Seal.tone(book.rank))
		_metric(c, RIGHT + 211, Entries.t("Applied baseline"), Career.rank_letter(book.applied), P.HEAD)
		var due := Entries.t("General · %s") % book.general if book.general != "" else Entries.t("No general procedure due")
		var note := str(receipt.get("note", ""))
		if note != "" and book.general == "":
			_text(c, Rect2(RIGHT, 201, WIDTH, 32), note, 21, P.HEAD)
		else:
			_text(c, Rect2(RIGHT, 201, WIDTH, 32), due, 21, P.GOLD if book.general != "" else P.MUTED)
	else:
		P.page_heading(c, P.INSPECTOR, "course", Entries.t("Academy"))
		var done := Entries.t("Completed · %d / %d") % [book.progress.done, book.progress.total]
		_text(c, Rect2(RIGHT, 186, WIDTH, 34), done, 23, P.HEAD)
		_meter(c, Rect2(RIGHT, 220, WIDTH, 7), float(book.progress.done) / book.progress.total)
	for i: int in 2:
		var row: Dictionary = rows[i]
		var key := "row/" + str(i)
		var r: Rect2 = _areas[key]
		_skin(c, r, key, false)
		_stamp(c, row, Vector2(r.position.x + 36, r.position.y + 34), i)
		_text(c, Rect2(r.position + Vector2(70, 12), Vector2(r.size.x - 88, 39)), row.name, 24, P.INK, 1000)
		_text(c, Rect2(r.position + Vector2(17, 53), r.size - Vector2(34, 60)), row.sub, 21, P.MUTED, 850, 2)
	if rows.size() == 3 and rows[2].sub != "":
		_text(c, Rect2(RIGHT, 480, WIDTH, 55), rows[2].sub, 20, P.ROSE, 900, 2)
	elif permanent and receipt.has("balance"):
		# The top right tab covers the stock shop balance. Use the quiet
		# allowance row while the yard is handing over the new card.
		_text(c, Rect2(RIGHT, 485, WIDTH, 41), receipt.balance, 22, P.HEAD)
	elif permanent:
		_text(c, Rect2(RIGHT, 485, WIDTH, 41), Entries.t("All fields · %d upgrades left") % book.rights, 20, P.MUTED)
	if rows.size() == 3:
		_command(c, "row/2", rows[2].name, true)
	else:
		_text(c, P.ACTION, book.pass_hint(), 22, P.MUTED, 850, 2)


static func _metric(c: Control, x: float, label: String, value: String, ink: Color) -> void:
	_text(c, Rect2(x, 130, 190, 27), label, 20, P.MUTED)
	_text(c, Rect2(x, 158, 190, 43), value, 36, ink, 1000)


static func _meter(c: Control, r: Rect2, value: float) -> void:
	P.pill(c, r, P.LINE)
	if value > 0:
		var span := maxf(r.size.y, r.size.x * clampf(value, 0.0, 1.0))
		P.pill(c, Rect2(r.position, Vector2(span, r.size.y)), P.SEA)


func _skin(c: Control, rect: Rect2, key: String, chosen: bool) -> void:
	var skin := P.row_skin(chosen or key == _focus, key == _focus)
	if key == _hot and key != _focus and not chosen:
		skin.bg_color = P.FERN
	c.draw_style_box(skin, rect)


static func _stamp(c: Control, row: Dictionary, at: Vector2, n: int) -> void:
	if row.has("medal"):
		Seal.medal(c, at, 22, row.medal, row.earned)
		return
	var tint: Color = P.TONES[n % P.TONES.size()]
	c.draw_circle(at + Vector2.DOWN, 22, Color(tint, 0.34), true, -1, true)
	c.draw_circle(at, 21, P.LIGHTS[n % P.LIGHTS.size()], true, -1, true)
	c.draw_arc(at, 20, PI, TAU, 18, Color("fffcf3"), 1.8, true)
	P.Icons.draw(c, row.icon, at, 26, tint)


func _command(c: Control, key: String, label: String, primary: bool, disabled := false) -> void:
	var rect: Rect2 = _areas[key]
	var ink := P.command(c, rect, primary, _focus == key, _hot == key, false, false, disabled)
	_text(c, rect.grow_individual(-18, 0, -18, 0), label, 23, ink, 950, 1, HORIZONTAL_ALIGNMENT_CENTER)


func _list(c: Control, book: Entries, state: Dictionary, rows: Array) -> void:
	var icon: String = TAB_ICONS[state.tab]
	var title := Entries.caption(state.page)
	if book.records.has(state.page):
		title = book.records[state.page].name
		icon = Entries.SYMBOLS[state.page]
	elif state.page == "titles":
		icon = "wardrobe"
	P.page_heading(c, P.CATALOGUE, icon, title)
	for index: int in range(state.first, mini(state.first + VISIBLE, rows.size())):
		var row: Dictionary = rows[index]
		var key := "row/" + str(index)
		var r: Rect2 = _areas[key]
		_skin(c, r, key, state.index == index)
		_stamp(c, row, r.position + Vector2(35, r.size.y * 0.5), index)
		var width := r.size.x - 82.0
		if row.has("number"):
			width -= 85.0
			var x := r.end.x - 86.0
			_text(c, Rect2(x, r.position.y + 3, 67, 35), row.number, 24, P.HEAD, 1000, 1, HORIZONTAL_ALIGNMENT_RIGHT)
			for i: int in 4:
				var color := P.SEA if row.level > i else P.LINE
				P.pill(c, Rect2(x + 8 + i * 15, r.end.y - 19, 12, 6), color)
		elif row.action == "page":
			width -= 26.0
			P.Icons.draw(c, "next", Vector2(r.end.x - 29, r.get_center().y), 22, P.HEAD)
		var start := r.position + Vector2(69, 3)
		_text(c, Rect2(start, Vector2(width, 30)), row.name, 23, P.INK, 950)
		_text(c, Rect2(start + Vector2(0, 30), Vector2(width, 27)), row.sub, 19, P.MUTED, 850)
	var y := P.DESCRIPTION.get_center().y
	if rows.size() > VISIBLE:
		for key: String in ["previous", "next"]:
			if not _areas.has(key):
				continue
			var r: Rect2 = _areas[key]
			var tint := P.command(c, r, false, key == _focus, key == _hot)
			var direction := -1 if key == "previous" else 1
			var tip := r.get_center() + Vector2(0, direction * 6)
			c.draw_polyline(PackedVector2Array([tip + Vector2(-12, -direction * 12), tip,
				tip + Vector2(12, -direction * 12)]), tint, 3, true)
		_meter(c, Rect2(LEFT + 100, y - 5, 235, 10), float(state.index + 1) / rows.size())
		_text(c, Rect2(LEFT + 345, y - 20, 137, 40), "%d / %d" % [state.index + 1, rows.size()],
			22, P.HEAD, 900, 1, HORIZONTAL_ALIGNMENT_CENTER)
	else:
		c.draw_line(Vector2(LEFT, y), Vector2(P.DESCRIPTION.end.x, y), P.RULE, 1.4)
		var centre := P.DESCRIPTION.get_center()
		c.draw_circle(centre, 35, P.CREAM, true, -1, true)
		Seal.gate(c, centre, 24, Seal.BRASS)


func _inspect(c: Control, row: Dictionary, saving: bool) -> void:
	var start := Vector2(RIGHT, P.TITLE_Y)
	_stamp(c, row, start + Vector2(22, 0), 0)
	_text(c, Rect2(start + Vector2(55, -30), Vector2(WIDTH - 55, 64)), row.name, 25, P.HEAD, 1000, 2)
	var y := P.LIST_TOP
	var available := P.ACTION.position.y - P.LIST_TOP - 12.0
	var pitch := available / maxi(2, row.facts.size())
	for fact: Array in row.facts:
		c.draw_line(Vector2(RIGHT, y), Vector2(P.INSPECTOR.end.x, y), P.RULE, 1.2, true)
		_text(c, Rect2(RIGHT, y + 6, WIDTH, 29), fact[0], 19, P.MUTED, 850)
		_text(c, Rect2(RIGHT, y + 35, WIDTH, pitch - 43), fact[1], 23, P.INK, 950,
			4 if row.facts.size() < 3 else 2)
		y += pitch
	var pending: bool = saving and row.action == "title"
	_command(c, "action", Entries.t("Saving…") if pending else row.verb, row.action != "back", pending)
