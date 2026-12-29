# SPDX-License-Identifier: GPL-3.0-or-later
extends RefCounted
## One captain's bounded local receipts. Only Career publishes a validated book.
## The digest detects local damage. Authentication and payment belong upstream.

const Catalog = preload("catalog.gd")
const VERSION := 1
const MAX_CLIENTS := 64
const MAX_SERIAL := 2147483647
const MAX_BYTES := 49152
const CHECK_BYTES := 75 # ,"check":"<64 hex digits>"
const TOKEN := 16
const STRIDE := TOKEN + 1
const BASE64 := "ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789+/"
const FIELDS := [
	"version", "owner", "stabilized", "rank", "applied", "title", "points", "stages",
	"rights", "effects", "acts", "last", "prior", "trials", "clients", "check"
]

var data: Dictionary = {}
# Derived on restore. Never take these lookup tables from caller-supplied data.
var seen: Dictionary = {}
var known: Dictionary = {}
var used: Dictionary = {}
var milestones: Dictionary = {}

static func exact(value: Variant, fields: Array) -> bool:
	return value is Dictionary and value.size() == fields.size() and value.has_all(fields)

static func whole(value: Variant, low: int, high: int) -> bool:
	if value is int:
		return value >= low and value <= high
	# Godot parses JSON numbers as floats. No string, bool, truncation or NaN.
	return value is float and is_finite(value) and value >= low and value <= high and value == floorf(value)

static func valid_id(value: Variant, limit: int = 96) -> bool:
	if not value is String or value.is_empty() or value.length() > limit:
		return false
	for i: int in value.length():
		var code: int = value.unicode_at(i)
		if (code >= 48 and code <= 57) or (code >= 65 and code <= 90) or (code >= 97 and code <= 122):
			continue
		if code not in [45, 46, 47, 58, 95]:
			return false
	return true

static func valid_owner(owner: String) -> bool:
	return valid_id(owner) and owner.to_lower() != "guest"

static func token(source: String) -> String:
	# 96-bit source fingerprint, scoped by this book. Never evict an old receipt.
	return Marshalls.raw_to_base64(source.sha256_buffer().slice(0, 12))

static func _valid_token(value: String) -> bool:
	if value.length() != TOKEN:
		return false
	for ch: String in value:
		if not BASE64.contains(ch):
			return false
	return true

static func _source_for(key: String, source: String) -> bool:
	if key == Catalog.DELIVERY:
		return source.begins_with("freight/") and source.length() > 8
	if key == Catalog.VOYAGE:
		var serial := source.trim_prefix("voyage/")
		return source.begins_with("voyage/") and serial.is_valid_int() and serial.left(1) in "123456789"
	return not source.begins_with("freight/") and not source.begins_with("voyage/")

func start(owner: String, graduated: bool) -> void:
	data = {
		"version": VERSION, "owner": owner, "stabilized": graduated, "rank": 0 if graduated else -1,
		"applied": 0, "title": "", "points": {}, "stages": {}, "rights": {},
		"effects": {}, "acts": {}, "last": {}, "prior": {}, "trials": [], "clients": {}
	}
	seen = {}
	known = {}
	used = {}
	milestones = {}

func copy_from(other: Variant) -> void:
	data = other.data.duplicate(true)
	seen = other.seen.duplicate(true)
	known = other.known.duplicate()
	used = other.used.duplicate()
	milestones = other.milestones.duplicate(true)

func fingerprint() -> String:
	return JSON.stringify(data, "", true).sha256_text()

func snapshot() -> Dictionary:
	if data.is_empty():
		return {}
	var result := data.duplicate(true)
	result.check = fingerprint()
	return result

func major_keys() -> Array:
	var result := []
	for key: String in known:
		if known[key]:
			result.append(key)
	result.sort()
	return result

func proof_error(proof: Variant, rules: Dictionary, wand: bool) -> String:
	if not exact(proof, ["owner", "key", "source", "contribution"]):
		return "proof"
	if not proof.owner is String or proof.owner != data.owner:
		return "owner"
	if not proof.contribution is bool or not proof.contribution:
		return "contribution"
	if not valid_id(proof.key) or not rules.evidence.has(proof.key):
		return "event"
	if not valid_id(proof.source) or not _source_for(proof.key, proof.source):
		return "source"
	if proof.key in [Catalog.DELIVERY, Catalog.VOYAGE] and data.rank < 0:
		return "graduate"
	if rules.evidence[proof.key].career == Catalog.MAGIC and (data.rank < 0 or not wand):
		return "wand"
	return ""

# A lost reply can put one verified delivery ahead of the local work chosen
# for an exam. Replay without its nominal value (or its replacement slot),
# never without an arbitrary amount. Empty means the slot needed no exam.
# On restore all preceding slots have already been validated. The caller
# checks the returned reference after reconstructing the actual exam list.
static func _cap_requirement(key: String, stream: String, end: int, rules: Dictionary) -> String:
	var last := stream.substr(end - TOKEN, TOKEN)
	var task: Dictionary = rules.evidence[key]
	if not task.repeat or key in [Catalog.VOYAGE, Catalog.DELIVERY]:
		return last
	var id: String = task.career
	var official := ""
	for candidate: String in [Catalog.VOYAGE, Catalog.DELIVERY]:
		if rules.evidence[candidate].career == id:
			official = candidate
	if official.is_empty():
		return last
	var total := 0
	var found := false
	var previous := ""
	for offset: int in range(0, end, STRIDE):
		previous = rules.trials[id][stream.unicode_at(offset) - 48]
		total += int(rules.evidence[previous].points)
		found = found or previous == official
	if found and total - int(rules.evidence[official].points) < Catalog.STEPS[-1]:
		return ""
	if previous == official and end >= STRIDE * 2:
		return stream.substr(end - STRIDE - TOKEN, TOKEN)
	return last

# Career has already verified the evidence envelope with proof_error.
func record_proof(key: String, source: String, rules: Dictionary, crossed: bool = false) -> String:
	var id: String = rules.evidence[key].career
	var mark := token(source)
	if seen.has(mark) or (known.has(key) and not rules.evidence[key].repeat):
		return "duplicate"
	# At the cap, keep missing distinctions and a fresh specimen for the next
	# trial if the last one was spent. Ordinary farming can never fill the save.
	if int(data.points.get(id, 0)) >= Catalog.STEPS[-1]:
		var missing: bool = rules.evidence[key].major and not known.has(key)
		if not missing:
			if data.rank >= Catalog.GATES.size():
				return "complete"
			if not used.has(token(data.last[id].ref)):
				if not crossed:
					return "complete"
				var stream: String = data.acts[id]
				var need := _cap_requirement(key, stream, stream.length(), rules)
				if not need.is_empty() and not used.has(need):
					return "complete"
	var slot: int = rules.trials[id].find(key)
	if slot < 0 or slot > 9:
		return "event"
	_append(id, key, mark, rules)
	data.acts[id] = str(data.acts.get(id, "")) + str(slot) + mark
	# Retain enough full refs to sit all six trials on return to the island.
	var prior: Array = data.prior.get(id, [])
	if data.last.has(id):
		prior.append(data.last[id].ref)
		if prior.size() >= Catalog.GATES.size():
			prior.pop_front()
	data.prior[id] = prior
	data.last[id] = {"event": key, "ref": source}
	return ""

func _append(id: String, key: String, mark: String, rules: Dictionary) -> void:
	var spec: Dictionary = rules.evidence[key]
	var old: int = data.points.get(id, 0)
	var points := mini(old + int(spec.points), Catalog.STEPS[-1])
	var level := Catalog.level(points)
	var gained := level - Catalog.level(old)
	seen[mark] = key
	known[key] = spec.major
	if not milestones.has(id):
		milestones[id] = []
	for i: int in gained:
		milestones[id].append(key)
	data.points[id] = points
	data.stages[id] = level
	data.rights[id] = int(data.rights.get(id, 0)) + gained

func choose(id: String, effect: String, rules: Dictionary) -> String:
	if data.rank < 0:
		return "graduate"
	if not rules.effects.has(id) or effect not in rules.effects[id]:
		return "effect"
	var chosen: Array = data.effects.get(id, [])
	if effect in chosen:
		return "duplicate"
	if int(data.rights.get(id, 0)) <= 0:
		return "rights"
	chosen.append(effect)
	data.effects[id] = chosen
	data.rights[id] -= 1
	return ""

func gate_error() -> String:
	var rank: int = data.rank
	if rank < 0:
		return "graduate"
	if rank >= Catalog.GATES.size():
		return "complete"
	if Catalog.gate_score(data.points) < Catalog.GATES[rank]:
		return "score"
	if major_keys().size() < Catalog.MAJORS[rank]:
		return "major"
	return ""

func certify(path: String, refs: Array, rules: Dictionary) -> String:
	var reason := gate_error()
	if not reason.is_empty():
		return reason
	var mixed := path == "mixed"
	if not mixed and not rules.trials.has(path):
		return "path"
	if refs.size() != (Catalog.MIXED if mixed else 1):
		return "proof"
	var careers := []
	var marks := []
	for source: Variant in refs:
		if not valid_id(source):
			return "source"
		var mark := token(source)
		if not seen.has(mark):
			return "unrecorded"
		if used.has(mark) or mark in marks:
			return "spent"
		var key: String = seen[mark]
		var id: String = rules.evidence[key].career
		if not _source_for(key, source) or (not mixed and id != path) or key not in rules.trials[id]:
			return "path"
		if id in careers:
			return "variety"
		careers.append(id)
		marks.append(mark)
	for mark: String in marks:
		used[mark] = true
	data.trials.append({"career": path, "refs": refs.duplicate()})
	data.rank += 1
	return ""

func contract(client: String, serial: int, outcome: String) -> String:
	if not valid_id(client, 48) or serial < 1 or serial > MAX_SERIAL or not Catalog.TRUST.has(outcome):
		return "contract"
	var old: Array = data.clients.get(client, [0, 0, ""])
	if serial <= old[0]:
		return "duplicate"
	# An interrupted settlement can still finish under its original serial.
	if outcome == "interrupted" or outcome == "declined":
		return ""
	if not data.clients.has(client) and data.clients.size() >= MAX_CLIENTS:
		return "capacity"
	var limit := Catalog.TRUST_LIMIT
	var trust := clampi(int(old[1]) + int(Catalog.TRUST[outcome]), -limit, limit)
	data.clients[client] = [serial, trust, outcome]
	return ""

# Always called on a fresh, unpublished ledger. Reconstruct all derived totals,
# rights, titles and permissions from receipts before checking the envelope.
func read(value: Variant, owner: String, rules: Dictionary) -> bool:
	if not valid_owner(owner) or not exact(value, FIELDS):
		return false
	if not whole(value.version, VERSION, VERSION) or not value.owner is String or value.owner != owner:
		return false
	if not value.check is String or value.check.length() != 64 or not value.stabilized is bool:
		return false
	if not whole(value.rank, -1, Catalog.GATES.size()) or not whole(value.applied, 0, maxi(0, int(value.rank))):
		return false
	if value.rank >= 0 and not value.stabilized:
		return false
	if not value.trials is Array or value.trials.size() != maxi(0, int(value.rank)):
		return false
	for field: String in ["points", "stages", "rights", "effects", "acts", "last", "prior"]:
		if not value[field] is Dictionary or value[field].size() > Catalog.IDS.size():
			return false
	for field: String in ["points", "stages", "rights", "last", "prior"]:
		if value[field].size() != value.acts.size():
			return false
	start(owner, value.rank >= 0)
	data.stabilized = value.stabilized
	data.applied = int(value.applied)
	# Check the reserve for post-cap trial receipts after replaying the trials.
	var consumed := []
	for id: Variant in value.acts:
		if not id is String or not rules.trials.has(id):
			return false
		if not _read_acts(value, id, rules, consumed):
			return false
	if not value.title is String or (not value.title.is_empty() and not data.points.has(value.title)):
		return false
	data.title = value.title
	for id: Variant in value.effects:
		if not id is String or not data.points.has(id):
			return false
		var effects: Variant = value.effects[id]
		if not effects is Array or effects.is_empty() or effects.size() > Catalog.STEPS.size():
			return false
		for effect: Variant in effects:
			if not valid_id(effect) or not choose(id, effect, rules).is_empty():
				return false
	for id: String in data.rights:
		var expected: int = data.rights[id]
		if not whole(value.rights.get(id), expected, expected):
			return false
	for entry: Variant in value.trials:
		if not exact(entry, ["career", "refs"]) or not valid_id(entry.career) or not entry.refs is Array:
			return false
		if not certify(entry.career, entry.refs, rules).is_empty():
			return false
	for pair: Array in consumed:
		if not used.has(pair[0]) and not used.has(pair[1]):
			return false
	if not _read_clients(value.clients):
		return false
	var normalized := JSON.stringify(data, "", true)
	return normalized.to_utf8_buffer().size() + CHECK_BYTES <= MAX_BYTES and normalized.sha256_text() == value.check

func _read_acts(value: Dictionary, id: String, rules: Dictionary, consumed: Array) -> bool:
	var stream: Variant = value.acts[id]
	if not stream is String or stream.is_empty() or stream.length() % STRIDE != 0:
		return false
	var tasks: Array = rules.trials[id]
	var minimum: int = Catalog.STEPS[-1]
	for key: String in tasks:
		minimum = mini(minimum, rules.evidence[key].points)
	# The final partial payment, one of each missing distinction, six trials.
	var limit := ceili(float(Catalog.STEPS[-1]) / minimum) + tasks.size() + Catalog.GATES.size()
	# Each of six spent samples can be followed by an authoritative
	# replacement racing a personal one. Only these two fields can cross.
	if id in [rules.evidence[Catalog.VOYAGE].career, rules.evidence[Catalog.DELIVERY].career]:
		limit += Catalog.GATES.size()
	if stream.length() > STRIDE * limit:
		return false
	var final_mark := ""
	var final_key := ""
	for offset: int in range(0, stream.length(), STRIDE):
		var slot: int = stream.unicode_at(offset) - 48
		if slot < 0 or slot >= tasks.size():
			return false
		var mark: String = stream.substr(offset + 1, TOKEN)
		if not _valid_token(mark) or seen.has(mark):
			return false
		var key: String = tasks[slot]
		var spec: Dictionary = rules.evidence[key]
		if not spec.repeat and known.has(key):
			return false
		if data.rank < 0 and (id == Catalog.MAGIC or key in [Catalog.DELIVERY, Catalog.VOYAGE]):
			return false
		if int(data.points.get(id, 0)) >= Catalog.STEPS[-1] and (not spec.major or known.has(key)):
			var need := _cap_requirement(key, stream, offset, rules)
			if not need.is_empty():
				consumed.append([final_mark, need])
		_append(id, key, mark, rules)
		final_mark = mark
		final_key = key
	var last: Variant = value.last.get(id)
	if not exact(last, ["event", "ref"]) or not last.event is String or last.event != final_key:
		return false
	if not valid_id(last.ref) or not _source_for(final_key, last.ref) or token(last.ref) != final_mark:
		return false
	var prior: Variant = value.prior.get(id)
	var count := mini(Catalog.GATES.size() - 1, int(stream.length() / float(STRIDE)) - 1)
	if not prior is Array or prior.size() != count:
		return false
	for i: int in count:
		var ref: Variant = prior[i]
		if not valid_id(ref):
			return false
		var offset: int = stream.length() - (count + 1 - i) * STRIDE
		var mark: String = stream.substr(offset + 1, TOKEN)
		if token(ref) != mark or not _source_for(seen[mark], ref):
			return false
	data.prior[id] = prior.duplicate()
	data.acts[id] = stream
	data.last[id] = {"event": final_key, "ref": last.ref}
	var points: int = data.points[id]
	var stage: int = data.stages[id]
	return whole(value.points.get(id), points, points) and whole(value.stages.get(id), stage, stage)

func _read_clients(clients: Variant) -> bool:
	if not clients is Dictionary or clients.size() > MAX_CLIENTS:
		return false
	var limit := Catalog.TRUST_LIMIT
	for id: Variant in clients:
		if not valid_id(id, 48):
			return false
		var row: Variant = clients[id]
		if not row is Array or row.size() != 3:
			return false
		if not whole(row[0], 1, MAX_SERIAL) or not whole(row[1], -limit, limit):
			return false
		if not row[2] is String or row[2] not in ["completed", "abandoned", "failed", "cancelled"]:
			return false
		var change: int = Catalog.TRUST[row[2]]
		var previous := int(row[0]) - 1
		var lowest := maxi(-limit, previous * int(Catalog.TRUST.abandoned))
		var highest := mini(limit, previous * int(Catalog.TRUST.completed))
		if row[1] < maxi(-limit, lowest + change) or row[1] > mini(limit, highest + change):
			return false
		data.clients[id] = [int(row[0]), int(row[1]), row[2]]
	return true
