# SPDX-License-Identifier: GPL-3.0-or-later
extends RefCounted
## Bounded personal receipts. Course and Career decide entitlement. This book
## settles only their successful proposals in the same local save transaction.
const R = preload("rules.gd")
const Course = preload("../academy_day/course.gd")
const Plan = Course.Plan
const Lessons = preload("../nearshore_net/lesson_history.gd")
const Passport = preload("../nearshore/passport.gd")
const Catalog = R.Catalog

static func fresh() -> Dictionary:
	return {"id": "", "version": -1, "work": [], "procedures": []}

static func matches(p: Dictionary, id: String) -> bool:
	return not id.is_empty() and (p.id == "" or p.id == id)

static func _charge(row: Dictionary, applied: int, effects: Dictionary) -> int:
	if row.career == "":
		if row.effect != "" or not R.whole(row.rank, applied + 1, R.GENERAL.size()):
			return -1
		return R.general_cost(applied, row.rank)
	if not Catalog.IDS.has(row.career) or not Catalog.FACTORS[row.career].has(row.effect):
		return -1
	var chosen: Array = effects.get(row.career, [])
	if chosen.size() >= R.SPECIAL.size() or not R.whole(row.rank, chosen.size() + 1, chosen.size() + 1) or row.effect in chosen:
		return -1
	return R.SPECIAL[int(row.rank) - 1]

static func _valid_echo(echo: Variant) -> bool:
	return R.exact(echo, ["received", "call"]) and R.whole(echo.received, 1, 253402214399) \
		and echo.call is String and Passport.label(echo.call) == echo.call

# Capture only the first local issue or the first accepted issue. The bound
# pilot can still be waiting for a printed call sign after a restored course.
static func stamp_issue(w, id: String, step: Dictionary) -> bool:
	var duty = w.get("captain_duty")
	if duty == null:
		return true # Standalone yard simulation without a personal receiver.
	var captain = duty.get_ref()
	if not captain or captain.world != w or captain.actor != id or step.has("echo"):
		return false
	var echo := {"received": int(Time.get_unix_time_from_system()), "call": captain.card.callsign}
	if not _valid_echo(echo):
		return false
	step["echo"] = echo
	return true

# Reconstruct both entitlement cursors and the actual debit from receipts.
# Empty operation IDs belong only to server acknowledgements.
static func read(p: Variant, now: int) -> Dictionary:
	if not R.exact(p, ["id", "version", "work", "procedures"]) or not p.id is String:
		return {}
	if (p.id != "" and R.uuid(p.id) != p.id) or not R.whole(p.version, -1):
		return {}
	if not p.work is Array or p.work.size() > R.ACTIONS.size():
		return {}
	if not p.procedures is Array or p.procedures.size() > R.GENERAL.size() + Catalog.IDS.size() * R.SPECIAL.size():
		return {}
	if (p.id == "" and (not p.work.is_empty() or p.version >= 0)) or (p.work.size() != R.ACTIONS.size() and not p.procedures.is_empty()):
		return {}
	var state := {"at": 0, "spent": 0, "applied": 0, "effects": {}, "operations": {}}
	for i: int in p.work.size():
		var step: Variant = p.work[i]
		if not R.exact(step, ["at", "remote"]):
			if R.ACTIONS[i] != "issue" or not R.exact(step, ["at", "remote", "echo"]) or not _valid_echo(step.echo):
				return {}
		if not R.whole(step.at, state.at, now) or not step.remote is bool:
			return {}
		if step.remote and p.version < 1:
			return {}
		state["at"] = step.at
		if not step.remote:
			state["spent"] += R.price(i)
	for row: Variant in p.procedures:
		if not R.exact(row, ["at", "op", "rank", "career", "effect"]) or not R.whole(row.at, state.at, now):
			return {}
		if not row.op is String or not row.career is String or not row.effect is String:
			return {}
		var cost := _charge(row, state.applied, state.effects)
		if cost < 0:
			return {}
		if row.op == "":
			if p.version < 1:
				return {}
		else:
			if not R.valid_key(row.op) or state.operations.has(row.op):
				return {}
			state.operations[row.op] = true
			state["spent"] += cost
		state["at"] = row.at
		if row.career == "":
			state["applied"] = row.rank
		else:
			if not state.effects.has(row.career):
				state.effects[row.career] = []
			state.effects[row.career].append(row.effect)
	return state

static func grant(w, book: Dictionary, id: String, action: String) -> bool:
	var p: Dictionary = book.pilot
	var i: int = p.work.size()
	if i >= R.ACTIONS.size() or not matches(p, id) or R.ACTIONS[i] != action or book.cash < R.price(i):
		return false
	var step := {"at": w.now, "remote": false}
	if action == "issue" and not stamp_issue(w, id, step):
		return false
	p["id"] = id
	p.work.append(step)
	R.spend(w, book, R.price(i))
	return true

static func pay(w, book: Dictionary, id: String, rank: int, key: String, career := "", effect := "") -> bool:
	var p: Dictionary = book.pilot
	if id == "" or id != p.id or p.work.size() != R.ACTIONS.size() or not R.valid_key(key):
		return false
	var state := read(p, w.now)
	if state.is_empty() or state.operations.has(key):
		return false
	var row := {"at": w.now, "op": key, "rank": rank, "career": career, "effect": effect}
	var cost := _charge(row, state.applied, state.effects)
	if cost <= 0 or book.cash < cost:
		return false
	p.procedures.append(row)
	R.spend(w, book, cost)
	return true

# The yard bills the recorded work, including a historical frame or trial
# that is not currently open to the pilot. Admission has no separate price.
static func _stage(events: Array, issued: bool) -> int:
	if issued:
		return R.ACTIONS.size()
	var count := 0
	for action: String in Plan.YARD:
		if Plan.YARD[action] in events:
			if R.ACTIONS[count] != action:
				return -1
			count += 1
	return count

# Consume a verified voyage projection, never a raw freight response. A partial
# import changes nothing until *all* prefixes have been checked. Do not turn
# local receipts into free ones on acknowledgement or post invoices on restore.
static func accepted(p: Dictionary, id: String, data: Dictionary, now: int) -> Dictionary:
	if not matches(p, id) or not data.get("player_id") is String or data.player_id != id:
		return {}
	if not data.get("epoch") is String or not data.get("serial") is String or not data.get("stage") is String:
		return {}
	if data.epoch != R.Channel.EPOCH or data.serial != R.serial(id):
		return {}
	if not R.whole(data.get("course"), 3, 3) or not R.whole(data.get("origin"), R.HOME, R.HOME):
		return {}
	if not R.whole(data.get("version"), p.version + 1) or not data.get("registry") is Dictionary:
		return {}
	if Lessons.read(data.get("lessons"), data.get("issued")).is_empty():
		return {}
	var stage := _stage(data.lessons, data.issued)
	if stage < p.work.size() or data.stage != R.STAGES[stage] or (not data.lessons.is_empty() and data.version == 0):
		return {}
	var reg: Dictionary = data.registry
	if not R.whole(reg.get("rank"), -1, R.GENERAL.size()) or data.issued != (reg.rank >= 0):
		return {}
	if not R.whole(reg.get("applied"), 0, maxi(0, reg.rank)) or not reg.get("effects") is Dictionary:
		return {}
	if reg.effects.size() > Catalog.IDS.size():
		return {}
	var state := read(p, now)
	if state.is_empty() or state.applied > reg.applied or not reg.effects.has_all(state.effects.keys()):
		return {}
	var next := p.duplicate(true)
	next["id"] = id
	next["version"] = int(data.version)
	while next.work.size() < stage:
		next.work.append({"at": now, "remote": true})
	if reg.applied > state.applied:
		next.procedures.append({"at": now, "op": "", "rank": int(reg.applied), "career": "", "effect": ""})
	for career: Variant in reg.effects:
		if not career is String or not Catalog.IDS.has(career) or not reg.effects[career] is Array or not data.issued:
			return {}
		var choices: Array = reg.effects[career]
		var previous: Array = state.effects.get(career, [])
		if choices.size() < previous.size() or choices.size() > R.SPECIAL.size():
			return {}
		for i: int in choices.size():
			if not choices[i] is String or not Catalog.FACTORS[career].has(choices[i]):
				return {}
			if i < previous.size():
				if previous[i] != choices[i]:
					return {}
			else:
				next.procedures.append({"at": now, "op": "", "rank": i + 1, "career": career, "effect": choices[i]})
	return {} if read(next, now).is_empty() else next

# The caller validates each component with its own reader first. This only
# checks cross-book invariants, including a save interrupted between components.
static func agrees(p: Dictionary, id: String, course: Dictionary, career: Dictionary) -> bool:
	if id == "" or p.id != id or not course.get("owner") is String or not career.get("owner") is String:
		return false
	if R.uuid(course.owner) != id or R.uuid(career.owner) != id:
		return false
	# A local snapshot has explicit provenance. A compact, already checked
	# Course.summary() is unordered and contains no receipt timestamps.
	var day := Course.new()
	if course.has("schema"):
		if not day.restore(course, course.owner):
			return false
	elif not day.restore_summary(course, course.owner):
		return false
	# Even the old, indivisible delivery is active as soon as it is
	# recorded. A partial modern tray cannot carry a dormant badge.
	if day.recorded("badge") and not day.completed("badge"):
		return false
	var stage := _stage(course.events, course.graduated)
	if stage != p.work.size() or not R.whole(career.get("rank"), -1, R.GENERAL.size()):
		return false
	if (career.rank >= 0) != course.graduated or not R.whole(career.get("applied"), 0, maxi(0, career.rank)):
		return false
	var state := read(p, R.LIMIT)
	return not state.is_empty() and state.applied == career.applied and career.get("effects") is Dictionary \
		and state.effects == career.effects

static func work(p: Dictionary) -> Array:
	var rows := []
	for i: int in p.work.size():
		var step: Dictionary = p.work[i]
		var row := {"stage": R.STAGES[i + 1], "action": R.ACTIONS[i], "worker": R.WORKERS[i],
			"tick": step.at, "remote": step.remote, "wage": 0, "credits": 0}
		if not step.remote:
			row["wage"] = R.WAGES[i]
			row["credits"] = R.price(i)
			if i == 0:
				row.merge({"reception": R.RECEPTION, "practice": R.LESSONS, "component": R.FOUNDING_PRICE})
			if i == 3:
				row["practice"] = R.FLIGHT
		rows.append(row)
	return rows

static func procedures(p: Dictionary) -> Array:
	var rows := []
	var applied := 0
	for act: Dictionary in p.procedures:
		var cost: int
		if act.career == "":
			cost = R.general_cost(applied, act.rank)
			applied = act.rank
		else:
			cost = R.SPECIAL[act.rank - 1]
		rows.append({"kind": "general" if act.career == "" else "special", "rank": act.rank,
			"career": act.career, "effect": act.effect, "tick": act.at, "operation_id": act.op,
			"remote": act.op == "", "credits": 0 if act.op == "" else cost})
	return rows
