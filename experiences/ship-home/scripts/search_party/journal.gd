# SPDX-License-Identifier: GPL-3.0-or-later
extends RefCounted
## One private spread. The receipt is a link, never proof of field work.
const Case = preload("case.gd")
const Entries = preload("../journal_entries.gd")
const L = preload("../game_language.gd")

static func t(source: String) -> String:
	return L.t(source, "grass-journal")

static func title() -> String:
	return t("Among the Grass")

static func snapshot(h) -> Dictionary:
	if not h.get(&"search"): return {}
	return h.search.journal(h)

static func _trackable(info: Dictionary) -> bool:
	return not info.is_empty() and info.stage not in ["offer", "later"] \
		and (info.stage != "done" or info.follow != "")

static func _tip(info: Dictionary) -> String:
	var facts: Dictionary = info.facts
	match info.stage:
		"offer": return t("Echo Orchard · Search for Lio Tei")
		"later": return t("Resume the search whenever you like.")
		"field": return t("Go ashore on Echo Orchard")
		"search":
			if facts.has("boot") or facts.has("witness") or facts.has("observe"):
				return t("Follow the path to the spring")
			return t("Look under the bower or ask the florist")
		"decide": return t("Talk to Lio at the spring")
		"return": return t("Return to your transport")
		"done":
			if info.follow == "rain-bower": return t("Compare notes at the bower")
			if info.follow == "herd-spring": return t("Compare notes at the spring")
	return t("Observations compared")

static func _entry(info: Dictionary) -> Dictionary:
	var tip := _tip(info)
	var row := Entries.entry(Case.KEY, title(), "reedhare", Case.SITE, 0, tip, [[tip, info.facts.has("compare")]])
	row.grass = true
	return row

static func active(h) -> Dictionary:
	var info := snapshot(h)
	return _entry(info) if _trackable(info) else {}

static func _section(book, info: Dictionary) -> int:
	if info.is_empty(): return -1
	if info.stage == "later": return book.LATER
	if info.stage == "done" and info.follow == "": return book.HISTORY
	return book.ACTIVE

static func append_pages(book) -> void:
	var h = book.ship
	var info := snapshot(h)
	# The tracker can also supply the short entry. Only the book owns this page.
	var index: int = book.pages.find_custom(func(item: Dictionary) -> bool: return item.key == Case.KEY)
	if index >= 0: book.pages.remove_at(index)
	if _section(book, info) != book.tab or not is_instance_valid(h.store.pilot): return
	var row := _entry(info)
	row.info = info
	row.pilot = h.profile
	row.session = h.store.pilot.get_instance_id()
	row.pin = h.store.tracked_job
	row.guide = h.training.voyage
	book.pages.append(row)

static func open_page(book, receipt: bool) -> void:
	var tab := _section(book, snapshot(book.ship))
	if tab < 0:
		book.section(book.tab, false)
		return
	book.section(tab, false)
	book.select_job(Case.KEY)
	book.grass_from_receipt = receipt

static func actions(book, row: Dictionary) -> Array:
	var h = book.ship
	var keys := []
	if _trackable(row.info):
		keys.append("Untrack" if h.store.tracked_job == Case.KEY else "Track")
		keys.append("Route")
	for op: String in ["accept", "later", "resume"]:
		if h.search.possible(h, op): keys.append(op)
	return keys

static func label(key: String) -> String:
	match key:
		"accept": return t("Look for Lio")
		"later": return t("Set aside")
		"resume": return L.t("Resume", "voyage")
	return L.t(key, "voyage")

static func visible_slot(book, row: Dictionary, slot: int) -> bool:
	var h = book.ship
	return book.is_visible_in_tree() and h.menu.page == "journal" and h.menu.journal == book \
		and h.paused and not h.closing and not h.transit_locked and not h.suspended_for_focus \
		and book.index >= 0 and book.index < book.pages.size() and is_same(book.pages[book.index], row) \
		and slot >= 0 and slot < book.actions.size() and book.actions[slot].is_visible_in_tree() \
		and not book.actions[slot].disabled

static func _current(book, row: Dictionary) -> bool:
	var h = book.ship
	if row.key != Case.KEY or row.goal != Case.SITE: return false
	var info := snapshot(h)
	if info != row.info or _section(book, info) != book.tab: return false
	if row.pin != h.store.tracked_job or row.guide != h.training.voyage: return false
	if book.mode == "route":
		var keys := ["Back"] if Entries.route_problem(h, row) != "" else ["Plot course", "Back"]
		return _trackable(info) and keys == book.action_keys
	return book.mode == "" and actions(book, row) == book.action_keys

# Only a current route preview may fall through to the book's normal helm controls.
static func act(book, row: Dictionary, slot: int) -> bool:
	if not visible_slot(book, row, slot) or slot >= book.action_keys.size(): return true
	var h = book.ship
	if book.reader != h.profile or row.pilot != h.profile or not is_instance_valid(h.store.pilot) \
			or row.session != h.store.pilot.get_instance_id():
		book.open()
		return true
	var key: String = book.action_keys[slot]
	if key == "Back":
		book.dismiss()
		return true
	if not _current(book, row) or book.actions[slot].text != label(key):
		open_page(book, book.grass_from_receipt)
		return true
	if key in ["Route", "Plot course"]: return false
	var notice := ""
	if key in ["accept", "later", "resume"]:
		if not h.search.act(h, key):
			book.message = L.t("Could not save. Try again.", "return-flight")
			book.highlight(slot)
			return true
		if key == "later": notice = L.t("Saved for later", "voyage")
	elif key in ["Track", "Untrack"]:
		var pin := key == "Track"
		if not h.store.writable or Entries.pin(h, Case.KEY if pin else "") != "":
			book.message = L.t("Could not save. Try again.", "return-flight")
			book.highlight(slot)
			return true
		notice = L.t("Next step pinned" if pin else "Tracker hidden", "voyage")
		if pin and h.training.voyage and h.store.tracked_job == Case.KEY:
			h.training.trip.checkpoint()
			h.training.stop()
			notice = L.t("Guide paused. Resume in Journal.", "orchard")
	else: return true
	open_page(book, book.grass_from_receipt)
	book.message = notice
	book.queue_redraw()
	return true

static func badge(row: Dictionary, tracked: bool) -> String:
	if tracked: return L.t("TRACKING", "voyage")
	match row.info.stage:
		"offer": return t("Field request")
		"later": return L.t("FOR LATER", "voyage")
		"done": return L.t("LOGGED", "voyage") if row.info.follow == "" else t("Follow-up")
	return L.t("NEXT STEP", "voyage")

static func route_note(issue: String) -> String:
	if issue == "Your ship is already here.": return L.t(issue, "voyage")
	if issue.begins_with("Drive cooling"): return L.t("Drive cooling", "helm")
	if issue == "Escape the tether or hold brake": return L.t(issue, "helm")
	return L.t(t(issue), "insets-paper")

static func _story(info: Dictionary) -> String:
	var facts: Dictionary = info.facts
	if facts.has("compare"):
		if info.outcome == "study":
			return t("Lio and I watched the spring together. Now I’ve got two readings side by side, one from the water’s edge and one from the bower.")
		return t("The team got Lio’s coordinates. I went back to the spring and made a fresh entry. Now we’ve got something to compare with his notes.")
	if info.outcome == "study":
		return t("How much rain falls by the bower? Lio wants a reading there to compare with the spring. Even zero would tell us something.")
	if info.outcome == "relay":
		return t("Lio’s staying by the spring. He’s counting on me to get his coordinates to the team. He’d like me to take another look at the water, too.")
	if facts.has("meet"):
		if facts.has("observe"):
			return t("Lio’s fine. Now I see why he lost track of time. We could go over my notes on the spring together. Or I can just relay his coordinates.")
		return t("Lio’s fine. He got so caught up watching the spring he missed his ride. I can relay his coordinates or take a look myself and bring him my notes.")
	if facts.has("witness"):
		return t("The florist knows Lio all right. Especially the mud on his boots. I’ll take her advice and follow the path from the bower to the spring.")
	if facts.has("boot") or facts.has("observe"):
		return t("The path runs down to the spring. If Lio’s watching something in the water, I might spot him from the bank.")
	if facts.has("enter"):
		return t("I’ll look for boot prints by the bower before the rain wipes them out. The florist at the quay might know which way Lio went.")
	return t("The ride back from Echo Orchard came in without Lio. Where would a naturalist wander off to? I’ll start on the path by the bower.")

static func _reading(note: Array) -> String:
	var place := t("Spring")
	match note[3]:
		"family": place = t("Family at the spring")
		"migrant": place = t("Migrant at the spring")
		"rain-bower": place = t("Bower")
	return t("%s · %02d:%02d · rain %d%%") % [place, floori(float(note[1]) / 60.), int(note[1]) % 60, note[2]]

# The Atlas keeps dated observations, not the current weather, footprints
# or an inferred bestiary unlock. Only a visited page asks for these notes.
static func atlas(h) -> String:
	var facts: Dictionary = snapshot(h).get("facts",{})
	var lines := PackedStringArray()
	if facts.has("boot") or facts.has("animal"):
		lines.append(t("Tracks when I found them"))
		if facts.has("boot"): lines.append(t("Boot print · %d s old · %03d°") % [facts.boot[1], facts.boot[2]])
		if facts.has("animal"): lines.append(t("Paw print · %d s old · %03d°") % [facts.animal[1], facts.animal[2]])
	for op in ["observe", "compare"]:
		if facts.has(op): lines.append(_reading(facts[op]))
	return "\n".join(lines)

static func _notes(facts: Dictionary) -> Array[String]:
	var lines: Array[String] = []
	if facts.has("observe"): lines.append(_reading(facts.observe))
	if facts.has("compare"): lines.append(_reading(facts.compare))
	if lines.size() < 2 and (facts.has("boot") or facts.has("animal")):
		var signs: Array[String] = []
		if facts.has("boot"): signs.append(t("Boot · %03d°") % facts.boot[2])
		if facts.has("animal"): signs.append(t("Paw · %03d°") % facts.animal[2])
		lines.append("     ".join(signs))
	if facts.has("return") and not facts.has("compare"):
		match facts["return"][1]:
			"lift": lines.append(t("Back at the lift"))
			"reed": lines.append(t("Back at the Reed pier"))
			"buggy": lines.append(t("Back at the buggy garage"))
	if lines.is_empty(): lines.append(t("Echo Orchard · On foot or by buggy"))
	return lines

# Two independent leads on a paid receipt. Only a deliberate referral
# may pin Sella. A later visit shows the real state of the search.
static func leads(book, row: Dictionary) -> void:
	book.text(Vector2(693, 165), Entries.place(Case.SITE), 29, book.INK, 436)
	var captions := [Entries.Through.t(book.ship, "Two apple trees"), title()]
	var lio := t("The last ride came back without Lio Tei. Has anyone seen him since he left the bower?") if row.leads.stage in ["offer", "field"] else _tip(row.leads)
	var notes_text := [t("Sella’s waiting at Pier 03 with a box. She needs a lift for the two young apple trees inside."), lio]
	for i in 2:
		var top := 210 + i * 155
		book.Icons.draw(book, "ship" if i == 0 else "pin", Vector2(707, top - 7), 24, book.TEAL)
		book.text(Vector2(732, top), captions[i], 23, book.TEAL, 397)
		book.Paper.lines(book, Rect2(693, top + 10, 436, 103), notes_text[i], 21, book.INK)
	book.draw_dashed_line(Vector2(693, 329), Vector2(1125, 329), Color("c6bea4"), 2., 6.)
	var note: String = book.message
	if note == "" and row.steps.size() > 1: note = row.steps[1][0]
	if note == "" and book.ship.training.voyage and book.ship.store.tracked_job == "":
		note = t("Tracking pauses the voyage guide. Resume it in the Journal.")
	if note != "": book.Paper.lines(book, Rect2(693, 483, 436, 62), note, 19, book.PLUM)

static func notes(book, row: Dictionary) -> void:
	book.text(Vector2(693, 166), t("Lio Tei · Field naturalist"), 27, book.INK, 436)
	book.Paper.lines(book, Rect2(693, 191, 436, 127), _story(row.info), 22, book.INK)
	book.draw_dashed_line(Vector2(693, 337), Vector2(1125, 337), Color("c6bea4"), 2., 6.)
	var lines := _notes(row.info.facts)
	for i in lines.size():
		book.text(Vector2(693, 372 + 34 * i), lines[i], 20, book.TEAL, 436)
	var note: String = book.message
	if note == "" and not book.archive:
		if not book.ship.store.writable: note = L.t("Saving is unavailable. Reopen this profile to try again.", "witness-talk")
		elif row.guide and _trackable(row.info) and row.pin != Case.KEY:
			note = t("Tracking pauses the voyage guide. Resume it in the Journal.")
	if note != "": book.Paper.lines(book, Rect2(693, 460, 436, 66), note, 19, book.PLUM)
