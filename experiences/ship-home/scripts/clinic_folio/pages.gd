# SPDX-License-Identifier: GPL-3.0-or-later
extends RefCounted
## Local choices and wording. No raw receipt, actor or campaign state is
## copied into a row. A proof index is valid only during this Visit.
const Visit = preload("visit.gd")
const Retest = preload("retest.gd")
const Grip = preload("grip.gd")
const Card = preload("../pilot_card/entries.gd")
const Career = Visit.Career
const Rules = Visit.Rules
const MIXED = Career.Catalog.MIXED
const ICONS := {"scan": "scan", "general": "shield", "fields": "work",
	"admission": "ticket", "paths": "work", "mixed": "friends"}
const CENTRE := ["scan", "general", "fields"]
const COUNCIL := ["admission", "paths", "mixed"]
var visit: Visit
var tabs: Array
var selected := {}
var order := []
var leaders := ""
var has_stand := false


func _init(source: Visit) -> void:
	visit = source
	has_stand = visit.mode in ["clinic", "capsules"] and visit.stabilized \
		and visit.pilot.career.has("engineering", "rhythm")
	tabs = COUNCIL if visit.mode == "council" else CENTRE
	order = Career.Catalog.IDS.duplicate()
	order.sort_custom(_priority)
	var best := PackedStringArray()
	var scores := []
	for id: String in order:
		scores.append(visit.fields[id].score)
	scores.sort()
	for i: int in 3:
		best.append(str(scores[-i - 1]))
	leaders = " / ".join(best)


func _priority(a: String, b: String) -> bool:
	var l: Dictionary = visit.fields[a]
	var r: Dictionary = visit.fields[b]
	var council := visit.mode == "council"
	var first: bool = l.count > 0 if council else l.available > 0
	var second: bool = r.count > 0 if council else r.available > 0
	if first != second:
		return first
	if l.score != r.score:
		return l.score > r.score
	return Career.Catalog.IDS.find(a) < Career.Catalog.IDS.find(b)


static func t(key: String) -> String:
	return Visit.t(key)


static func label(page: String) -> String:
	match page:
		"scan": return t("Check-up")
		"general": return Card.t("General enhancement")
		"fields": return Card.t("Careers")
		"admission": return t("Eligibility")
		"paths": return t("One field")
		"mixed": return Card.t("Mixed trial")
	return Career.career_name(page.get_slice("/", 1))


func location() -> String:
	match visit.mode:
		"capsules": return t("Capsules")
		"council": return t("Qualification board")
	return Card.t("Enhancement centre")


static func rank(n: int) -> String:
	return Career.rank_letter(n) if n >= 0 else "—"


static func chain(levels: Array) -> String:
	var parts := PackedStringArray()
	for n: int in levels:
		parts.append(rank(n))
	return " · ".join(parts)


static func percentage(value: float) -> String:
	return "%d%%" % roundi(value * 100.0)


static func price(personal: int, fund: int) -> String:
	return t("You %d · Fund %d credits") % [personal, fund]


static func reason(code: String) -> String:
	if code == "fund":
		return t("The fund can’t cover its share yet. Try after the next delivery.")
	return Career.reason_text(code)


func status() -> String:
	if visit.rank < 0:
		return Career.rank_title(-1)
	return t("Rank %s · Body %s") % [rank(visit.rank), rank(visit.applied)]


func due() -> String:
	if visit.gate.general.is_empty():
		return Card.t("No general procedure due")
	return Card.t("General · %s") % chain(visit.gate.general)


func _row(key: String, icon: String, title: String, sub: String) -> Dictionary:
	return {"key": key, "icon": icon, "title": title, "sub": sub, "badge": "",
		"heading": title, "note": "", "verb": t("Unavailable"), "op": "", "value": "",
		"facts": [], "panel": "facts", "cost": "", "earned": false}


static func _link(item: Dictionary, op: String, verb: String, value := "") -> void:
	item.op = op
	item.verb = verb
	item.value = value


func rows(page: String) -> Array:
	match page:
		"scan": return _scan()
		"general": return _general()
		"fields", "paths", "mixed": return _fields(page)
		"admission": return _admission()
	var id := page.get_slice("/", 1)
	if page.begins_with("effects/"):
		return _effects(id)
	return _proofs(id, page.begins_with("pick/"))


func _body(item: Dictionary, before: Dictionary, after: Dictionary) -> void:
	item.panel = "body"
	item.before = before
	item.after = after


func _deferred() -> Dictionary:
	var notice := visit.deferred
	var general: bool = notice.kind == "general"
	var title := t("Server fund too low") if notice.issue == "campaign_fund_empty" else t("Sync paused")
	var field := label("general") if general else Career.career_name(notice.career)
	var choice := Card.t("Rank %s") % rank(notice.rank) if general else Career.effect_name(notice.career, notice.effect)
	var item := _row("sync", "shield" if general else Card.SYMBOLS[notice.career], title, field)
	item.facts = [[t("Applied locally"), choice], [t("Procedure right"), t("The server still shows this right as unused.")]]
	var cash: int = visit.clinic_info().get("cash", -1)
	if cash >= 0:
		item.facts.append([t("Latest server report"), t("Fund · %d credits") % cash])
	item.note = t("Try again later. You won’t pay twice on this device.")
	_link(item, "retry_sync", t("Retry sync"))
	return item


func _scan() -> Array:
	var scan := _row("scan", "scan", t("Voluntary check-up"), status())
	_body(scan, visit.body, visit.body)
	scan.heading = t("Body limits")
	scan.cost = price(0, 0)
	scan.note = t("This scan only measures your limits. It won’t heal you or restore energy.")
	if not visit.stabilized:
		scan.note = t("See the doctor for stabilisation first.")
	elif visit.mode == "clinic":
		_link(scan, "scan", t("Review scan"))
	else:
		_link(scan, "route", Card.t("To the centre"), "clinic")
	var general := _row("general", "shield", label("general"), due())
	general.heading = status()
	_body(general, visit.body, visit.body if visit.general().is_empty() else visit.forecast(visit.general()))
	general.note = due()
	if not visit.general().is_empty():
		general.cost = price(0, visit.procedure_cost(visit.general()))
	_link(general, "open", t("Compare"), "general")
	var fields := _row("fields", "work", Card.t("Professional upgrades"),
		Card.t("All fields · %d upgrades left") % visit.rights)
	fields.facts = [[Card.t("Available"), fields.sub], [t("Your choice"),
		t("Each level lets you pick one upgrade in that field, now or later.")]]
	fields.note = status()
	_link(fields, "open", t("Compare"), "fields")
	var entries := [scan, general, fields]
	if not visit.deferred.is_empty():
		entries.push_front(_deferred())
	if has_stand:
		var stand := _row("rotors", Card.SYMBOLS.engineering, t("Rotor stand"),
			Career.effect_name("engineering", "rhythm"))
		stand.facts = [[t("Port rotor"), t("%d rpm") % int(Retest.RPM.x)],
			[t("Starboard rotor"), t("%d rpm") % int(Retest.RPM.y)]]
		stand.note = t("Same rotors, before and after. Can you tell which one’s slower?")
		stand.cost = price(0, 0)
		_link(stand, "retest", t("Test the rotors"))
		entries.append(stand)
	return entries


func _fund_hint(cost: int) -> String:
	if cost <= 0:
		return ""
	var cash: int = visit.clinic_info().get("cash", -1)
	if cash >= 0 and cash < cost:
		return t("Server fund %d · Sync may be delayed.") % cash
	return ""


func _offer(item: Dictionary, action: Dictionary) -> void:
	var cost := visit.procedure_cost(action)
	item.cost = price(0, cost)
	if visit.cash < cost:
		item.note = reason("fund")
	elif visit.mode == "clinic":
		item.note = t("For the procedure, head down to the capsules.")
		_link(item, "route", t("To the capsules"), "capsules")
	else:
		_link(item, action.kind, t("Review procedure"))
	var hint := _fund_hint(cost)
	if item.op != "" and hint != "":
		item.note = hint


func _general() -> Array:
	var result := []
	var action := visit.general()
	if not action.is_empty():
		var package := _row("package", "shield", due(), status())
		package.heading = t("Body %s → %s") % [rank(visit.applied), rank(visit.rank)]
		package.medal = visit.rank
		package.note = t("Catch up on all pending ranks in order, in one visit.")
		_body(package, visit.body, visit.forecast(action))
		_offer(package, action)
		result.append(package)
	var target: int = visit.gate.target
	if target >= 0 or visit.rank < 0:
		var caption := Card.t("Next rank · %s") % rank(target) if target >= 0 else Card.t("Academy")
		var next := _row("council", "ticket", caption, status())
		next.note = Career.reason_text("graduate") if visit.rank < 0 else Card.t("Present a result to the council.")
		next.heading = t("Body limits")
		_body(next, visit.body, visit.body)
		if target >= 0:
			next.medal = target
			_link(next, "route", Card.t("To the council"), "council")
		result.append(next)
	if Grip.available(visit):
		var pair := Grip.new(visit)
		var lift := _row("grip", "cargo", t("Training crate"), t("Free grip test"))
		lift.note = t("Move the crate to one side. Can you still get a grip on the handle?")
		lift.facts = [[t("Same load"), t("One metre away")],
			[t("Body limits"), t("Body %s → %s") % [rank(pair.before), rank(pair.now)]]]
		lift.cost = price(0, 0)
		_link(lift, "grip", t("Try the crate"))
		result.append(lift)
	var previous := 0
	var history := []
	for receipt: Dictionary in visit.receipts:
		if receipt.kind != "general":
			continue
		var passed := chain(range(previous + 1, int(receipt.rank) + 1))
		var entry := _row("past/" + str(receipt.rank), "shield", Card.t("Applied") + " · " + passed,
			t("Body %s → %s") % [rank(previous), rank(receipt.rank)])
		entry.medal = receipt.rank
		entry.earned = true
		entry.heading = entry.sub
		entry.cost = price(0, receipt.credits)
		entry.verb = Card.t("Applied")
		entry.note = t("Already recorded on another device. Nothing charged here.") if receipt.remote else t("Already included in your body limits.")
		if visit.deferred.get("kind") == "general" and visit.deferred.rank == receipt.rank:
			entry.verb = t("Applied locally")
			entry.note = t("Sync paused. Retry under Check-up.")
		_body(entry, visit.forecast({"kind": "general", "target": previous}),
			visit.forecast({"kind": "general", "target": receipt.rank}))
		history.push_front(entry)
		previous = receipt.rank
	result.append_array(history)
	return result


func _practice(field: Dictionary) -> Array:
	if field.id == "magic" and not visit.wand:
		return [Card.t("Optional course"), Career.reason_text("wand")]
	var need: bool = visit.mode == "council" and visit.gate.required > visit.gate.major.size()
	for work: Dictionary in field.results:
		if (not need and (work.repeat or not work.recorded)) or (need and work.major and not work.recorded):
			return [t("Try next") if work.lead else Card.t("Assist"), work.name]
	return [Card.t("Last result"), field.recent if field.recent != "" else Card.t("No results yet")]


func _fields(page: String) -> Array:
	var result := []
	if page == "mixed":
		result.append(_combination())
	for id: String in order:
		var field: Dictionary = visit.fields[id]
		var item := _row(id, Card.SYMBOLS[id], field.name, field.title + " · " + str(field.score))
		item.id = id
		var recent: String = field.recent if field.recent != "" else Card.t("No results yet")
		if page == "fields":
			item.badge = "× %d" % field.available
			item.note = Card.t("All fields · %d upgrades left") % visit.rights
			var goal: String = "%d / %d" % [field.score, field.next] if field.next > 0 else field.title
			item.facts = [[Card.t("Next level") if field.next > 0 else Card.t("Level"), goal],
				[Card.t("Last result"), recent], _practice(field)]
			_link(item, "open", t("Compare"), "effects/" + id)
		else:
			item.badge = "× %d" % field.count
			item.note = _gate_note()
			item.facts = [[Card.t("Trial"), field.trial], [Card.t("Last result"), recent], _practice(field)]
			if page == "mixed" and selected.has(id):
				item.badge = "%d / %d" % [selected.keys().find(id) + 1, MIXED]
				item.facts[1] = [t("Chosen result"), visit.numbered_proof(id, selected[id])]
				_link(item, "remove", t("Remove result"), id)
			elif field.count == 0:
				item.note = t("Complete a new task in this field first.")
				if id == "magic" and not visit.wand and visit.rank >= 0:
					item.note = Career.reason_text("wand")
					_link(item, "route", Card.t("To the water court"), "magic")
				elif visit.rank < 0:
					item.note = Career.reason_text("graduate")
			elif page == "mixed" and selected.size() >= MIXED:
				item.note = t("To pick a different result, remove this one first.")
			else:
				_link(item, "open", t("Choose result"), ("pick/" if page == "mixed" else "proofs/") + id)
		result.append(item)
	return result


func _effects(id: String) -> Array:
	var field: Dictionary = visit.fields[id]
	var result := []
	for choice: Dictionary in field.effects:
		var sub := Card.t("Available") if choice.available else Card.t("Not yet earned")
		if choice.applied:
			sub = Card.t("Applied")
		var item := _row(choice.effect, Card.SYMBOLS[id], choice.name, sub)
		item.id = id
		item.badge = percentage(choice.factor)
		item.panel = "effect"
		item.factor = choice.factor
		item.available = field.available
		item.earned = choice.applied
		var action := visit.effect(id, choice.effect)
		if id == "magic" and choice.effect == "reserve":
			item.mana = [visit.body.max_mana, visit.forecast(action).max_mana]
		if choice.applied:
			item.verb = Card.t("Applied")
			var receipt := visit.paid(id, choice.effect)
			item.cost = price(0, receipt.credits)
			item.note = t("Already recorded on another device. Nothing charged here.") if receipt.remote else t("Already active. Choose another effect.")
			if id == "engineering" and choice.effect == "rhythm":
				item.note = t("Free retest under Check-up → Rotor stand.")
			if visit.deferred.get("career") == id and visit.deferred.effect == choice.effect:
				item.sub = t("Applied locally")
				item.note = t("Sync paused. Retry under Check-up.")
		elif not choice.available:
			item.cost = price(0, visit.procedure_cost(action))
			if visit.rank < 0:
				item.note = Career.reason_text("graduate")
			elif id == "magic" and not visit.wand:
				item.note = Career.reason_text("wand")
				_link(item, "route", Card.t("To the water court"), "magic")
			else:
				item.note = t("Next choice at %d · You have %d") % [field.next, field.score]
		else:
			item.note = t("Use one of your upgrade choices in this field.")
			_offer(item, action)
		result.append(item)
	return result


static func privileges(level: int) -> String:
	var grants := PackedStringArray()
	for grant: String in Career.Catalog.RANK_JOBS[level]:
		grants.append(Career.privilege_name(grant))
	return " · ".join(grants)


func _gate_note() -> String:
	if visit.gate.reason != "":
		return Career.reason_text(visit.gate.reason)
	if visit.paths.is_empty():
		return t("Complete a new task in this field first.")
	return t("Use each result in just one exam.")


func _admission() -> Array:
	var single := _row("paths", "work", label("paths"), t("Fields with a result · %d") % visit.paths.size())
	var mixed := _row("mixed", "friends", label("mixed"), Career.trial_name("mixed"))
	var centre := _row("centre", "shield", Card.t("Enhancement centre"), due())
	_link(single, "open", t("Choose a field"), "paths")
	_link(mixed, "open", t("Pick three fields"), "mixed")
	_link(centre, "route", Card.t("To the centre"), "clinic")
	for item: Dictionary in [single, mixed]:
		item.panel = "gate"
		item.heading = status()
		item.note = _gate_note()
	if visit.paths.size() < MIXED and visit.gate.reason == "":
		mixed.note = Career.reason_text("variety")
	centre.note = t("A new rank changes your body only after the procedure.")
	centre.facts = [[Card.t("Rank"), status()], [Card.t("General enhancement"), due()],
		[Card.t("Professional upgrades"), Card.t("Upgrades left · %d") % visit.rights]]
	return [single, mixed, centre]


func _combination() -> Dictionary:
	var item := _row("combined", "friends", label("mixed"), "%d / %d" % [selected.size(), MIXED])
	item.note = Career.reason_text("variety") if selected.size() < MIXED else _gate_note()
	for id: String in selected:
		item.facts.append([Career.career_name(id), visit.numbered_proof(id, selected[id])])
	if selected.is_empty():
		item.facts = [[Card.t("Trial"), Career.trial_name("mixed")], [t("Your choice"), t("Choose one result from each of three fields below.")]]
	elif selected.size() == MIXED and visit.gate.reason == "":
		_link(item, "trial", t("Start exam"), "mixed")
	return item


func _proofs(id: String, pick: bool) -> Array:
	var field: Dictionary = visit.fields[id]
	var result := []
	for i: int in field.count:
		var proof := visit.proof(id, i)
		var item := _row("record/" + str(i), Card.SYMBOLS[id], proof.name,
			Card.t("Major assignment") if proof.major else Card.t("Recorded"))
		item.badge = "№ %d" % (i + 1)
		item.id = id
		item.option = i
		item.note = t("Newest first. Pick a result you haven’t used in an exam.") if visit.gate.reason == "" else _gate_note()
		item.facts = [[Card.t("Trial"), field.trial], [Card.t("Qualifying score"), gate_numbers()],
			[Card.t("Major assignments"), major_numbers()]]
		if pick:
			_link(item, "pick", t("Add result"), id)
		elif visit.gate.reason == "":
			_link(item, "trial", t("Start exam"), id)
		result.append(item)
	return result


func gate_numbers() -> String:
	return "%d / %d" % [visit.gate.score, visit.gate.gate] if visit.gate.target > 0 else "—"


func major_numbers() -> String:
	return "%d / %d" % [visit.gate.major.size(), visit.gate.required] if visit.gate.required > 0 else str(visit.gate.major.size())


func command(item: Dictionary) -> Dictionary:
	match item.op:
		"scan": return {"kind": "scan"}
		"general": return visit.general()
		"effect": return visit.effect(item.id, item.key)
		"trial":
			if item.value == "mixed":
				return visit.trial("mixed", selected)
			var single := {}
			single[item.id] = item.option
			return visit.trial(item.id, single)
	return {}


func slip(row: Dictionary, offer: Dictionary) -> Dictionary:
	var action: Dictionary = offer.action
	var item := row.duplicate(true)
	var seal := -2
	var lines := []
	var title: String = row.title
	var detail := status()
	var amount := price(offer.cost, offer.fund)
	match action.kind:
		"trial":
			seal = action.target
			title = Card.t("Next rank · %s") % rank(seal)
			detail = Career.rank_title(seal)
			if action.path == "mixed":
				for id: String in selected:
					lines.append(visit.numbered_proof(id, selected[id]))
			else:
				lines.append(visit.numbered_proof(row.id, row.option))
			item.heading = Card.t("Rank trial")
			item.facts = [[Card.t("Trial"), Career.trial_name(action.path)],
				[t("On success"), t("You’ll earn one general upgrade at the centre. It takes effect when you have the procedure.")]]
		"general":
			seal = action.target
			lines = [t("Use all %d pending ranks.") % visit.gate.general.size(),
				Card.t("All fields · %d upgrades left") % visit.rights, t("No materials required.")]
		"effect":
			detail = Career.career_name(row.id)
			lines = [t("Use one of your upgrade choices in this field."), due(), t("No materials required.")]
		"scan":
			lines = [t("This scan only measures your limits. It won’t heal you or restore energy."), t("No materials required.")]
	if action.kind != "trial":
		item.cost = amount
	var hint := _fund_hint(offer.fund)
	if hint != "":
		lines[-1] += " " + hint
	return {"item": item, "kind": action.kind, "title": title, "detail": detail,
		"lines": lines, "medal": seal, "amount": amount}


# The result is reconstructed only from the newly bound, verified profile.
func receipt(slip_data: Dictionary) -> void:
	var item: Dictionary = slip_data.item
	match slip_data.kind:
		"trial":
			slip_data.title = Card.t("Rank %s") % rank(visit.rank)
			item.facts = [[status(), due()], [Card.t("Clearances"), privileges(visit.rank)]]
			slip_data.next = "capsules"
		"effect":
			item.available = visit.fields[item.id].available
			if item.has("mana"):
				item.mana[1] = visit.body.max_mana
			slip_data.lines = [Card.t("Applied"), due(), t("Repeat the exercise and compare the results.")]
			if has_stand and item.id == "engineering" and item.key == "rhythm":
				slip_data.lines[2] = t("Free retest under Check-up → Rotor stand.")
				slip_data.next = "retest"
			elif item.id == "research" and item.key == "distortion_threshold":
				slip_data.lines[2] = t("Back in the lab, try to spot the reference slit without a scanner.")
				slip_data.next = "lab"
			elif item.id == "ground" and item.key in ["aim_sway", "recoil_time"]:
				slip_data.lines[2] = t("Back at the range, try the same target with the same weapon.")
				slip_data.next = "range"
		"general":
			item.after = visit.body
			slip_data.detail = status()
			slip_data.lines = [Card.t("Applied"), Card.t("All fields · %d upgrades left") % visit.rights,
				t("Repeat the exercise and compare the results.")]
			if Grip.available(visit):
				slip_data.next = "grip"
				slip_data.lines[2] = t("Free grip test")
		"scan":
			item.before = visit.body
			item.after = visit.body
