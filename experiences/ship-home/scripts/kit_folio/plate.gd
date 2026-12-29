# SPDX-License-Identifier: GPL-3.0-or-later
extends RefCounted
## Inspector and captions use the same shaped runs as the pilot's card.
const P = preload("../world_paper.gd")
const Type = preload("../pilot_card/spread.gd")
const Entries = preload("counter.gd")
const Catalog = Entries.Catalog
const X := P.INSPECTOR.position.x
const W := P.INSPECTOR.size.x
const PHOTO := Rect2(X, P.LIST_TOP, W, 158)
const METRICS := {"reach": "Reach", "power": "Power", "cycle": "Cycle", "zoom": "Zoom",
	"spread": "Spread", "cooling": "Cooling", "recoil": "Recoil", "capacity": "Capacity",
	"guard": "Block", "parry": "Parry", "recovery": "Recovery", "arc": "Arc",
	"reload": "Reload", "condition": "Condition", "price": "Ready-made"}
const MOD_METRICS := {"balance": ["recovery", "recoil"], "guard": ["guard", "parry"],
	"sink": ["cooling"], "sight": ["zoom", "spread"], "lens": ["reach"], "line": ["reach"]}
const MOD_ICONS := {"balance": "tune", "guard": "shield", "sight": "focus", "sink": "charge",
	"line": "fish", "lens": "scan"}


static func t(words: String) -> String:
	return Entries.t(words)


static func words(c: Control, r: Rect2, text: String, px: int, ink := P.INK, weight := 900,
		lines := 1, align := HORIZONTAL_ALIGNMENT_LEFT) -> void:
	if text.is_empty():
		return
	var run := Type.compose(text, r, px, weight, lines)
	var font := P.face(weight)
	var height := font.get_height(run.px)
	var y: float = r.get_center().y - height * run.lines.size() * 0.5 + font.get_ascent(run.px)
	for line: String in run.lines:
		c.draw_string(font, Vector2(r.position.x, roundf(y)), line, align, r.size.x, run.px, ink)
		y += height


static func centered(c: Control, r: Rect2, text: String, px: int, ink := P.INK, lines := 1) -> void:
	words(c, r, text, px, ink, 950, lines, HORIZONTAL_ALIGNMENT_CENTER)


static func _rack(c: Control, area: Rect2) -> void:
	# A ship rail with brass brackets behind the actual wall-pose model.
	c.draw_style_box(P.frame(Color("254b49"), Color("577973"), 0, 0, 20, 2), area)
	for i in 4:
		var y := area.position.y + 13 + i * 34
		var strip := Rect2(area.position.x + 9, y, area.size.x - 18, 30)
		c.draw_style_box(P.frame(Color("345956") if i % 2 else Color("315350"), Color.TRANSPARENT, 0, 0, 8, 0), strip)
		c.draw_line(strip.position + Vector2(13, 1), strip.position + Vector2(strip.size.x - 13, 1), Color("4e7369"), 1.2, true)
	for side: int in [-1, 1]:
		var center := area.get_center() + Vector2(105 * side, 0)
		P.pill(c, Rect2(center - Vector2(8, 61), Vector2(16, 122)), Color("be8856"), Color("8c6235"), 1)
		for y: int in [-52, 52]:
			c.draw_circle(center + Vector2(0, y), 4, P.SUN, true, -1, true)
		P.pill(c, Rect2(center - Vector2(18, -9), Vector2(36, 11)), Color("edbd7e"))


static func _art(c: Control, area: Rect2, texture: Texture2D, sku: String, icon: String, stored := false) -> void:
	var dark := sku == "hands" or sku in Catalog.MODS
	var fill := P.HEAD if dark else Color("e2eada")
	var line := Color("75b5a1") if dark else Color("bed4c2")
	c.draw_style_box(P.frame(fill, line, 0, 0, 22, 1), area)
	var middle := area.get_center()
	var radius := area.size.y * 0.41
	c.draw_circle(middle, radius, Color(P.CREAM, 0.10 if dark else 0.58), true, -1, true)
	for side: int in [-1, 1]:
		var start := middle + Vector2((area.size.x * 0.5 - 18) * side, 0)
		for tick in range(-3, 4):
			var point := start + Vector2(0, tick * 9)
			c.draw_line(point, point - Vector2(side * (12 if tick == 0 else 5), 0), line, 1.6, true)
	if stored:
		_rack(c, area)
	if texture:
		var extent := texture.get_size()
		var scale := minf((area.size.x - 36.0) / extent.x, (area.size.y - 6.0) / extent.y)
		if sku == "hands":
			scale *= 0.67
		var span := extent * scale
		var box := Rect2(middle - span * 0.5, span)
		c.draw_texture_rect(texture, Rect2(box.position + Vector2(1, 3), span), false, Color("123e3725"))
		c.draw_texture_rect(texture, box, false)
	else:
		c.draw_arc(middle, radius, 0.0, TAU, 48, line, 2.0, true)
		for i in 12:
			var at := Vector2.RIGHT.rotated(i * TAU / 12.0) * radius
			c.draw_circle(middle + at, 3.0, P.SUN if dark else P.SEA, true, -1, true)
		P.Icons.draw(c, MOD_ICONS.get(sku, icon), middle, radius * 1.26, P.CREAM if dark else P.HEAD)


static func stats(thing: Dictionary) -> Dictionary:
	var profile := Catalog.stats(thing.sku, thing.mods)
	profile.cycle = profile.windup + profile.active + profile.recovery
	profile.condition = thing.get("condition", Entries.Bench.MAX_CONDITION)
	if profile.family == "tool":
		for key: String in ["power", "cycle", "guard", "parry", "arc", "recovery"]:
			profile.erase(key)
	if profile.family != "ranged":
		for key: String in ["capacity", "zoom", "spread", "recoil", "reload", "cooling"]:
			profile.erase(key)
	elif profile.heat == 0.0:
		profile.erase("cooling")
	if profile.price == 0:
		profile.erase("price")
	return profile


static func metric(stats_row: Dictionary, field: String) -> String:
	if not stats_row.has(field):
		return "—"
	var value: float = stats_row[field]
	match field:
		"reach": return t("%s m") % String.num(value, 2)
		"cycle", "recovery", "parry", "reload": return t("%s s") % String.num(value, 3)
		"capacity": return str(int(value)) if value > 0 else "—"
		"guard": return "%.0f%%" % (value * 100)
		"condition": return "%.1f%%" % (value * 100.0 / Entries.Bench.MAX_CONDITION)
		"zoom": return "×" + String.num(value, 2)
		"spread", "arc": return String.num(value, 2) + "°"
		"price": return Entries.money(int(value))
	return String.num(value, 2)


static func compare_fields(left: Dictionary, right: Dictionary) -> Array:
	var fields := []
	if left.sku == right.sku:
		for sku: String in left.mods + right.mods:
			if (sku in left.mods) != (sku in right.mods):
				fields.append_array(MOD_METRICS[sku])
	var a := stats(left)
	var b := stats(right)
	var candidates := ["reach", "power", "cycle"]
	if a.family == "melee" and b.family == "melee":
		candidates.append_array(["parry", "guard", "arc"])
	elif a.family == "ranged" and b.family == "ranged":
		candidates.append_array(["capacity", "reload", "spread", "zoom"])
	else:
		candidates.append_array(["capacity", "guard", "parry"])
	candidates.append_array(["price", "condition"])
	if left.get("condition", -1) != right.get("condition", -1):
		fields.append("condition")
	for field: String in candidates:
		if field not in fields and (a.has(field) or b.has(field)) and fields.size() < 6:
			fields.append(field)
	return fields


static func _compare(c: Control, pages: Entries, row: Dictionary, texture: Texture2D) -> void:
	var a: Dictionary = row.before
	var b: Dictionary = row.thing
	var base := stats(a)
	var result := stats(b)
	var same: bool = a.sku == b.sku and a.id == b.id
	var label: String = pages.title(a) if same else t("A  ·  %s") % pages.title(a)
	words(c, Rect2(X, 124, W, 32), label, 22, P.MUTED)
	words(c, Rect2(X, 155, W, 37), row.get("module", row.label) if same else t("B  ·  %s") % pages.title(b), 24, P.HEAD, 1000)
	_art(c, Rect2(X, P.LIST_TOP, W, 107), texture, b.sku, row.icon)
	var y := 309.0
	words(c, Rect2(X, y, 162, 28), t("Base values"), 17, P.MUTED)
	centered(c, Rect2(X + 163, y, 118, 28), t("Before") if same else t("A"), 19, P.MUTED)
	centered(c, Rect2(X + 282, y, 118, 28), t("After") if same else t("B"), 19, P.HEAD)
	y += 29.0
	for field: String in compare_fields(a, b):
		var first := metric(base, field)
		var second := metric(result, field)
		c.draw_line(Vector2(X, y), Vector2(X + W, y), P.LINE, 1.2)
		words(c, Rect2(X, y, 161, 31), t(METRICS[field]), 19, P.MUTED, 850)
		centered(c, Rect2(X + 163, y, 118, 31), first, 19)
		centered(c, Rect2(X + 282, y, 118, 31), second, 20, P.TONES[2] if first != second else P.HEAD)
		y += 31.0


static func _summary(c: Control, thing: Dictionary) -> void:
	var metrics := stats(thing)
	var fields := ["reach", "power", "cycle"]
	if metrics.family == "tool":
		fields = ["reach", "condition"]
	if thing.has("condition") and thing.source != "body" and metrics.family != "tool":
		fields[2] = "condition"
	var width := W / fields.size()
	for i: int in fields.size():
		var field: String = fields[i]
		var x := X + width * i
		var tint := P.ROSE if field == "condition" and metrics.condition < 200 else P.HEAD
		centered(c, Rect2(x, 458, width, 27), t(METRICS[field]), 18, P.MUTED)
		centered(c, Rect2(x, 485, width, 36), metric(metrics, field), 23, tint)
		if i:
			c.draw_line(Vector2(x, 466), Vector2(x, 514), P.LINE, 1.5)


static func inspect(c: Control, pages: Entries, row: Dictionary, texture: Texture2D,
		decision: bool) -> void:
	var thing: Dictionary = row.thing
	if thing.is_empty():
		centered(c, Rect2(X, 137, W, 49), row.label, 24, P.HEAD, 2)
		_art(c, PHOTO, null, "", row.icon)
		centered(c, Rect2(X, 371, W, 131), row.note if row.note != "" else row.sub, 22, P.MUTED, 4)
		return
	if row.has("before") and not decision:
		_compare(c, pages, row, texture)
		return
	var card := pages.card(thing.sku)
	words(c, Rect2(X, 124, W, 40), pages.title(thing), 27, P.HEAD, 1000)
	words(c, Rect2(X, 164, W, 30), card.maker + "  ·  " + card.brand, 20, P.MUTED)
	_art(c, PHOTO, texture, thing.sku, row.icon, thing.get("on_wall", false))
	var note: String = row.note if row.note != "" else card.description
	var muted: bool = row.get("disabled", false) or row.get("reason", "") != ""
	if decision and row.command.kind == "trade" and row.command.offer.kind in ["customize", "order", "craft"] \
			and thing.sku not in Catalog.MODS:
		for i: int in Entries.Bench.STYLE.size():
			var field: String = Entries.Bench.STYLE[i]
			var y := 364.0 + i * 32
			words(c, Rect2(X, y, 125, 32), t(Entries.STYLE[field]), 19, P.MUTED)
			words(c, Rect2(X + 128, y, W - 128, 32), Entries.style_value(field, thing[field]),
				20, P.HEAD, 950, 1, HORIZONTAL_ALIGNMENT_RIGHT)
		return
	if thing.sku in Catalog.MODS:
		words(c, Rect2(X, 367, W, 35), card.purpose, 23, P.HEAD)
		words(c, Rect2(X, 403, W, 116), note, 21, P.ROSE if muted else P.INK, 850, 4)
		return
	words(c, Rect2(X, 359, W, 29), card.controls, 20, P.HEAD)
	words(c, Rect2(X, 387, W, 67), note, 19, P.ROSE if muted else P.INK, 850, 3)
	_summary(c, thing)
