# SPDX-License-Identifier: GPL-3.0-or-later
extends "plate.gd"
## The targets below are shared by paint(), pointer dispatch and the small
## client test. A decision replaces the list on this sheet, never covers it.
const VISIBLE := Type.VISIBLE
const STRIP := Type.STRIP
const LEFT := P.CATALOGUE.position.x
const WIDTH := P.CATALOGUE.size.x
const FIELD := Rect2(LEFT, P.LIST_TOP, WIDTH, 52)
const KEYS := Rect2(LEFT, P.LIST_TOP + 64, WIDTH, 228)
const Letters = preload("../link_keys.gd")
const L = preload("../game_language.gd")


static func location(mode: String) -> String:
	match mode:
		"smith": return t("Rusk")
		"wall": return t("Wayfarer")
		"locker": return t("Dormitory")
	return t("Gear")


static func targets(pages: Entries, count: int, first: int, decision: bool, editing: bool) -> Dictionary:
	var areas := {"back": P.BACK_HIT, "action": P.ACTION}
	if decision or editing:
		areas.cancel = P.DECISION
		if editing:
			for i in 38:
				var wide := i >= 33
				var cols := 5 if wide else 11
				var width := (KEYS.size.x + 5.0) / cols
				var column := i - 33 if wide else i % 11
				var y := 3 if wide else floori(i / 11.0)
				areas["key/" + str(i)] = Rect2(KEYS.position + Vector2(column * width, y * 58),
					Vector2(width - 5, 52))
		return areas
	var tag := P.face().get_string_size(location(pages.book.mode), 0, -1, 20).x
	var origin := Vector2(ceilf(P.HEADER.position.x + tag + 90.0), P.HEADER.get_center().y - P.TAB_HEIGHT / 2)
	var end := P.WALLET.position.x if pages.book.mode == "smith" else P.BACK.position.x
	for i: int in pages.tabs.size():
		areas["tab/" + str(i)] = P.tab_area(origin, end - origin.x - 12, pages.tabs.size(), i)
	for i: int in mini(count - first, VISIBLE):
		areas["row/" + str(first + i)] = P.list_area(i, VISIBLE)
	var y := P.DESCRIPTION.get_center().y - 28
	if first > 0:
		areas.previous = Rect2(LEFT, y, 70, 56)
	if first + VISIBLE < count:
		areas.next = Rect2(P.DESCRIPTION.end.x - 70, y, 70, 56)
	return areas


static func tab_text_box(area: Rect2) -> Rect2:
	return area.grow_individual(-42 if area.size.x >= 160 else -6, 0, -8, 0)


static func _tabs(c: Control, pages: Entries, state: Dictionary) -> void:
	for i: int in pages.tabs.size():
		var tab: String = pages.tabs[i]
		var key := "tab/" + str(i)
		var area: Rect2 = state.targets[key]
		var ink := P.tab_pill(c, area, state.tab == i, state.hot == key, state.focus == key)
		if area.size.x >= 160:
			P.Icons.draw(c, Entries.ICONS[tab], area.position + Vector2(23, 23), 23, ink)
		var label := t("Locker") if tab == "rack" and pages.book.dorm else t(Entries.TITLES[tab])
		centered(c, tab_text_box(area), label, 21, ink)


static func _row(c: Control, entry: Dictionary, state: Dictionary, index: int) -> void:
	var key := "row/" + str(index)
	var area: Rect2 = state.targets[key]
	var selected: bool = index == state.index
	var disabled: bool = entry.get("disabled", false)
	var skin := P.row_skin(selected, state.focus == key, disabled and not selected)
	if state.hot == key and not selected:
		skin.bg_color = P.FERN
	c.draw_style_box(skin, area)
	var center := area.position + Vector2(35, area.size.y / 2)
	var tint: Color = P.TONES[index % P.TONES.size()]
	var paint: Color = entry.get("colour", P.LIGHTS[index % P.LIGHTS.size()])
	c.draw_circle(center + Vector2.DOWN, 22, Color(tint, 0.35), true, -1, true)
	c.draw_circle(center, 21, paint, true, -1, true)
	c.draw_arc(center, 20, PI, TAU, 18, P.CREAM, 1.8, true)
	if not entry.has("colour"):
		P.Icons.draw(c, entry.icon, center, 26, tint)
	var end := area.end.x - 16
	if entry.has("badge"):
		end -= 98
		centered(c, Rect2(end, area.position.y + 5, 98, area.size.y - 10), entry.badge, 22, P.HEAD)
	elif entry.has("go"):
		end -= 32
		P.Icons.draw(c, "next", Vector2(end + 16, center.y), 21, P.HEAD)
	if entry.get("pinned", false):
		end -= 28
		P.Icons.draw(c, "pin", Vector2(end + 12, center.y), 23, P.GOLD)
	var at := area.position + Vector2(68, 3)
	var width := end - at.x - 4
	var sub: String = entry.sub
	if entry.get("disabled", false):
		sub = entry.note
	var label_box := Rect2(at, Vector2(width, area.size.y - 6 if sub.is_empty() else 30))
	words(c, label_box, entry.label, 23, P.MUTED if disabled else P.INK, 950, 2 if sub.is_empty() else 1)
	words(c, Rect2(at + Vector2(0, 30), Vector2(width, 27)), sub, 19, P.MUTED, 850)


static func _list(c: Control, pages: Entries, state: Dictionary, rows: Array) -> void:
	var symbol: String = Entries.ICONS.get(state.page, Entries.ICONS[pages.tabs[state.tab]])
	P.page_heading(c, P.CATALOGUE, symbol, state.heading)
	for i: int in range(state.first, mini(state.first + VISIBLE, rows.size())):
		_row(c, rows[i], state, i)
	var area := P.DESCRIPTION
	if rows.size() > VISIBLE:
		area = area.grow_individual(-80, 0, -80, 0)
	for key: String in ["previous", "next"]:
		if not state.targets.has(key):
			continue
		var r: Rect2 = state.targets[key]
		var ink := P.command(c, r, false, state.focus == key, state.hot == key)
		var step := -1 if key == "previous" else 1
		var point := r.get_center() + Vector2(0, step * 6)
		c.draw_polyline(PackedVector2Array([point + Vector2(-12, -step * 12), point,
			point + Vector2(12, -step * 12)]), ink, 3, true)
	var row: Dictionary = rows[state.index]
	var line: String = state.message
	var tint := P.ROSE if state.error else P.HEAD
	if line == "":
		if row.has("before"):
			line = row.note
			if row.get("reason", "") != "" or row.get("disabled", false):
				tint = P.ROSE
		if line == "" and state.page == "rack":
			if pages.book.dorm:
				line = t("At graduation, everything in this locker goes aboard with you.")
			else:
				line = t("Return to bag") if row.thing.on_wall else pages.book.store_label()
		if line == "" and state.page == "style":
			var offer: Dictionary = rows.back()
			line = offer.label + "  ·  " + offer.get("badge", offer.note)
		if line == "" and row.has("thing") and not row.thing.is_empty() and row.thing.has("condition"):
			line = t(Entries.SOURCE[row.thing.source])
			if row.thing.engraving != "":
				line += "  ·  " + row.thing.engraving
			if row.thing.condition < 200:
				line = t("Below 20%, expect weaker blows or wider spread. Rusk does repairs.")
				tint = P.ROSE
			elif row.thing.ammo_source in ["reserve", "range", "cell"]:
				var supply := t("Cell %d / %d") if row.thing.ammo_source == "cell" else t("Magazine %d / %d")
				line += "  ·  " + supply % [row.thing.ammo, Catalog.profile(row.thing.sku).capacity]
	if line != "":
		centered(c, Rect2(area.position, Vector2(area.size.x, 53)), line, 20, tint, 2)
	var y := area.position.y + (69 if line != "" else 44)
	var track := Rect2(area.position.x + 4, y - 4, area.size.x - 111, 8)
	P.pill(c, track, P.LINE)
	var ratio := float(state.index + 1) / rows.size()
	P.pill(c, Rect2(track.position, Vector2(maxf(8.0, ratio * track.size.x), 8)), P.SEA)
	centered(c, Rect2(track.end.x + 9, y - 16, 98, 32), "%d / %d" % [state.index + 1, rows.size()], 20, P.HEAD)


static func _cost(c: Control, y: float, label: String, have: int, need: int, color: Color) -> void:
	var tone := P.ROSE if have < need else P.HEAD
	c.draw_line(Vector2(LEFT, y), Vector2(P.CATALOGUE.end.x, y), P.LINE, 1.2)
	c.draw_circle(Vector2(LEFT + 13, y + 21), 8, color, true, -1, true)
	words(c, Rect2(LEFT + 34, y, 284, 42), label, 21, P.INK)
	centered(c, Rect2(LEFT + 320, y, 126, 42), str(have), 21, tone)
	centered(c, Rect2(LEFT + 451, y, 132, 42), str(need), 22, tone)


static func _decision(c: Control, pages: Entries, state: Dictionary, entry: Dictionary) -> void:
	var action: Dictionary = entry.command
	var why: String = entry.get("reason", "")
	if action.kind == "trade":
		var offer: Dictionary = action.offer
		P.page_heading(c, P.CATALOGUE, "work", Entries.offer_name(offer.kind))
		words(c, Rect2(LEFT, 190, 310, 36), t("Payment"), 20, P.MUTED)
		centered(c, Rect2(LEFT + 320, 190, 126, 36), t("In stock"), 19, P.MUTED)
		centered(c, Rect2(LEFT + 451, 190, 132, 36), t("Needed"), 19, P.MUTED)
		_cost(c, 228, t("Credits"), pages.book.credits, offer.price, P.SUN)
		var y := 270.0
		for key: String in offer.materials:
			_cost(c, y, Entries.material_name(key), pages.book.materials.get(key, 0),
				offer.materials[key], Entries.Binding.Yard.COLORS[key])
			y += 42.0
		if offer.kind in Entries.Orders.SERVICES and offer.materials.is_empty():
			words(c, Rect2(LEFT, y + 22, WIDTH, 83), entry.sub, 23, P.HEAD, 950, 3)
			if offer.kind == Entries.Orders.REFIT:
				words(c, Rect2(LEFT, y + 109, WIDTH, 44), pages.condition(entry.before) + "  →  100%", 21, P.INK)
		elif offer.materials.is_empty():
			var detail: String = entry.sub
			if offer.kind == "mod":
				detail = entry.effect
			words(c, Rect2(LEFT, y + 22, WIDTH, 83), detail, 23, P.HEAD, 950, 3)
		if why == "":
			why = t("After payment · %s") % Entries.money(pages.book.credits - offer.price)
	else:
		P.page_heading(c, P.CATALOGUE, entry.icon, t("Change gear"))
		words(c, Rect2(LEFT, 211, WIDTH, 94), entry.get("effect", entry.label), 29, P.HEAD, 1000, 2)
		c.draw_line(Vector2(LEFT, 318), Vector2(LEFT + WIDTH, 318), P.LINE, 1.6)
		words(c, Rect2(LEFT, 341, WIDTH, 131), entry.note, 24, P.INK, 850, 4)
	if state.pending:
		why = t("Saving…")
	centered(c, Rect2(LEFT, 483, WIDTH, 50), why, 21, P.ROSE if entry.get("reason", "") != "" else P.HEAD, 2)


# The left sheet still shows credits and every material, including the
# five-row light recipe. Spell out each charge and loose serial on the right.
static func _invoice(c: Control, pages: Entries, entry: Dictionary, texture: Texture2D) -> void:
	var offer: Dictionary = entry.command.offer
	var thing: Dictionary = entry.thing
	words(c, Rect2(X, 124, W, 36), pages.title(thing), 25, P.HEAD, 1000)
	var caption: String = entry.note
	if offer.kind == Entries.Orders.DESIGN and offer.id != "":
		caption = Entries.duty_text("Use %s as a pattern") % pages.title(pages.book.item(offer.id))
	elif offer.kind == Entries.Orders.DESIGN:
		caption = t("Uses your own materials")
	words(c, Rect2(X, 161, W, 32), caption, 19, P.MUTED)
	_art(c, Rect2(X, P.LIST_TOP, W, 99), texture, thing.sku, entry.icon)
	var y := 302.0
	for line: Dictionary in offer.lines:
		var label: String
		match line.kind:
			"mod": label = pages.card(line.options.part).name
			"install": label = pages.card(line.sku).name + "  №" + line.part.get_slice("-", 1)
			_: label = Entries.offer_name(line.kind)
		c.draw_line(Vector2(X, y), Vector2(X + W, y), P.LINE, 1.2)
		words(c, Rect2(X, y, W - 98, 32), label, 19, P.INK)
		centered(c, Rect2(X + W - 96, y, 96, 32), Entries.money(line.price), 19, P.HEAD)
		y += 32.0
	if offer.kind == Entries.Orders.DESIGN:
		var style := PackedStringArray()
		for field: String in ["grip", "sheath", "color", "finish"]:
			style.append(Entries.style_value(field, thing[field]))
		words(c, Rect2(X, y, W, 54), "  ·  ".join(style), 18, P.MUTED, 850, 2)
		words(c, Rect2(X, y + 54, W, 36), thing.engraving, 20, P.HEAD)


static func key_label(index: int, keyboard: Dictionary, signature: String) -> String:
	if index < 33:
		var value: String = Letters.LETTERS[keyboard.language][index]
		return value.to_upper() if keyboard.shift else value
	if index == 33:
		return ["RU", "123", "EN"][keyboard.language]
	if index == 37:
		return t("My name") if signature != "" else t("Clear")
	return L.t(["Shift", "Space", "Erase"][index - 34], "atlas-paper")


static func _editor(c: Control, pages: Entries, state: Dictionary) -> void:
	P.page_heading(c, P.CATALOGUE, "paint", t("Engraving"))
	var keyboard: Dictionary = state.keyboard
	for index in 38:
		var key := "key/" + str(index)
		var area: Rect2 = state.targets[key]
		var selected: bool = key == state.focus
		c.draw_style_box(P.row_skin(selected or key == state.hot or (index == 34 and keyboard.shift), selected), area)
		centered(c, area.grow_individual(-4, 0, -4, 0), key_label(index, keyboard, pages.book.signature),
			23 if index < 33 else 19, P.HEAD)
	var text: String = state.message if state.message != "" else "%d / 24" % keyboard.length
	centered(c, Rect2(LEFT, 491, WIDTH, 42), text, 20, P.ROSE if state.error else P.MUTED)


static func _button(c: Control, state: Dictionary, key: String, caption: String, disabled := false) -> void:
	var area: Rect2 = state.targets[key]
	var ink := P.command(c, area, key == "action", state.focus == key, state.hot == key,
		state.pressed == key, false, disabled)
	centered(c, area.grow_individual(-16, 0, -16, 0), caption, 23, ink)


static func paint(c: Control, pages: Entries, state: Dictionary, rows: Array, texture: Texture2D) -> void:
	var wallet := Entries.money(pages.book.credits) if pages.book.mode == "smith" else ""
	P.spread(c, location(pages.book.mode), wallet, t("Back"), state.focus == "back", state.hot == "back")
	var entry: Dictionary = rows[state.index]
	if state.decision:
		_decision(c, pages, state, entry)
	elif state.editing:
		_editor(c, pages, state)
	else:
		_tabs(c, pages, state)
		_list(c, pages, state, rows)
	if state.decision or state.editing:
		_button(c, state, "cancel", t("Cancel"), state.pending)
	if state.decision and entry.command.kind == "trade" and entry.command.offer.kind in Entries.Orders.SERVICES:
		_invoice(c, pages, entry, texture)
	else:
		inspect(c, pages, entry, texture, state.decision)
	_button(c, state, "action", state.verb, state.disabled or state.pending)
	P.pill(c, P.FOOTER, P.HEAD)
	P.legend(c, state.hints, STRIP)
