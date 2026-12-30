# SPDX-License-Identifier: GPL-3.0-or-later
extends RefCounted
## Only the head of the durable journal can be submitted. The network version
## is attached when the command is sealed, never when an offline fact occurs.
const Wire = preload("protocol.gd")
const Journal = preload("journal.gd")
const Course = Wire.Course
const Plan = Course.Plan
const Catalog = Wire.Catalog
const Ledger = Wire.Ledger
const Career = Journal.Career

static func course_action(course: Course, data: Dictionary) -> Dictionary:
	var recorded := {}
	for id: String in data.lessons:
		recorded[id] = true
	var active := Plan.active(recorded, data.issued)
	if course.graduated and not data.issued and Plan.eligible(active):
		return {"action": "issue"}
	var additions := []
	# Walk the topological order once. A new prerequisite can reopen a
	# whole paid chain in this batch without submitting those IDs again.
	for id: String in Plan.STEPS:
		if active.has(id) or not course.completed(id) or not Plan.missing(id, active, data.issued).is_empty():
			continue
		# A real 84 delivery supplies all four facts to a new server, but
		# an account that already has its kit never receives extra items.
		if id in Plan.TRAY and recorded.has("badge"):
			continue
		# Profile.release_trial commits a fresh release and frame together.
		# A second device must not restore a release it cannot finish.
		if id == "clearance" and additions.size() == Wire.BATCH - 1 \
				and not recorded.has(Plan.YARD.frame) and course.completed(Plan.YARD.frame):
			break
		active[id] = true
		if recorded.has(id):
			continue
		# Plan.active credits the two new gates to an already signed old
		# captain. An issued server already has that credit implicitly.
		additions.append(id)
		if additions.size() == Wire.BATCH:
			break
	return {"action": "lesson", "events": additions} if not additions.is_empty() else {}

static func _recorded(row: Array, data: Dictionary, seen: Dictionary) -> bool:
	var reg: Dictionary = data.registry
	match row[0]:
		"p", "w", "held":
			return seen.get(Ledger.token(row[2])) == row[1]
		"trial":
			return reg.rank >= row[1] and reg.trials[row[1] - 1] == {"career": row[2], "refs": row[3]}
		"general":
			return reg.applied >= row[1]
		"special":
			var chosen: Array = reg.effects.get(row[1], [])
			return chosen.size() >= row[3] and chosen[row[3] - 1] == row[2]
		"title":
			return reg.title == row[1]
	return false

static func _confirmed(state: Dictionary, data: Dictionary, seen: Dictionary) -> bool:
	var pending: Dictionary = state.pending
	var order: Dictionary = pending.order
	if data.version <= order.version:
		return false
	# An immediate ACK must explain the entire delta, not just echo the nonce.
	# An idempotent replay may return a later, already advanced account head.
	if data.version == order.version + 1 and Wire.digest(data) != pending.expected:
		return false
	match order.action:
		"lesson":
			# A later replay may have a suffix, never a different batch at
			# the sealed version. The prefix itself was checked by newer().
			var offset: int = state.head.lessons.size()
			return data.lessons.slice(offset, offset + order.events.size()) == order.events
		"issue":
			return data.issued
	return _recorded(state.rows[0], data, seen)

static func reconcile(state: Dictionary, data: Dictionary, seen: Dictionary, refusal: String,
		capped: Dictionary = {}, displaced: Array = []) -> String:
	if not state.pending.is_empty():
		var action: String = state.pending.order.action
		if data.operation_id == "" and Journal.obsolete(state):
			# Read finishes any server-owned yard intent. An unchanged stamp
			# proves this old client-only command was never accepted. A newer
			# head supersedes its version. Neither case grants local credit.
			if not Journal.newer(state.head, data):
				return "stale_voyage_reply"
		elif refusal in ["practice_unconfirmed", "practice_complete"] and action == "practice" and state.rows[0][0] == "w":
			# No server commitment. Keep the selector in the save without letting
			# an expired receipt stall the other 23 receipts or the offline pilot.
			state.rows[0][0] = "held"
		elif refusal == "" and action == "title" and data.version > state.head.version + 1 \
				and data.registry.title != state.pending.order.career:
			# The original operation was accepted and another device has since
			# selected a different title. Do not silently select either one.
			state.rows[0][2] = state.rows[0][1]
		elif refusal == "":
			if not _confirmed(state, data, seen):
				return "unconfirmed_result"
		elif data.version == state.head.version:
			# A conflict at the same version is not permission to mint another
			# operation ID. Only a read proving the exact prior result can clear it.
			if state.pending.order.action in ["issue", "lesson"] or not _recorded(state.rows[0], data, seen):
				return refusal
		elif action in ["general", "special"] and state.rows[0] not in displaced:
			# The old CAS was rejected. A new body needs a different nonce.
			state.rows[0][-1] = ""
		if action == "title":
			# A second choice can have arrived while the first was on the wire.
			# Once its outcome is known only the most recent choice can remain.
			for i: int in range(state.rows.size() - 1, 0, -1):
				if state.rows[i][0] == "title":
					if refusal != "" and state.rows[0][2] == data.registry.title:
						state.rows[i][2] = data.registry.title
					state.rows.remove_at(0)
					break
		state.pending = {}
	var remaining := []
	for row: Array in state.rows:
		# A different effect is never an ACK for our sealed operation. Only
		# retire this exact draft after the checks above, on the proposed copy.
		if row[0] == "special" and row in displaced:
			continue
		if row[0] in ["p", "w", "held"]:
			var key: String = seen.get(Ledger.token(row[2]), "")
			if key != "" and key != row[1]:
				return "practice_source_conflict"
			# A saturated local draft is distinct from a recorded action.
			# Check the sealed operation above against only authenticated facts.
			if row[0] == "p" and capped.get(row[2]) == row[1] and key == "":
				continue
		if not _recorded(row, data, seen):
			remaining.append(row)
	state.rows = remaining
	state.head = Journal.floor_of(data)
	Journal.coalesce_general(state)
	return ""

# Cross-check restored commands against the actual personal book, including
# their target ordinal. A checksum only detects damage, not ownership.
static func matches(state: Dictionary, course: Course, career: Career) -> bool:
	if career.owner != state.owner or course.summary().get("owner") != state.owner or course.graduated != (career.rank >= 0):
		return false
	if course.recorded("badge") and not course.completed("badge"):
		return false
	var head: Dictionary = state.head
	var book := Ledger.new()
	if not book.read(career.snapshot(), state.owner, Career.rules()):
		return false
	if book.data.points.has(Catalog.MAGIC) and not course.has_wand():
		return false
	if not head.is_empty():
		if head.rank > career.rank or head.applied > career.applied:
			return false
		for event: String in head.lessons:
			# A remote claim may be covered by the old local kit. Conversely
			# a paid historical trial can be recorded without being active.
			if not course.recorded(event) and not course.completed(event):
				return false
		for id: String in head.points:
			if career.score(id) < head.points[id] or book.data.effects.get(id, []).size() < head.choices.get(id, 0):
				return false
	var title := ""
	for row: Array in state.rows:
		match row[0]:
			"p":
				if book.seen.get(Ledger.token(row[2])) != row[1]:
					return false
			"w", "held":
				if career.rank < 0:
					return false
			"trial":
				if career.rank < row[1] or book.data.trials[row[1] - 1] != {"career": row[2], "refs": row[3]}:
					return false
			"special":
				var chosen: Array = book.data.effects.get(row[1], [])
				if chosen.size() < row[3] or chosen[row[3] - 1] != row[2]:
					return false
			"general":
				if row[1] > career.applied:
					return false
			"title":
				title = row[1]
	if title != "" and title != book.data.title:
		return false
	if state.pending.is_empty():
		return true
	var order: Dictionary = state.pending.order
	var previous := Journal.obsolete(state)
	if order.action == "issue":
		if not course.graduated:
			return false
		if not previous:
			return true
		var carried := {}
		for event: String in head.lessons:
			if course.carried(event):
				carried[event] = true
		return Plan.eligible(Plan.active(carried, true))
	if order.action == "lesson":
		for event: String in order.events:
			if not (course.carried(event) if previous else course.completed(event)):
				return false
		return true
	return guard(state.rows[0], head) == ""

static func guard(row: Array, head: Dictionary) -> String:
	match row[0]:
		"general":
			# The endpoint consumes ALL currently outstanding rights.
			if head.rank != row[1] or head.applied >= row[1]:
				return "general_conflict"
		"trial":
			if head.rank < 0 or head.rank + 1 != row[1]:
				return "trial_conflict"
			if Catalog.gate_score(head.points) < Catalog.GATES[head.rank] or head.major.size() < Catalog.MAJORS[head.rank]:
				return "trial_evidence_required"
		"special":
			if head.rank < 0 or head.choices.get(row[1], 0) + 1 != row[3]:
				return "effect_conflict"
			if Catalog.level(head.points.get(row[1], 0)) < row[3]:
				return "professional_right_required"
		"title":
			if head.title != row[2] or not head.points.has(row[1]):
				return "title_conflict"
		"held":
			return "practice_unconfirmed"
		"w":
			if head.rank < 0:
				return "ship_not_issued"
	return ""

# Compute a fingerprint of the sole acceptable immediate server reply. It is
# never returned as a result or applied to the game. The server owns all grants.
static func _expected(data: Dictionary, order: Dictionary) -> String:
	var draft := data.duplicate(true)
	draft.version += 1
	var reg: Dictionary = draft.registry
	match order.action:
		"lesson":
			draft.lessons.append_array(order.events)
			draft.stage = Wire.stage(draft.lessons, draft.issued)
			draft.wand = Course.Plan.WAND in draft.lessons
		"issue":
			draft.issued = true
			draft.stage = "issued"
			reg.rank = 0
		"practice":
			var spec: Dictionary = Career.rules().evidence[order.event]
			var id: String = spec.career
			var prior: Array = draft.history.prior.get(id, [])
			if reg.last.has(id):
				prior.append(reg.last[id].ref)
				if prior.size() >= Catalog.GATES.size():
					prior.pop_front()
			draft.history.prior[id] = prior
			var slot := str(Catalog.WORK[id].keys().find(order.event))
			draft.history.acts[id] = str(draft.history.acts.get(id, "")) + slot + Ledger.token(order.ref)
			reg.last[id] = {"event": order.event, "ref": order.ref}
			reg.points[id] = mini(Catalog.STEPS[-1], reg.points.get(id, 0) + spec.points)
			if spec.major and order.event not in reg.major:
				reg.major.append(order.event)
				reg.major.sort()
			if order.event in [Catalog.DELIVERY, Catalog.VOYAGE]:
				draft.verified[id] = mini(Catalog.STEPS[-1], draft.verified.get(id, 0) + spec.points)
			draft.stages[id] = Catalog.level(reg.points[id])
			draft.rights[id] = draft.stages[id] - reg.effects.get(id, []).size()
		"trial":
			var refs: Array = order.refs if order.career == "mixed" else [order.ref]
			reg.trials.append({"career": order.career, "refs": refs})
			reg.rank += 1
		"general":
			reg.applied = reg.rank
		"special":
			if not reg.effects.has(order.career):
				reg.effects[order.career] = []
			reg.effects[order.career].append(order.effect)
			draft.rights[order.career] -= 1
		"title":
			reg.title = order.career
	return Wire.digest(draft)

static func prepare(state: Dictionary, course: Course, data: Dictionary) -> String:
	if data.version >= Wire.LIMIT:
		return "version_limit"
	var order := course_action(course, data)
	var operation := ""
	if order.is_empty():
		if state.rows.is_empty():
			return ""
		# Do not block unrelated, verified work behind an unresolved choice.
		var first_error := ""
		var row := []
		for i: int in state.rows.size():
			var problem := guard(state.rows[i], state.head)
			if problem.is_empty():
				row = state.rows[i]
				if i > 0:
					state.rows.remove_at(i)
					state.rows.push_front(row)
				break
			if first_error == "":
				first_error = problem
		if row.is_empty():
			return first_error
		order = Journal.body(row)
		if row[0] in ["special", "general"]:
			operation = row[-1]
	if operation.is_empty():
		operation = Crypto.new().generate_random_bytes(16).hex_encode()
	if not Wire.Yard.valid_key(operation):
		return "operation_unavailable"
	order["operation_id"] = operation
	order["version"] = data.version
	state.pending = {"order": order, "expected": _expected(data, order)}
	return ""
