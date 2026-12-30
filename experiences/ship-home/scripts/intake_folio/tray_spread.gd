# SPDX-License-Identifier: GPL-3.0-or-later
extends RefCounted
## Shop columns on the left, the pilot's inventory on the right. The wells
## keep their positions even when the middle one is the first to be emptied.
const P = preload("../world_paper.gd")
const Type = preload("../kit_folio/plate.gd")
const Seal = preload("../pilot_card/insignia.gd")
const Intake = preload("spread.gd")
const Art = preload("tray_art.gd")
const L = preload("../game_language.gd")
const IDS := ["uniform", "key", "pass"]
const COMMANDS := {"take": P.ACTION, "all": P.DECISION}
const BAG := Rect2(P.INSPECTOR.position.x, P.ACTION.position.y - P.LIST_GAP - 88,
		P.INSPECTOR.size.x, 88)


static func t(source: String) -> String:
	return L.t(source, "arrival-tray")


static func verb(key: String) -> String:
	match key:
		"back": return L.t("Close", "services-paper")
		"all": return t("Take all")
		"previous": return L.t("Previous page", "activities-paper")
		"next": return L.t("Next page", "activities-paper")
	return t("Take")


static func slot(id: String) -> Rect2:
	return Rect2(P.GRID + Vector2(IDS.find(id) * P.PITCH.x, 0), Vector2.ONE * P.TILE.x)


static func targets(items: Array, bag_size: int, pending: bool) -> Dictionary:
	var boxes := {"back": P.BACK_HIT}
	if pending:
		return boxes
	for id: String in items:
		boxes[id] = slot(id)
	if not items.is_empty():
		boxes.merge(COMMANDS)
	if bag_size > 1:
		boxes.previous = Rect2(BAG.position.x, BAG.end.y - 56, 64, 56)
		boxes.next = Rect2(BAG.end.x - 64, BAG.end.y - 56, 64, 56)
	return boxes


static func _short(id: String, room: String) -> String:
	match id:
		"uniform": return Intake.t("Uniform")
		"key": return t("Key · %s") % room
	return t("Pass")


static func _title(id: String, packet: Dictionary) -> String:
	match id:
		"uniform": return Intake.outfit_name(packet.outfit)
		"key": return t("Room key · %s") % packet.room
		"pass": return L.t("Temporary pass", "pilot-card") + "  ·  " + packet.name
	return t("The tray is empty")


static func _purpose(id: String) -> String:
	match id:
		"uniform": return t("Put on your uniform in Wardrobe. You’ll get a separate suit for training.")
		"key": return t("Your dorm key. It’ll still open your door when you come back.")
		"pass": return t("Show your pass to introduce yourself. As you progress through the course, it opens more doors.")
	return t("Find your uniform in Wardrobe and your key and pass in Documents.")


static func _destination(id: String) -> String:
	return L.t("Wardrobe", "wardrobe") if id == "uniform" else t("Documents")


static func _well(c: Control, id: String, packet: Dictionary, state: Dictionary) -> void:
	var r := slot(id)
	var empty: bool = id not in packet.items
	var selected: bool = state.key == id
	var skin := P.row_skin(selected, state.focus == id, empty, false, 21)
	if state.hot == id and not selected:
		skin.bg_color = P.FERN
	if state.pressed == id:
		skin.bg_color = P.SOFT
	c.draw_style_box(skin, r)
	var center := r.get_center() + Vector2(0, -32)
	if empty:
		c.draw_circle(center, 47, P.RULE, false, 2, true)
		c.draw_line(center - Vector2(15, 0), center + Vector2(15, 0), P.MUTED, 3, true)
		Type.centered(c, Rect2(r.position.x, r.end.y - 69, r.size.x, 53),
				L.t("Empty", "kit-folio"), 22, P.MUTED)
		return
	c.draw_circle(center, 50, P.CREAM, true, -1, true)
	Art.draw(c, id, packet.outfit, center, 96)
	var label := Rect2(r.position.x + 7, r.end.y - 74, r.size.x - 14, 36)
	Type.centered(c, label, _short(id, packet.room), 24)
	label.position.y += 32
	Type.centered(c, label, "→ " + _destination(id), 20, P.HEAD)


static func _tray(c: Control, packet: Dictionary, state: Dictionary) -> void:
	var count := Rect2(P.CATALOGUE.end.x - 175, P.TITLE_Y - 20, 175, 40)
	P.page_heading(c, P.CATALOGUE.grow_individual(0, 0, -190, 0), "ticket", t("Reception tray"), true)
	P.pill(c, count, P.SOFT if state.count else P.FOG)
	Type.centered(c, count.grow_individual(-8, 0, -8, 0), t("Left in tray · %d") % state.count, 20, P.HEAD)
	for id: String in IDS:
		_well(c, id, packet, state)
	var top := slot(IDS[0]).end.y + P.LIST_GAP
	var info := Rect2(P.CATALOGUE.position.x, top, P.CATALOGUE.size.x, P.DECISION.position.y - P.LIST_GAP - top)
	if state.error:
		var room := 37 if state.count else 62
		Type.words(c, info.grow_individual(0, 0, 0, -room), state.message, 22, P.ROSE, 900, 3)
		Type.words(c, Rect2(info.position.x, info.end.y - room, info.size.x, room),
				t("Try again or come back later.") if state.count else _purpose(""), 21, P.HEAD, 900, 2)
		return
	Type.words(c, Rect2(info.position, Vector2(info.size.x, 61)),
			_title(state.key, packet), 26, P.HEAD, 1000, 2)
	var note := L.t("Saving…", "pilot-card") if state.pending else _purpose(state.key)
	Type.words(c, info.grow_individual(0, -61, 0, 0), note, 22, P.INK, 850, 3)


static func _heading(c: Control, r: Rect2, icon: String, title: String) -> void:
	P.Icons.draw(c, icon, r.position + Vector2(14, 16), 23, P.HEAD)
	Type.words(c, Rect2(r.position + Vector2(34, 0), Vector2(r.size.x - 34, 32)), title, 22, P.HEAD, 950)


static func _section(c: Control, r: Rect2, ids: Array, packet: Dictionary) -> void:
	_heading(c, r, "wardrobe" if ids[0] == "uniform" else "ticket", _destination(ids[0]))
	var entries := []
	for id: String in ids:
		if id not in packet.items:
			entries.append(id)
	var box := r.grow_individual(0, -32, 0, 0)
	c.draw_style_box(P.frame(P.FOG if entries.is_empty() else P.PAPER, P.RULE, 0, 0, 16, 1), box)
	if entries.is_empty():
		Type.centered(c, box, t("Still in the tray"), 20, P.MUTED)
		return
	var h := box.size.y / entries.size()
	for i: int in entries.size():
		var id: String = entries[i]
		var row := Rect2(box.position + Vector2(0, i * h), Vector2(box.size.x, h))
		if i > 0:
			c.draw_line(row.position + Vector2(15, 0), row.position + Vector2(row.size.x - 15, 0), P.RULE, 1.5)
		Art.draw(c, id, packet.outfit, row.position + Vector2(37, h * 0.5), minf(h - 8, 60))
		Type.words(c, row.grow_individual(-75, 0, -10, 0), _title(id, packet), 21, P.INK, 900, 2)


static func _inventory(c: Control, packet: Dictionary, state: Dictionary) -> void:
	P.page_heading(c, P.INSPECTOR, "bag", L.t("Inventory", "notebook"))
	var top := P.LIST_TOP - 8
	var bottom: float = (P.ACTION.position.y if packet.bag.is_empty() else BAG.position.y) - P.LIST_GAP
	var h := floorf((bottom - top - 64 - P.LIST_GAP) / 3.0)
	var docs := Rect2(P.INSPECTOR.position.x, top, P.INSPECTOR.size.x, 32 + 2 * h)
	var closet := Rect2(docs.position.x, docs.end.y + P.LIST_GAP, docs.size.x, 32 + h)
	_section(c, docs, ["key", "pass"], packet)
	_section(c, closet, ["uniform"], packet)
	if packet.bag.is_empty():
		return
	_heading(c, BAG, "bag", t("Bag"))
	var name_area := BAG.grow_individual(0, -32, 0, 0)
	if packet.bag.size() > 1:
		Type.words(c, Rect2(BAG.end.x - 126, BAG.position.y, 126, 32),
				"%d / %d" % [state.bag_index + 1, packet.bag.size()], 19, P.MUTED, 900, 1, HORIZONTAL_ALIGNMENT_RIGHT)
		if state.targets.has("previous"):
			for key: String in ["previous", "next"]:
				var r: Rect2 = state.targets[key]
				var ink := P.command(c, r, false, key == state.focus, key == state.hot, key == state.pressed)
				P.Icons.draw(c, "back" if key == "previous" else "next", r.get_center(), 24, ink)
			name_area = name_area.grow_individual(-72, 0, -72, 0)
	Type.centered(c, name_area, packet.bag[state.bag_index], 20, P.INK, 2)


static func paint(c: Control, packet: Dictionary, state: Dictionary) -> void:
	var place := L.t("Threshold Isle", "pilot-card") + "  ·  " + Intake.t("Reception")
	P.spread(c, place, "", verb("back"), state.focus == "back", state.hot == "back")
	Seal.fold(c)
	_tray(c, packet, state)
	_inventory(c, packet, state)
	for key: String in COMMANDS:
		var r: Rect2 = COMMANDS[key]
		var ink := P.command(c, r, key == "take", state.focus == key, state.hot == key,
				state.pressed == key, false, not state.targets.has(key))
		Type.centered(c, r.grow_individual(-14, 0, -14, 0), verb(key), 24, ink)
	P.pill(c, P.FOOTER, P.HEAD)
	P.legend(c, state.hints, Intake.STRIP)
