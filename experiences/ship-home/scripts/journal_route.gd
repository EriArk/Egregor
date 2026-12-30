# SPDX-License-Identifier: GPL-3.0-or-later
extends RefCounted
## Optional jobs. Revalidate a visible command after confirmation or a pilot
## change. Only the regular journal may give the helm a course.
const L := preload("game_language.gd")


static func act(book, page: Dictionary, slot: int, fresh: bool) -> bool:
	if not book.Grass.visible_slot(book, page, slot) or slot >= book.action_keys.size(): return true
	var h = book.ship
	if book.reader != h.profile or not fresh:
		book.open()
		return true
	var key: String = book.action_keys[slot]
	var tracking: bool = h.store.tracked_job == page.key
	var keys := ["Untrack" if tracking else "Track"]
	if page.goal >= 0:
		keys.append("Route")
		if book.mode == "route":
			keys = ["Back"] if book.Entries.route_problem(h, page) != "" else ["Plot course", "Back"]
	if book.tab != book.ACTIVE or book.mode not in ["", "route"] or (book.mode == "route" and page.goal < 0) \
			or page.pin != h.store.tracked_job or page.guide != h.training.voyage \
			or keys != book.action_keys or book.actions[slot].text != book.Grass.label(key):
		book.section(book.tab, false)
		book.select_job(page.key)
		return true
	if key in ["Route", "Plot course", "Back"]: return false
	if not h.store.writable or book.Entries.pin(h, "" if tracking else page.key) != "":
		book.message = L.t("Could not save. Try again.", "return-flight")
		book.highlight(slot)
		return true
	book.message = L.t("Tracker hidden" if tracking else "Next step pinned", "voyage")
	if not tracking and h.training.voyage and h.store.tracked_job == page.key:
		h.training.trip.checkpoint()
		h.training.stop()
		book.message = L.t("Guide paused. Resume in Journal.", "orchard")
	book.present(slot)
	return true
