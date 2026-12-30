# SPDX-License-Identifier: GPL-3.0-or-later
extends RefCounted
## Same two leaves, fold, text shaping, safe action row and input strip
## as the pilot card and kit book. The keyboard replaces the left page.
const P = preload("../world_paper.gd")
const Type = preload("../kit_folio/plate.gd")
const Seal = preload("../pilot_card/insignia.gd")
const Composer = preload("composer.gd")
const Portrait = preload("portrait.gd")
const L = preload("../game_language.gd")
const SUITS = preload("../look_parts.gd").SUITS
const STRIP := preload("../pilot_card/spread.gd").STRIP
const WINDOW := Rect2(P.INSPECTOR.position.x, P.LIST_TOP, P.INSPECTOR.size.x,
		P.ACTION.position.y - P.LIST_GAP - P.LIST_TOP)
const SIZE := Vector2(Portrait.SIZE) * ((WINDOW.size.y - P.LIST_GAP) / Portrait.SIZE.y)
const DISPLAY := Rect2(WINDOW.position + (WINDOW.size - SIZE) * 0.5, SIZE)
const TURN := Vector2(54, 64)


static func t(text: String) -> String:
	return L.t(text, "mirror-look" if text == "Editor unavailable." else "intake-folio")


static func outfit_name(id: String) -> String:
	match id:
		"eva-dawn": return L.t("EVA · Dawn", "pilot")
		"eva-tide": return L.t("EVA · Tide", "pilot")
	return t("My clothes")


static func look_area(i: int, count: int) -> Rect2:
	var row := P.list_area(2)
	var tab := P.tab_area(row.position, row.size.x, count, i)
	return Rect2(tab.position, Vector2(tab.size.x, row.size.y))


static func targets(mode: String, alias: bool, count: int, mirror := false) -> Dictionary:
	if mode in ["pending", "appearance"]:
		return {}
	var boxes := {"back": P.BACK_HIT, "action": P.ACTION}
	if mode != "form":
		boxes.cancel = P.DECISION
		if mode != "review":
			for i in Composer.DONE:
				boxes[Composer.key_id(i)] = Composer.area(i)
		return boxes
	if mirror:
		boxes.appearance = P.list_area(0)
	elif alias:
		boxes.name = P.list_area(0)
	boxes.callsign = P.list_area(1)
	for i in count:
		boxes["look/" + str(i)] = look_area(i, count)
	boxes.portrait = DISPLAY
	boxes.left = Rect2(WINDOW.position.x + 8, WINDOW.get_center().y - TURN.y / 2, TURN.x, TURN.y)
	boxes.right = Rect2(WINDOW.end.x - TURN.x - 8, WINDOW.get_center().y - TURN.y / 2, TURN.x, TURN.y)
	return boxes


static func action(mirror: bool, mode: String) -> String:
	match mode:
		"form": return t("Review")
		"review": return t("Apply changes") if mirror else t("Confirm registration")
		"pending": return L.t("Saving…", "pilot-card")
	return L.t("Done", "companion")


static func title(mirror: bool, mode: String) -> String:
	match mode:
		"form": return t("Pilot details") if mirror else t("Registration")
		"name": return L.t("Name", "companion")
		"callsign": return L.t("Call sign", "pilot-card")
	return t("Check your details")


static func _header(c: Control, state: Dictionary, appeared: String) -> void:
	var island := L.t("Threshold Isle", "pilot-card")
	var location := island + "  ·  " + (t("Dormitory") if state.mirror else t("Reception"))
	P.spread(c, location, "", L.t("Back", "pilot-card"), state.focus == "back", state.hot == "back")
	Seal.fold(c)
	if appeared.is_empty():
		return
	var box := Rect2(P.BACK.position.x - 404, P.HEADER.position.y, 384, P.HEADER.size.y)
	P.pill(c, box, P.CREAM, P.RULE, 1)
	P.Icons.draw(c, "clock", box.position + Vector2(26, 24), 23, P.HEAD)
	Type.words(c, box.grow_individual(-50, 0, -16, 0), t("Arrival · %s") % appeared, 20, P.HEAD)


static func _button(c: Control, state: Dictionary, key: String, label: String, disabled := false) -> void:
	var rect := P.ACTION if key == "action" else P.DECISION
	var color := P.command(c, rect, key == "action", key == state.focus, key == state.hot,
		key == state.pressed, false, disabled)
	Type.centered(c, rect.grow_individual(-16, 0, -16, 0), label, 23, color)


static func _field(c: Control, state: Dictionary, i: int, key: String, label: String, value: String) -> void:
	var editable: bool = state.targets.has(key)
	var r := P.list_area(i)
	var hot: bool = editable and state.hot == key
	var focused: bool = editable and state.focus == key
	if editable:
		var skin := P.row_skin(focused or state.pressed == key, focused)
		if hot and not focused:
			skin.bg_color = P.FERN
		c.draw_style_box(skin, r)
	else:
		c.draw_line(Vector2(r.position.x, r.end.y), r.end, P.RULE, 1.5)
	var stamp := r.position + Vector2(35, r.size.y / 2)
	c.draw_circle(stamp, 23, P.LIGHTS[i], true, -1, true)
	P.Icons.draw(c, ["user", "radio", "wardrobe"][i], stamp, 27, P.TONES[i])
	var start := r.position + Vector2(72, 6)
	var width := r.size.x - (126 if editable else 85)
	Type.words(c, Rect2(start, Vector2(width, 27)), label, 19, P.MUTED, 850)
	var empty := t("Enter a name") if i == 0 else t("Choose a call sign")
	Type.words(c, Rect2(start + Vector2(0, 27), Vector2(width, r.size.y - 38)),
		value if value != "" else empty, 28 if value != "" else 24, P.INK if value != "" else P.HEAD, 950, 2)
	if editable:
		P.Icons.draw(c, "next", r.get_center() + Vector2(r.size.x / 2 - 29, 0), 24, P.HEAD)


static func _looks(c: Control, state: Dictionary, portrait: Portrait) -> void:
	for i: int in portrait.choices.size():
		var id := portrait.choices[i]
		var key := "look/" + str(i)
		var r: Rect2 = state.targets[key]
		var worn := portrait.outfit == id
		var skin := P.row_skin(worn, state.focus == key)
		if state.hot == key and not worn:
			skin.bg_color = P.FERN
		c.draw_style_box(skin, r)
		var at := r.get_center() + Vector2(0, -15)
		if SUITS.has(id):
			var image: Texture2D = SUITS[id]
			var extent := image.get_size()
			extent *= minf(110 / extent.x, 50 / extent.y)
			c.draw_texture_rect(image, Rect2(at - extent * 0.5, extent), false)
		else:
			c.draw_circle(at, 21, P.PEACH, true, -1, true)
			P.Icons.draw(c, "wardrobe", at, 29, Seal.COPPER)
		if worn:
			P.Icons.draw(c, "assigned", Vector2(r.end.x - 20, r.position.y + 20), 23, P.HEAD)
		Type.centered(c, Rect2(r.position.x + 7, r.end.y - 34, r.size.x - 14, 30),
			outfit_name(id), 20, P.HEAD if worn else P.INK)


static func _mirror(c: Control, state: Dictionary, texture: Texture2D) -> void:
	P.page_heading(c, P.INSPECTOR, "wardrobe", t("Dorm mirror") if state.mirror else t("Fitting room"))
	var center := WINDOW.get_center()
	var mint := Color("cce4db") if state.mirror else Color("c6e1e5")
	c.draw_style_box(P.frame(Color("eed9aa"), Seal.BRASS, 0, 0, 34, 2), WINDOW)
	c.draw_style_box(P.frame(mint, P.CREAM, 0, 0, 30, 3), WINDOW.grow(-5))
	# Brass pivots, a pale arch, two reflected waterlines and a foot shadow.
	var pivot := center + Vector2(0, -10)
	c.draw_circle(pivot, 127, Color(P.CREAM, 0.33), true, -1, true)
	c.draw_arc(pivot, 135, PI * 0.83, PI * 2.17, 76, Color(P.CREAM, 0.75), 3, true)
	for i in 2:
		var y := WINDOW.end.y - 53 + i * 10
		c.draw_line(Vector2(WINDOW.position.x + 24, y), Vector2(WINDOW.end.x - 24, y),
			Color(P.CREAM, 0.5), 1.5, true)
	for side: int in [-1, 1]:
		var x := center.x + side * (WINDOW.size.x * 0.5 - 33)
		Seal.gate(c, Vector2(x, WINDOW.position.y + 37), 13, Color(P.HEAD, 0.53))
		for y: float in [WINDOW.position.y + 74, WINDOW.end.y - 74]:
			c.draw_circle(Vector2(x, y), 4, Seal.BRASS, true, -1, true)
			c.draw_circle(Vector2(x, y - 1), 2.4, Seal.LIGHT, true, -1, true)
	c.draw_set_transform(Vector2(center.x, DISPLAY.end.y - 20), 0, Vector2(1, 0.13))
	c.draw_circle(Vector2.ZERO, 84, Color(P.HEAD, 0.20), true, -1, true)
	c.draw_set_transform(Vector2.ZERO)
	if texture:
		c.draw_texture_rect(texture, DISPLAY, false)
	if state.mode != "form":
		return
	for key: String in ["left", "right"]:
		var area: Rect2 = state.targets[key]
		var ink := P.command(c, area, false, key == state.focus, key == state.hot, key == state.pressed)
		P.Icons.draw(c, "back" if key == "left" else "next", area.get_center(), 26, ink)


static func paint(c: Control, state: Dictionary, pilot: String, callsign: String, appeared: String,
		portrait: Portrait) -> void:
	_header(c, state, appeared)
	_mirror(c, state, portrait.texture)
	P.page_heading(c, P.CATALOGUE, "radio" if state.editing else "ticket",
		title(state.mirror, state.mode), not state.mirror)
	if not state.editing:
		if state.targets.has("appearance"):
			_field(c, state, 0, "appearance", L.t("Face, hair and colours", "mirror-look"),
				L.t("Appearance", "arrival-look"))
		else:
			_field(c, state, 0, "name", L.t("Name", "companion"), pilot)
		_field(c, state, 1, "callsign", L.t("Call sign", "pilot-card"), callsign)
		if state.mode == "form":
			_looks(c, state, portrait)
			var note: String = state.message
			if note == "":
				note = L.t("Save your call sign and outfit separately from your appearance.", "mirror-look") if state.mirror \
					else t("Check your name and try on a uniform for free.")
			Seal.gate(c, P.DESCRIPTION.position + Vector2(28, 44), 23, Seal.BRASS)
			Type.words(c, P.DESCRIPTION.grow_individual(-70, 0, 0, 0), note, 22,
				P.ROSE if state.error else P.HEAD, 850, 3)
		else:
			_field(c, state, 2, "outfit", t("Uniform"), outfit_name(portrait.outfit))
		_button(c, state, "action", action(state.mirror, state.mode), state.pending)
	else:
		var status := Rect2(P.CATALOGUE.position.x, P.CATALOGUE.end.y, P.CATALOGUE.size.x,
			P.DECISION.position.y - P.CATALOGUE.end.y)
		Type.centered(c, status, state.message, 20, P.ROSE if state.error else P.MUTED)
	if state.mode != "form":
		_button(c, state, "cancel", t("Cancel"), state.pending)
	P.pill(c, P.FOOTER, P.HEAD)
	P.legend(c, state.hints, STRIP)
