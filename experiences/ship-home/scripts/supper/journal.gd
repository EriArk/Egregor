# SPDX-License-Identifier: GPL-3.0-or-later
extends RefCounted
## The invitation belongs to the host of the table. The book keeps no copy
## in the save, and only an explicit pin makes it a destination on foot.
const L := preload("../game_language.gd")
const Receipt := preload("receipt.gd")
const Company := preload("company.gd")
const Words := preload("words.gd")
const KEY := Receipt.KEY
const SITE := Receipt.SITE

static func t(source: String) -> String:
	return L.t(source, "supper-book")

static func snapshot(h) -> Dictionary:
	if not h.get(&"supper") or h.profile == "" or h.store.owner != h.profile \
			or not is_instance_valid(h.store.pilot) or h.store.pilot.profile != h.profile \
			or h.crew.bridge.guest or h.crew.seat or h.flight.remote_helm: return {}
	return h.supper.invitation(h)

static func row(h, archive := false) -> Dictionary:
	var info := snapshot(h)
	if info.get("stage") != ("kept" if archive else "invite"): return {}
	var tip := t("Echo Orchard · Past Pier 03")
	if archive: tip = t("One clock. Its red and blue second hands are 40 seconds apart.")
	return {"key": KEY, "title": t("Dinner for Four"), "art": "concourse" if archive else "orchard",
		"goal": -1 if archive else SITE, "pay": 0, "tip": tip, "steps": [[tip, archive]],
		"drop": "", "locked": "", "dinner": true, "info": info.duplicate(true),
		"pilot": h.profile, "session": h.store.pilot.get_instance_id()}

static func append_pages(book) -> void:
	if book.tab == book.LATER: return
	var page := row(book.ship, book.archive)
	if not page.is_empty(): book.pages.append(page)

static func current(h, page: Dictionary) -> bool:
	return page.key == KEY and page.pilot == h.profile and is_instance_valid(h.store.pilot) \
		and page.session == h.store.pilot.get_instance_id() and page.info == snapshot(h)

static func waypoint(h, page: Dictionary) -> Vector3:
	if page.goal != SITE or not current(h, page): return Vector3.INF
	return h.supper.waypoint(h)

static func act(book, page: Dictionary, slot: int) -> bool:
	return preload("../journal_route.gd").act(book, page, slot, page.goal == SITE and current(book.ship, page))

static func badge(page: Dictionary, tracked: bool) -> String:
	if tracked: return L.t("TRACKING", "voyage")
	return L.t("LOGGED", "voyage") if page.info.stage == "kept" else t("Invitation")

static func present(book, page: Dictionary) -> void:
	# A different pin may have been chosen on the preceding spread.
	page.pin = book.ship.store.tracked_job
	page.guide = book.ship.training.voyage
	if book.archive and page.info.get("photo") == Receipt.SOUVENIR:
		book.photo = Words.photo()

static func postcard(book) -> void:
	# Keep both second hands, the timetable and the train inside the mount.
	if book.photo:
		book.draw_texture_rect(book.photo, Rect2(16, 9, 408, 229.5), false)
	else:
		book.box(Rect2(16, 9, 408, 229.5), book.POOL, 4)
		book.Icons.draw(book, "station", Vector2(220, 92), 74, book.TEAL)
		book.text(Vector2(26, 176), t("The waiting hall"), 25, book.INK, 388, HORIZONTAL_ALIGNMENT_CENTER)

static func notes(book, page: Dictionary) -> void:
	if book.archive:
		_memory(book, page.info)
		return
	book.text(Vector2(693, 166), t("Tisa, the café cook"), 27, book.INK, 436)
	book.Paper.lines(book, Rect2(693, 186, 436, 126),
		t("Tisa invited me and two neighbors to dinner. An embroidered napkin hangs at the entrance to the first gazebo by the water."), 22, book.INK)
	book.draw_dashed_line(Vector2(693, 324), Vector2(1125, 324), book.Paper.LINE, 2., 6.)
	book.Paper.lines(book, Rect2(693, 340, 436, 115),
		t("I could bring a dish from my galley or herbs from the garden. If the village has food to spare, I can lend Tisa a hand."), 21, book.TEAL)
	var note: String = book.message
	if note == "" and not book.ship.store.writable:
		note = L.t("Saving is unavailable. Reopen this profile to try again.", "witness-talk")
	elif note == "" and page.guide and page.pin != KEY:
		note = L.t("Tracking pauses the voyage guide. Resume it in the Journal.", "grass-journal")
	if note != "": book.Paper.lines(book, Rect2(693, 462, 436, 66), note, 19, book.PLUM)

static func _memory(book, info: Dictionary) -> void:
	var names := PackedStringArray()
	for id: String in info.people: names.append(Company.title(id))
	var dish := Words.dish(info.sku)
	book.text(Vector2(693, 166), dish, 27, book.INK, 436)
	book.Paper.lines(book, Rect2(693, 186, 436, 64), "  ·  ".join(names), 22, book.TEAL)
	book.Paper.lines(book, Rect2(693, 258, 436, 87),
		t("We lingered at the table, passing the old café photo from hand to hand."), 22, book.INK)
	book.Paper.lines(book, Rect2(693, 352, 436, 120),
		t("Our ferry, Reed 03. But where’s that waiting hall? A plank covers one departure between 9:15 and 11:15."), 22, book.INK)
	book.draw_dashed_line(Vector2(693, 487), Vector2(1125, 487), book.Paper.LINE, 2., 6.)
	book.Paper.lines(book, Rect2(693, 506, 436, 94),
		t("Next time we eat together, I can fish off Pier 03 and cook the catch in the ship’s galley."), 20, book.PLUM)
