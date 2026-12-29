# SPDX-License-Identifier: GPL-3.0-or-later
extends RefCounted
## The JSON boundary of the existing workshop.voyage SDK channel.
const Course = preload("../academy_day/course.gd")
const Catalog = preload("../registry/catalog.gd")
const Ledger = preload("../registry/ledger.gd")
const Yard = preload("../keel_book/rules.gd")
const EPOCH := Yard.Channel.EPOCH
const COURSE := 3
const MAX_REPLY := 60000
const FRAME := 65536
const BUFFER := 262144
const BATCH := 16
const CORE := [
	"player_id", "course", "epoch", "version", "operation_id", "origin", "serial",
	"lessons", "issued", "stage", "wand", "started_at", "registry", "stages", "rights", "verified", "history"
]
const BOOK := ["rank", "applied", "title", "points", "effects", "major", "trials", "last"]
const LIMIT := 2147483647

# Check depth and allocation before copying/stringifying untrusted dictionaries.
# JSON.parse_string returns floats even for exact integers.
static func _copy(value: Variant, budget: Array, depth: int) -> Variant:
	budget[0] -= 1
	if depth > 8 or budget[0] < 0:
		budget[0] = -1
		return null
	if value == null or value is bool:
		return value
	if value is String:
		budget[0] -= value.length()
		return value
	if Ledger.whole(value, -1, LIMIT):
		return int(value)
	if value is Array and value.size() <= budget[0]:
		var rows: Array = []
		for row: Variant in value:
			rows.append(_copy(row, budget, depth + 1))
			if budget[0] < 0:
				return null
		return rows
	if value is Dictionary and value.size() <= budget[0]:
		var result: Dictionary = {}
		for key: Variant in value:
			# Dot assignment can introduce StringName keys in local GDScript
			# dictionaries. Accept their explicit text only on the local path.
			if not (key is String or (budget[1] and key is StringName)) or String(key).length() > 96:
				budget[0] = -1
				return null
			var field := String(key)
			budget[0] -= field.length()
			result[field] = _copy(value[key], budget, depth + 1)
			if budget[0] < 0:
				return null
		return result
	budget[0] = -1
	return null

static func normalized(value: Variant, limit: int, local_keys := false) -> Dictionary:
	var budget := [limit, local_keys]
	var copy: Variant = _copy(value, budget, 0)
	if budget[0] < 0 or not copy is Dictionary or JSON.stringify(copy).to_utf8_buffer().size() > limit:
		return {}
	return copy

static func digits(text: String) -> bool:
	if text.is_empty():
		return false
	for ch: String in text:
		if ch not in "0123456789":
			return false
	return true

static func timestamp(value: Variant) -> bool:
	# accounts.routes.wire uses datetime.isoformat in UTC, with optional microseconds.
	if not value is String or value.length() not in [20, 27] or not value.ends_with("Z"):
		return false
	if value[4] != "-" or value[7] != "-" or value[10] != "T" or value[13] != ":" or value[16] != ":":
		return false
	if value.length() == 27 and (value[19] != "." or not digits(value.substr(20, 6))):
		return false
	for pair: Array in [[0, 4], [5, 2], [8, 2], [11, 2], [14, 2], [17, 2]]:
		if not digits(value.substr(pair[0], pair[1])):
			return false
	var year := int(value.left(4))
	var month := int(value.substr(5, 2))
	var day := int(value.substr(8, 2))
	var leap := year % 4 == 0 and (year % 100 != 0 or year % 400 == 0)
	var days := [0, 31, 29 if leap else 28, 31, 30, 31, 30, 31, 31, 30, 31, 30, 31]
	return year > 0 and month in range(1, 13) and day > 0 and day <= days[month] \
		and int(value.substr(11, 2)) < 24 and int(value.substr(14, 2)) < 60 and int(value.substr(17, 2)) < 60

static func source(event: String, ref: Variant) -> bool:
	if not Ledger.valid_id(ref):
		return false
	match event:
		Catalog.DELIVERY:
			return ref.begins_with("freight/contract-") and digits(ref.trim_prefix("freight/contract-"))
		Catalog.VOYAGE:
			var serial: String = ref.trim_prefix("voyage/")
			return ref.begins_with("voyage/") and digits(serial) and not serial.begins_with("0")
	return not ref.begins_with("freight/") and not ref.begins_with("voyage/")

static func stage(events: Array, issued: bool) -> String:
	if issued:
		return "issued"
	var count := 0
	for action: String in Course.Plan.YARD:
		if Course.Plan.YARD[action] in events:
			count += 1
	return Yard.STAGES[count]

static func _course_valid(data: Dictionary, owner: String) -> bool:
	if not data.player_id is String or data.player_id != owner or not data.epoch is String or data.epoch != EPOCH:
		return false
	if not Ledger.whole(data.course, COURSE, COURSE) or not Ledger.whole(data.origin, Yard.HOME, Yard.HOME):
		return false
	if not data.serial is String or not data.stage is String or not data.wand is bool:
		return false
	if not Ledger.whole(data.version, 0, LIMIT) or not data.operation_id is String:
		return false
	if (data.version == 0 and data.started_at != null) or (data.version > 0 and not timestamp(data.started_at)):
		return false
	var course := Course.new()
	if not course.restore_summary({"owner": owner, "events": data.lessons, "graduated": data.issued}, owner):
		return false
	if course.serial() != data.serial or course.has_wand() != data.wand or data.stage != stage(data.lessons, data.issued):
		return false
	# The server returns its ordered receipt history, not an arbitrary set.
	var seen := {}
	for event: String in data.lessons:
		if not seen.has_all(Course.Plan.STEPS[event].needs):
			return false
		seen[event] = true
	return true

static func _work(data: Dictionary, id: String, refs: Dictionary) -> bool:
	var book: Dictionary = data.registry
	var score: Variant = book.points[id]
	if not Ledger.whole(score, 1, Catalog.STEPS[-1]) or (id == Catalog.MAGIC and not data.wand):
		return false
	var last: Variant = book.last.get(id)
	if not Ledger.exact(last, ["event", "ref"]) or not last.event is String or not Catalog.WORK[id].has(last.event):
		return false
	if not source(last.event, last.ref) or refs.has(last.ref):
		return false
	refs[last.ref] = id
	var work: Array = Catalog.WORK[id][last.event]
	if score < work[0] or (work[1] and last.event not in book.major):
		return false
	var choices: Variant = book.effects.get(id, [])
	if not choices is Array or (book.effects.has(id) and choices.is_empty()):
		return false
	var level := Catalog.level(score)
	if choices.size() > level or (not data.issued and not choices.is_empty()):
		return false
	var used := {}
	for effect: Variant in choices:
		if not effect is String or not Catalog.FACTORS[id].has(effect) or used.has(effect):
			return false
		used[effect] = true
	var rights: int = level - choices.size()
	if not Ledger.whole(data.stages.get(id), level, level) or not Ledger.whole(data.rights.get(id), rights, rights):
		return false
	var verified: Variant = data.verified.get(id, 0)
	if not Ledger.whole(verified, 1 if data.verified.has(id) else 0, score):
		return false
	var from_world: bool = last.event in [Catalog.DELIVERY, Catalog.VOYAGE]
	if verified > 0:
		var event := Catalog.DELIVERY if id == "logistics" else Catalog.VOYAGE
		if not data.issued or not Catalog.WORK[id].has(event) or verified % int(Catalog.WORK[id][event][0]) != 0:
			return false
	if from_world:
		return verified >= work[0]
	return score == Catalog.STEPS[-1] or score >= verified + int(work[0])

static func _trial_valid(row: Variant, book: Dictionary, refs: Dictionary, spent: Dictionary) -> bool:
	if not Ledger.exact(row, ["career", "refs"]) or not row.career is String or not row.refs is Array:
		return false
	var mixed: bool = row.career == "mixed"
	if row.refs.size() != (Catalog.MIXED if mixed else 1):
		return false
	if (mixed and book.points.size() < Catalog.MIXED) or (not mixed and not book.points.has(row.career)):
		return false
	var careers := {}
	for ref: Variant in row.refs:
		if not Ledger.valid_id(ref) or spent.has(ref):
			return false
		spent[ref] = true
		var id: String = refs.get(ref, "")
		if ref.begins_with("freight/") or ref.begins_with("voyage/"):
			var delivery: bool = ref.begins_with("freight/")
			if not source(Catalog.DELIVERY if delivery else Catalog.VOYAGE, ref):
				return false
			id = "logistics" if delivery else "pilot"
		if id != "":
			if not book.points.has(id) or careers.has(id) or (not mixed and row.career != id):
				return false
			careers[id] = true
	return true

static func _registry_valid(data: Dictionary) -> bool:
	var book: Variant = data.registry
	if not Ledger.exact(book, BOOK) or not Ledger.whole(book.rank, -1, Catalog.GATES.size()):
		return false
	if data.issued != (book.rank >= 0) or not Ledger.whole(book.applied, 0, maxi(0, book.rank)):
		return false
	if not book.title is String or not book.major is Array or not book.trials is Array:
		return false
	if book.trials.size() != maxi(0, book.rank) or not book.points is Dictionary or book.points.size() > Catalog.IDS.size():
		return false
	for field: Variant in [book.last, data.stages, data.rights, book.effects, data.verified]:
		if not field is Dictionary or not book.points.has_all(field.keys()):
			return false
	if book.title != "" and not book.points.has(book.title):
		return false
	var refs := {}
	var minimum: int = ceili(data.lessons.size() / float(BATCH)) + int(data.issued) + book.trials.size()
	minimum += int(book.applied > 0) + int(book.title != "")
	for id: String in book.points:
		if id not in Catalog.IDS or not _work(data, id, refs):
			return false
		minimum += 1 + book.effects.get(id, []).size()
	if data.version < minimum or (minimum == 0 and data.version != 0):
		return false
	var distinct := {}
	var previous := ""
	for key: Variant in book.major:
		if not key is String or key <= previous:
			return false
		previous = key
		var found := false
		for id: String in book.points:
			if Catalog.WORK[id].has(key) and Catalog.WORK[id][key][1]:
				distinct[id] = int(distinct.get(id, 0)) + int(Catalog.WORK[id][key][0])
				if book.points[id] < mini(Catalog.STEPS[-1], distinct[id] + int(data.verified.get(id, 0))):
					return false
				found = true
				break
		if not found:
			return false
	var score := Catalog.gate_score(book.points)
	var spent := {}
	for i: int in book.trials.size():
		if score < Catalog.GATES[i] or book.major.size() < Catalog.MAJORS[i]:
			return false
		if not _trial_valid(book.trials[i], book, refs, spent):
			return false
	return true

static func parse(raw: Variant, owner: String, operation: String) -> Dictionary:
	if owner == "" or Yard.uuid(owner) != owner or (operation != "" and not Yard.valid_key(operation)):
		return {}
	var data := normalized(raw, MAX_REPLY)
	if not Ledger.exact(data, CORE) or not Ledger.exact(data.history, ["acts", "prior"]):
		return {}
	if not _course_valid(data, owner) or data.operation_id != operation or not _registry_valid(data):
		return {}
	return data

static func prefix(first: Array, second: Array) -> bool:
	return first.size() <= second.size() and first == second.slice(0, first.size())

static func digest(data: Dictionary) -> String:
	var fields := data.duplicate()
	fields.erase("operation_id")
	fields.erase("started_at")
	return JSON.stringify(fields, "", true).sha256_text()

static func request(owner: String, order: Dictionary) -> Dictionary:
	var args := {"course": COURSE, "epoch": EPOCH, "action": "read", "expected_player_id": owner}
	args.merge(order, true)
	return args

# Reserve room for the entire newline-delimited SDK frame and the other clients
# on this connection. The native host also imposes a separate 60,000 byte limit.
static func fits(host, args: Dictionary) -> bool:
	var frame := {"id": str(host.serial + 1), "method": "workshop.voyage", "params": args}
	var size := JSON.stringify(frame).to_utf8_buffer().size() + 1
	if size > FRAME or host.outgoing.size() + size > BUFFER:
		return false
	if host.buffer.size() + (host.pending.size() + 1) * FRAME > BUFFER:
		return false
	for entry: Dictionary in host.pending.values():
		if entry.get("method") == "workshop.voyage":
			return false
	return true
