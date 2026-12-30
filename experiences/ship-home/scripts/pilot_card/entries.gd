# SPDX-License-Identifier: GPL-3.0-or-later
extends RefCounted
## One local reading of three already verified books. No commands are applied.
## Only display strings reach the renderer. Nothing here is a peer message.
const Course = preload("../academy_day/course.gd")
const Career = preload("../registry/career.gd")
const KeelBook = preload("../keel_book/fund.gd")
const Language = preload("../game_language.gd")
const Presentation = preload("presentation.gd")
const TABS := ["card", "careers", "permits", "history"]
const CAPTIONS := {
	"card": "Card", "careers": "Careers", "permits": "Clearances", "history": "Record",
	"titles": "Choose a title", "share": "Show card"
}
const SYMBOLS := {
	"pilot": "ship", "research": "scan", "chart": "chart", "trade": "market",
	"logistics": "cargo", "industry": "ore", "engineering": "tune", "space": "radar",
	"ground": "shield", "magic": "wand", "biology": "fish", "rescue": "sos",
	"craft": "tea", "settlement": "island", "management": "friends"
}
const WORK := {
	"reserve": "Hull reserved", "frame": "Frame assembled", "paint": "Hull painted",
	"trial": "Cleared for training", "issue": "Wayfarer handed over"
}
const EMPTY := "—"

var owner := ""
var revision := -1
var pilot := {}
var form := ""
var serial := ""
var rank := -1
var applied := 0
var title := ""
var pinned := ""
var at_idra := false
var audience := 0
var best := ""
var rights := 0
var general := ""
var progress := {}
var gate := {}
var records := {}
var _rules := Career.rules()
var _day: Course
var _career: Career
var _keel: KeelBook
var _course_state := {}
var _career_state := {}
var _history := []
var _lesson := {}
var _magic := {}
var _wand := false
var _permits_by_key := {}
var _proof_fields := 0


static func t(source: String) -> String:
	return Language.t(source, "pilot-card")


static func caption(page: String) -> String:
	return t(CAPTIONS.get(page, ""))


static func _field(value: Variant, actor: String) -> String:
	if not value is String or value.is_empty():
		return EMPTY
	var line := ""
	for c: String in value.left(96):
		var n := c.unicode_at(0)
		if n < 32 or n == 127 or n in [0x200e, 0x200f] or (n >= 0x2028 and n <= 0x202e) or (n >= 0x2066 and n <= 0x2069):
			continue
		line += c
	line = line.strip_edges()
	return EMPTY if line.is_empty() or line.to_lower().contains(actor) else line


func read(day: Course, career: Career, keel: KeelBook, identity: Dictionary) -> bool:
	if day == null or career == null or keel == null:
		return false
	if not identity.get("owner") is String or not identity.get("revision") is int or identity.revision < 0:
		return false
	var actor := KeelBook.Rules.uuid(identity.owner)
	if actor.is_empty() or actor != KeelBook.Rules.uuid(career.owner):
		return false
	var course := day.summary()
	var state := career.summary()
	state["owner"] = career.owner
	if not keel.matches_personal(actor, course, state):
		return false
	var yard := keel.display(actor)
	if yard.is_empty() or yard.serial != day.serial() or yard.issued != day.graduated:
		return false
	_day = day
	_career = career
	_keel = keel
	_course_state = course
	_career_state = state
	owner = actor
	revision = identity.revision
	for field: String in ["name", "callsign", "appeared", "registration"]:
		pilot[field] = _field(identity.get(field), actor)
	# The academy keeps the registered actor, not a second mutable counter.
	# This local display number never identifies a ship or authorizes an act.
	if not day.completed("register"):
		pilot.registration = EMPTY
	elif pilot.registration in [EMPTY, day.serial()]:
		pilot.registration = "TH-" + ("nearshore/pilot-card/1/" + actor).sha256_text().left(12).to_upper()
	rank = career.rank
	applied = career.applied
	form = "pilot" if day.graduated else ("temporary" if day.completed("pass_claim") else "")
	serial = yard.serial if yard.booked else ""
	progress = day.progress()
	_lesson = day.current()
	_magic = day.magic_step()
	_wand = day.has_wand()
	for grants: Array in _rules.rank_jobs:
		for key: String in grants:
			_permits_by_key[key] = career.permits(key)
	gate = career.qualification()
	var pending := PackedStringArray()
	for level: int in gate.general:
		pending.append(Career.rank_letter(level))
	general = " · ".join(pending)
	for id: String in _rules.ids:
		var profile := career.profile(id)
		if profile.is_empty():
			return false
		# A reference can contain private routing information. Never typeset it.
		profile["recent"] = Career.event_name(profile.last.get("event", ""))
		profile.erase("last")
		profile["evidence"] = profile.options.size()
		if profile.evidence > 0:
			_proof_fields += 1
		profile.erase("options")
		records[id] = profile
		if profile.selected:
			pinned = id
			title = profile.title
		if profile.score > 0 and (best.is_empty() or profile.score > records[best].score):
			best = id
		if rank >= 0:
			rights += int(profile.available)
	_history = _ledger(yard, state)
	return true


# An in-place change can arrive while the cursor is down. Never execute the
# previous row on a new owner, a new ledger or a guest view.
func current() -> bool:
	if owner.is_empty() or _career.owner != _career_state.owner or _day.summary() != _course_state:
		return false
	var state := _career.summary()
	state["owner"] = _career.owner
	return state == _career_state and _keel.matches_personal(owner, _course_state, state)


func can_wear(id: String) -> bool:
	if rank < 0 or id == pinned or not records.has(id) or records[id].score <= 0:
		return false
	return _career.preview({"kind": "title", "owner": _career.owner, "id": id}, _day.has_wand()).ok


func heading() -> String:
	if form == "pilot":
		return t("Independent pilot")
	if form == "temporary":
		return t("Temporary pass")
	return t("Pass pending") if _day.completed("register") else t("Registration pending")


func pass_hint() -> String:
	if _day.completed("allot"):
		return t("Pick up your pass from the tray on Orri’s counter.")
	if _day.completed("stabilize"):
		return t("Orri can prepare your pass at reception.")
	return t("Asha needs a stable reading before Orri can issue a pass.")


func rank_text(level: int) -> String:
	return t("Rank %s") % Career.rank_letter(level) if level >= 0 else Career.rank_title(-1)


func wearing() -> String:
	return title if not title.is_empty() else t("No title selected")


func allowance(id: String) -> String:
	if rank < 0:
		return Career.reason_text("graduate")
	return t("Upgrades left · %d") % records[id].available


func next_step(p: Dictionary) -> String:
	if p.next < 0:
		return Career.reason_text("complete")
	return "%s · %d / %d" % [p.next_title, p.score, p.next]


func _row(key: String, icon: String, name: String, sub: String, facts: Array,
		action := "back", value := "", verb := "Back") -> Dictionary:
	return {"key": key, "icon": icon, "name": name, "sub": sub, "facts": facts,
		"action": action, "value": value, "verb": t(verb)}


func _place(place: String) -> String:
	return Course.Guide.text(Course.Guide.LANDMARKS[place])


func _route(row: Dictionary, place: String) -> Dictionary:
	row.action = "route"
	# The trial flight starts aboard: the walking graph ends at the deck.
	row.value = "deck" if place == "flight" else place
	row.verb = t({
		"clinic": "To the centre", "council": "To the council", "yard": "To the shipyard",
		"magic": "To the water court", "deck": "To the gangway"
	}.get(row.value, "Set route"))
	if row.value in ["reception", "dorm"]:
		row.verb = Language.t("Show path", "journal-academy")
	return row


func _lesson_row(page: Dictionary) -> Dictionary:
	return _route(_row("lesson/" + page.id, "course", page.landmark, page.hint, [
		[t("Next step"), page.hint], [page.title, page.explanation]
	]), page.place)


func _promotion() -> Dictionary:
	if rank < 0:
		return _lesson_row(_lesson)
	if gate.target < 0:
		return _row("rank", "cup", rank_text(rank), Career.reason_text("complete"), [
			[t("Rank"), Career.rank_title(rank)], [t("Professional title"), wearing()],
			[t("Major assignments"), str(gate.major.size())]
		], "page", "careers", "View careers")
	var score := "%d / %d" % [gate.score, gate.gate]
	var count := "%d / %d" % [gate.major.size(), gate.required]
	var requirement := Career.reason_text(gate.reason) if gate.reason != "" else t("Present a result to the council.")
	if gate.reason == "" and _proof_fields == 0:
		requirement = Career.reason_text("unrecorded")
	var facts := [[t("Qualifying score"), score]]
	if gate.required > 0:
		facts.append([t("Major assignments"), count])
	facts.append([t("Next step"), requirement])
	return _route(_row("rank", "cup", t("Next rank · %s") % Career.rank_letter(gate.target),
		requirement, facts), "council")


func _centre() -> Dictionary:
	var available := t("General · %s") % general if general != "" else t("No general procedure due")
	return _route(_row("clinic", "life", t("Enhancement centre"), available, [
		[t("Applied baseline"), rank_text(applied)], [t("Pending"), available],
		[t("Professional upgrades"), str(rights)]
	]), "clinic")


func _front() -> Array:
	var rows := []
	if rank < 0:
		rows.append(_lesson_row(_lesson))
	elif not general.is_empty() or rights > 0:
		var visit := _centre()
		visit.sub = _place("clinic")
		rows.append(visit)
	else:
		rows.append(_promotion())
	var id := pinned if not pinned.is_empty() else best
	if id.is_empty():
		var hint := Career.reason_text("graduate") if rank < 0 else t("Find your first assignment.")
		rows.append(_row("summary", "work", t("Careers"), hint, [],
			"page", "careers", "View careers"))
	else:
		var p: Dictionary = records[id]
		rows.append(_row("summary", SYMBOLS[id], "%s · %d" % [p.name, p.score],
			allowance(id) if rank >= 0 else next_step(p), [], "page", id, "View career"))
	if form != "":
		var share := _row("share", "ticket", t("Show card"), "", [], "page", "share", "Show card")
		if at_idra:
			share.name = Presentation.t("Show Idra…")
			share.verb = Presentation.t("Choose details")
		rows.append(share)
	return rows


func _career_rows() -> Array:
	var rows := []
	for id: String in _rules.ids:
		var p: Dictionary = records[id]
		var label: String = p.title if p.score > 0 else t("No results yet")
		if p.selected:
			label = t("Worn · %s") % label
		var facts := [
			[t("Last result"), p.recent if p.recent != "" else t("No results yet")],
			[t("Next level"), next_step(p)], [t("Professional upgrades"), allowance(id)]
		]
		if id == _rules.magic and not _wand:
			facts[0] = [t("Optional course"), Career.reason_text("wand") if rank >= 0 else Career.reason_text("graduate")]
		var row := _row(id, SYMBOLS[id], p.name, label, facts, "page", id, "View career")
		row["number"] = str(p.score)
		row["level"] = p.stage
		rows.append(row)
	return rows


func _wear(id: String) -> Dictionary:
	var p: Dictionary = records[id]
	var facts := [[t("Professional title"), p.title], [t("Career"), "%s · %d" % [p.name, p.score]],
		[t("On your card"), wearing()]]
	if p.selected:
		return _row("title/" + id, "wardrobe", p.title, t("On your card"), facts)
	return _row("title/" + id, "wardrobe", p.title, p.name, facts, "title", id, "Wear title")


func _titles() -> Array:
	var rows := []
	if rank >= 0:
		for id: String in _rules.ids:
			if records[id].score > 0:
				rows.append(_wear(id))
	return rows


func _permits() -> Array:
	var rows := [_promotion()]
	if rank >= 0:
		if general != "" or rights > 0:
			rows.append(_centre())
		if not best.is_empty():
			rows.append(_row("titles", "wardrobe", t("Choose a title"), wearing(), [
				[t("On your card"), wearing()], [t("Earned titles"), str(_titles().size())]
			], "page", "titles", "Choose a title"))
		if gate.target >= 0:
			var needed := "%d / %d" % [mini(_proof_fields, _rules.mixed), _rules.mixed]
			var note := Career.reason_text("variety") if _proof_fields < _rules.mixed else t("Present a result to the council.")
			if gate.reason != "":
				note = Career.reason_text(gate.reason)
			var joint := _row("mixed", "friends", t("Mixed trial"), Career.trial_name("mixed"), [
				[t("Trial"), Career.trial_name("mixed")], [t("Fields with unused results"), needed],
				[t("Next step"), note]
			])
			rows.append(_route(joint, "council"))
		if not _magic.is_empty():
			var optional := _lesson_row(_magic)
			optional.name = t("Optional course")
			rows.append(optional)
	# Each grant shown here comes from the rank table. Professional choices
	# and procedures never replace the authority to take a contract.
	for level: int in range(mini(rank + 1, _rules.ranks.size() - 1), -1, -1):
		var facts := []
		for key: String in _rules.rank_jobs[level]:
			facts.append([t("Cleared") if _permits_by_key[key] else t("Requires %s") % Career.rank_letter(level),
				Career.privilege_name(key)])
		var row := _row("rank/" + str(level), "shield", rank_text(level), Career.rank_title(level), facts)
		row["medal"] = level
		row["earned"] = level <= rank
		rows.append(_route(row, "council") if rank >= 0 else _route(row, _lesson.place))
	return rows


func _detail(id: String) -> Array:
	var p: Dictionary = records[id]
	var rows := []
	var waiting: bool = id == _rules.magic and not _wand
	if waiting:
		rows.append(_lesson_row(_magic if rank >= 0 else _lesson))
	if rank >= 0 and p.score > 0:
		rows.append(_wear(id))
	var facts := [
		[t("Last result"), p.recent if p.recent != "" else t("No results yet")],
		[t("Next level"), next_step(p)],
		[t("Next responsibility"), Career.event_name(p.next_job) if p.next_job != "" else Career.event_name(p.job)]
	]
	var path := _row("path", SYMBOLS[id], "%s · %d" % [p.name, p.score], next_step(p), facts)
	rows.append(_route(path, _lesson.place if rank < 0 else (_magic.place if waiting else "council")))
	if rank >= 0 and gate.target >= 0 and not waiting:
		var trial := _row("trial", "cup", t("Rank trial"), p.trial, [
			[t("Trial"), p.trial], [t("Unused results"), str(p.evidence)],
			[t("Next step"), Career.reason_text(gate.reason) if gate.reason != "" else (
				t("Present a result to the council.") if p.evidence > 0 else Career.reason_text("unrecorded"))]
		])
		rows.append(_route(trial, "council"))
	for item: Dictionary in p.effects:
		var status := t("Applied") if item.applied else (t("Available") if item.available else t("Not yet earned"))
		var change := _row("effect/" + item.effect, "life", item.name, status, [
			[t("Professional upgrade"), item.name], [status, "100 %%  →  %d %%" % roundi(item.factor * 100.0)],
			[t("Professional upgrades"), allowance(id)]
		])
		if item.available:
			_route(change, "clinic")
		rows.append(change)
	for result: Dictionary in p.results:
		var credit := t("Recorded") if result.recorded else t("No results yet")
		var duty := t("Lead") if result.lead else t("Assist")
		if rank < 0:
			duty = Career.reason_text("graduate")
		elif waiting:
			duty = Career.reason_text("wand")
		var needed: int = _rules.responsibility[result.key]
		var condition := Career.stage_title(id, needed)
		var receipt := _row("work/" + result.key, "cup" if result.major else "work", result.name, duty, [
			[t("Major assignment") if result.major else t("Assignment"), result.name],
			[t("Lead from"), condition], [credit, t("Practice · +%d") % result.points]
		])
		if not waiting and rank >= 0:
			_route(receipt, "council")
		rows.append(receipt)
	for i: int in p.milestones.size():
		var mark := _milestone(p, i)
		mark.action = "back"
		mark.verb = t("Back")
		rows.append(mark)
	return rows

func _milestone(p: Dictionary, i: int) -> Dictionary:
	var job := Career.event_name(p.milestones[i])
	var honor := Career.stage_title(p.id, i + 1)
	return _row("mark/%s/%d" % [p.id, i], "cup", honor, job, [
		[t("Career"), p.name], [t("Level"), "%s · %d" % [honor, _rules.steps[i]]],
		[t("Qualifying work"), job]
	], "page", p.id, "View career")


static func world_time(tick: int) -> String:
	# RegionDirector counts seconds. Never invent an Earth date from a tick.
	return "T+%02d:%02d:%02d" % [floori(tick / 3600.0), floori(tick / 60.0) % 60, tick % 60]


func _ledger(yard: Dictionary, state: Dictionary) -> Array:
	var rows := []
	# Both lists are in commit order, including ties on the same world tick.
	# The first procedure can only follow issuance.
	var acts: Array = yard.work.duplicate()
	acts.append_array(yard.procedures)
	acts.reverse()
	var previous_general := 0
	var baselines := {}
	for step: Dictionary in yard.procedures:
		if step.kind == "general":
			baselines[step.rank] = previous_general
			previous_general = step.rank
	for step: Dictionary in acts:
		var place := "clinic"
		var icon := "life"
		var label := ""
		var note := []
		var key := ""
		if step.has("action"):
			key = step.action
			place = "reception" if step.action == "reserve" else "yard"
			icon = "ship"
			label = t(WORK[step.action])
			note = [t("Wayfarer"), yard.serial]
		elif step.kind == "general":
			key = "general/" + str(step.rank)
			label = t("General enhancement")
			note = [t("Applied baseline"), "%s → %s" % [
				Career.rank_letter(baselines[step.rank]), Career.rank_letter(step.rank)]]
		else:
			key = "special/" + step.career + "/" + step.effect
			label = Career.effect_name(step.career, step.effect)
			note = [t("Professional upgrade"), Career.career_name(step.career)]
		var stamp := world_time(step.tick)
		var location := _place(place)
		var kind := t("Recorded locally") if step.remote else t("World time")
		rows.append(_route(_row(key, icon, label, stamp, [
			[kind, stamp], [t("Place"), location], note
		]), place))
	for i: int in range(state.trials.size() - 1, -1, -1):
		var path: String = state.trials[i].career
		var work := Career.trial_name(path)
		var row := _row("trial/" + str(i), "cup", rank_text(i + 1), work, [
			[t("Rank"), Career.rank_title(i + 1)], [t("Trial"), work], [t("Place"), _place("council")]
		])
		row["medal"] = i + 1
		row["earned"] = true
		rows.append(_route(row, "council"))
	for id: String in _rules.ids:
		var p: Dictionary = records[id]
		if p.recent != "":
			rows.append(_row("last/" + id, SYMBOLS[id], p.recent, p.name, [
				[t("Last result"), p.recent], [t("Career"), "%s · %d" % [p.name, p.score]],
				[t("Level"), p.title]
			], "page", id, "View career"))
		for i: int in range(p.milestones.size() - 1, -1, -1):
			rows.append(_milestone(p, i))
	for event: String in ["wand", "key_claim", "pass_claim", "stabilize", "fall"]:
		if not _day.completed(event):
			continue
		var lesson := _day.lesson(event)
		var label := t({"wand": "First wand", "pass_claim": "Temporary pass", "key_claim": "Room key activated", "stabilize": "Stabilization",
			"fall": "Arrival"}[event])
		var detail: String = lesson.landmark
		var facts := [[t("Place"), detail]]
		if event == "fall":
			facts.append([t("Arrival"), pilot.appeared])
		elif event in ["key_claim", "pass_claim"]:
			# The number on the key stays put. The next usable address
			# changes only when the entire kit has been received.
			var room := _day.lesson("settle")
			var key := event == "key_claim"
			detail = room.landmark if key else pilot.registration
			if not _day.completed("settle"):
				lesson = room if _day.completed("badge") else _day.lesson("badge")
				facts = [[t("Place"), lesson.landmark], [t("Next step"), lesson.hint]]
			elif key:
				lesson = room
				facts = [[t("Place"), detail]]
			else:
				facts = [[t("Place"), _place("reception")]]
			if not key:
				facts.append([t("Registration"), pilot.registration])
		rows.append(_route(_row("lesson/" + event, "ticket", label, detail, facts), lesson.place))
	if rows.is_empty():
		rows.append(_lesson_row(_lesson))
	return rows


func _sharing() -> Array:
	if form.is_empty():
		return []
	var choices := ["form"]
	if rank >= 0:
		choices.append("rank")
		if not pinned.is_empty():
			choices.append("title")
			choices.append("both")
	var rows := []
	for mode: String in choices:
		var label := t({"form": "Card only", "rank": "With rank", "title": "With title",
			"both": "With rank and title"}[mode])
		var summary := Presentation.visible_fields(projection(mode))
		var row := _row(mode, "ticket", label, summary, [
			[Presentation.t("Idra will see this once") if at_idra else t("Visible this time"), summary],
			[t("Kept private"), t("Portrait, name, call sign, numbers and personal records stay hidden.")]
		], "show", mode, "Show in hand")
		if at_idra:
			row.verb = Presentation.t("Present to Idra")
		rows.append(row)
	if audience > 0 and not at_idra:
		# Keep the first action private. Each network action names both
		# the recipients and the few fields the observer can read.
		for local: Dictionary in rows.duplicate():
			var public_row: Dictionary = local.duplicate(true)
			public_row.key = "party/" + local.key
			public_row.action = "present"
			public_row.name = Presentation.t("Group · %s") % local.name
			public_row.sub = Presentation.t("Other players here · %d") % audience
			public_row.facts[0][0] = Presentation.t("Visible to all here for 4 s")
			public_row.verb = Presentation.t("Show group")
			rows.append(public_row)
	return rows


# Rebuild a projection from scratch after an explicit choice. This is the
# only public shape. It deliberately has no free-text or arbitrary ID fields.
func projection(mode: String) -> Dictionary:
	if form.is_empty() or mode not in ["form", "rank", "title", "both"]:
		return {}
	var result := {"form": form}
	if mode in ["rank", "both"]:
		if rank < 0:
			return {}
		result["rank"] = rank
	if mode in ["title", "both"]:
		if pinned.is_empty() or rank < 0:
			return {}
		result["title"] = pinned
		result["stage"] = records[pinned].stage
	return result


func rows(page: String) -> Array:
	match page:
		"card": return _front()
		"careers": return _career_rows()
		"permits": return _permits()
		"history": return _history
		"titles": return _titles()
		"share": return _sharing()
	return _detail(page) if records.has(page) else []
