# SPDX-License-Identifier: GPL-3.0-or-later
extends RefCounted
const P = preload("../world_paper.gd")
const Type = preload("../kit_folio/plate.gd")
const Seal = preload("../pilot_card/insignia.gd")
const Strip = preload("../pilot_card/spread.gd")
const L = preload("../game_language.gd")
const Look = preload("adapter.gd")
const Studio = preload("studio.gd")
const TABS := ["features", "outfit"]
const TOOLS := ["turn_left", "turn_right", "out", "in", "frame"]
const STAGE := Rect2(99, 142, 329, 451)
const PHOTO := Rect2(STAGE.end.x + P.LIST_GAP, STAGE.position.y, 246, 246)
const TOGGLE := Rect2(PHOTO.position.x, P.ACTION.position.y, PHOTO.size.x, P.ACTION.size.y)
const CAPTIONS := {"hair": "Hairstyle", "eyes": "Eyes", "skinColor": "Skin colour",
		"hairColor": "Hair colour", "eyeColor": "Eye colour", "top": "Outfit"}


static func t(text: String) -> String:
	return L.t(text, "arrival-look")


static func rows(tab: String, look: Dictionary) -> Array:
	if tab == "features":
		return Look.PERSON
	var fields := ["top", "shirtColor", "socksColor", "shoesColor"]
	if look.top != "sundress":
		fields.insert(2, "shortsColor")
	return fields


static func _caption(field: String, look: Dictionary) -> String:
	match field:
		"shirtColor": return L.t("Sundress", "pilot") if look.top == "sundress" else t("T-shirt")
		"shortsColor": return t("Breeches")
		"socksColor": return t("Socks")
		"shoesColor": return t("Shoes")
	return L.t(CAPTIONS[field], "pilot")


static func verb(key: String, zoom: int, retry: bool) -> String:
	match key:
		"confirm": return t("Try again") if retry else t("Confirm look")
		"back": return L.t("Back", "pilot-card")
		"turn_left": return L.t("Turn left", "pilot")
		"turn_right": return L.t("Turn right", "pilot")
		"out": return t("Zoom out")
		"in": return t("Zoom in")
		"frame": return t("Portrait") if zoom == 0 else t("Full length")
		"features", "outfit": return t("Select")
	return t("Change")


static func _row(i: int, n: int) -> Rect2:
	var step := (P.ACTION.position.y - P.INSPECTOR.position.y) / n
	return Rect2(P.INSPECTOR.position + Vector2(0, step * i), Vector2(P.INSPECTOR.size.x, step - P.LIST_GAP))


static func _cell(r: Rect2, i: int, count: int) -> Rect2:
	var width := (r.size.x - 14.0) / count
	return Rect2(r.position + Vector2(7 + width * i, 23), Vector2(width, r.size.y - 23))


static func targets(fields: Array) -> Dictionary:
	var result := {"back": P.BACK_HIT, "confirm": P.ACTION, "frame": TOGGLE,
			"stage": STAGE, "photo": PHOTO}
	var label := P.face().get_string_size(t("Appearance"), 0, -1, 20).x
	var origin := Vector2(ceilf(P.HEADER.position.x + label + 96), P.HEADER.get_center().y - P.TAB_HEIGHT * .5)
	for i in TABS.size():
		result[TABS[i]] = P.tab_area(origin, P.BACK.position.x - origin.x - 16, TABS.size(), i)
	for i in 4:
		var x := PHOTO.position.x if i % 2 == 0 else PHOTO.end.x - 62
		var y := PHOTO.end.y + P.LIST_GAP if i < 2 else TOGGLE.position.y - P.LIST_GAP - P.ACTION.size.y
		result[TOOLS[i]] = Rect2(x, y, 62, P.ACTION.size.y)
	for i in fields.size():
		var field: String = fields[i]
		var area := _row(i, fields.size())
		if field.ends_with("Color"):
			var count: int = Look.CHOICES[field].size()
			for j in count:
				result[field + "/" + str(j)] = _cell(area, j, count)
		else:
			result[field + "/prev"] = Rect2(area.position, Vector2(64, area.size.y))
			result[field + "/next"] = Rect2(area.end.x - 64, area.position.y, 64, area.size.y)
		# Resolve the row background last, after its individual controls.
		result[field] = area
	return result


static func _header(c: Control, state: Dictionary) -> void:
	P.spread(c, t("Appearance"), "", verb("back", 0, false), state.focus == "back", state.hot == "back")
	Seal.fold(c)
	for key: String in TABS:
		var area: Rect2 = state.targets[key]
		var ink := P.tab_pill(c, area, state.tab == key, state.hot == key, state.focus == key)
		P.Icons.draw(c, "user" if key == "features" else "wardrobe", area.position + Vector2(31, 23), 25, ink)
		Type.centered(c, area.grow_individual(-54, 0, -54, 0), L.t(key.capitalize(), "pilot"), 22, ink)


static func _stage(c: Control, studio: Studio, state: Dictionary) -> void:
	var r := STAGE
	c.draw_style_box(P.frame(Color("c4e4dc"), P.RULE, 0, 0, 18, 2), r)
	# The arch and the two engraved wakes echo the arrival gate. Keep the
	# centre clear and the contact shadow just under the canvas shoes.
	var centre := r.get_center() + Vector2(0, -56)
	c.draw_circle(centre, 145, Color("e6f2df"), true, -1, true)
	c.draw_arc(centre, 145, PI * .75, PI * 2.25, 96, Color("fff6cd"), 8, true)
	c.draw_arc(centre, 151, PI * .75, PI * 2.25, 96, Color("af8952"), 1.8, true)
	for line in 2:
		var wake := PackedVector2Array()
		for i in 49:
			var f := float(i) / 48.0
			wake.append(r.position + Vector2(12 + (r.size.x - 24) * f,
					301 + 16 * line + 10 * sin(TAU * f)))
		c.draw_polyline(wake, Color("f6fae6"), 3.0, true)
	if studio.zoom == 0:
		var foot := r.get_center() + Vector2(0, r.size.y * .455)
		for i in 3:
			var oval := PackedVector2Array()
			for j in 48:
				oval.append(foot + Vector2.from_angle(j * TAU / 48) * Vector2(96 - 17 * i, 13 - 3 * i))
			c.draw_colored_polygon(oval, Color("234f4319"))
	if studio.main:
		c.draw_texture_rect(studio.main, r, false)
	Seal.photo(c, PHOTO, studio.portrait, true)
	for key: String in ["stage", "photo"]:
		if state.focus == key or state.hot == key:
			var colour := P.HONEY if state.focus == key else P.SEA
			c.draw_style_box(P.frame(Color.TRANSPARENT, colour, 0, 0, 16 if key == "stage" else 7, 3),
					state.targets[key])


static func _tools(c: Control, studio: Studio, state: Dictionary) -> void:
	for i in 4:
		var key: String = TOOLS[i]
		var area: Rect2 = state.targets[key]
		var disabled: bool = state.pending or not studio.available(key)
		var ink := P.command(c, area, false, state.focus == key, state.hot == key,
				state.pressed == key, false, disabled)
		P.Icons.draw(c, ["back", "next", "minus", "plus"][i], area.get_center(), 26, ink)
		if i % 2 == 0:
			var middle := Rect2(area.end.x, area.position.y, PHOTO.size.x - 2 * area.size.x, area.size.y)
			var factor: float = Studio.SHOTS[0].x / Studio.SHOTS[studio.zoom].x
			Type.centered(c, middle.grow(-3), t("Turn") if i == 0 else "×%.1f" % factor, 21, P.HEAD)
	var text := verb("frame", studio.zoom, false)
	var toggle_ink := P.command(c, TOGGLE, false, state.focus == "frame", state.hot == "frame",
			state.pressed == "frame", false, state.pending)
	P.Icons.draw(c, "camera", TOGGLE.position + Vector2(29, 28), 24, toggle_ink)
	Type.centered(c, TOGGLE.grow_individual(-47, 0, -14, 0), text, 21, toggle_ink)


static func _swatches(c: Control, field: String, look: Dictionary, state: Dictionary) -> void:
	var colours: Array = Look.CHOICES[field]
	for i in colours.size():
		var key := field + "/" + str(i)
		var at: Vector2 = state.targets[key].get_center() - Vector2(0, 1)
		var paint := Color(colours[i])
		var chosen: bool = colours[i] == look[field]
		var size := 16.0 if chosen or state.hot == key else 14.0
		c.draw_circle(at, size + 2, P.HEAD if chosen or state.hot == key else P.RULE, true, -1, true)
		c.draw_circle(at, size, paint, true, -1, true)
		if chosen:
			var stroke := P.CREAM if paint.get_luminance() < .55 else P.INK
			c.draw_polyline(PackedVector2Array([at + Vector2(-8, 0), at + Vector2(-2, 6),
					at + Vector2(8, -6)]), stroke, 3.5, true)


static func _field(c: Control, field: String, look: Dictionary, state: Dictionary) -> void:
	var r: Rect2 = state.targets[field]
	var focused: bool = state.focus == field
	var hot: bool = state.hot.get_slice("/", 0) == field
	c.draw_style_box(P.row_skin(focused or hot, focused), r)
	var caption := _caption(field, look)
	if field.ends_with("Color"):
		Type.centered(c, Rect2(r.position + Vector2(8, 2), Vector2(r.size.x - 16, 23)), caption, 19, P.HEAD)
		_swatches(c, field, look, state)
		return
	for side: String in ["prev", "next"]:
		var key := field + "/" + side
		var at: Vector2 = state.targets[key].get_center()
		var over: bool = state.hot == key or state.pressed == key
		c.draw_circle(at, 21, P.HEAD if over else P.CREAM, true, -1, true)
		P.Icons.draw(c, "back" if side == "prev" else "next", at, 23, P.CREAM if over else P.HEAD)
	var choices: Array = Look.CHOICES[field]
	var index := choices.find(look[field])
	var middle := r.grow_individual(-59, 0, -59, 0)
	var label := caption + "   ·   %d / %d" % [index + 1, choices.size()]
	var text := t("Tee and breeches") if look[field] == "everyday-tee" \
			else L.t(String(look[field]).replace("-", " ").capitalize(), "pilot")
	Type.centered(c, Rect2(middle.position + Vector2(0, 3), Vector2(middle.size.x, 25)), label, 18, P.HEAD)
	Type.centered(c, middle.grow_individual(0, -25, 0, -2), text, 23, P.INK)


static func paint(c: Control, look: Dictionary, studio: Studio, state: Dictionary) -> void:
	_header(c, state)
	_stage(c, studio, state)
	_tools(c, studio, state)
	for field: String in state.rows:
		_field(c, field, look, state)
	var ink := P.command(c, P.ACTION, true, state.focus == "confirm", state.hot == "confirm",
			state.pressed == "confirm", false, state.pending)
	var action := L.t("Saving…", "pilot-card") if state.pending else verb("confirm", studio.zoom, state.retry)
	Type.centered(c, P.ACTION.grow_individual(-16, 0, -16, 0), action, 24, ink)
	P.pill(c, P.FOOTER, P.HEAD)
	P.legend(c, state.hints, Strip.STRIP)
