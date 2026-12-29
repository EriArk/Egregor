# SPDX-License-Identifier: GPL-3.0-or-later
extends RefCounted
## A bounded private case in CaptainRecord. Only the shore adapter supplies
## evidence. The phase and the next assignment are derived, never serialized.
const KEY := "return-flight/grass"
const PERSON := "orchard/field-naturalist"
const PLACE := "orchard"
const SITE := 1 # contact, not the berth index
const PRINT_LIFE := preload("trail.gd").MAX_AGE
const SPECIES := {"pearpuff":44, "duskbrush":44, "reedhare":105}
const SUBJECTS := ["herd-spring", "family", "migrant"]
const DATES := ["opened", "later", "witness", "buggy", "meet", "study", "relay"]
const NOTES := ["enter", "boot", "animal", "observe", "return", "compare"]

static func stage(row: Dictionary) -> String:
	if row.is_empty(): return "offer"
	if row.has("later"): return "later"
	if row.has("return"): return "done"
	if row.has("study") or row.has("relay"): return "return"
	if row.has("meet"): return "decide"
	return "search" if row.has("enter") else "field"

static func journal(row: Dictionary) -> Dictionary:
	var state := stage(row)
	var outcome := "study" if row.has("study") else ("relay" if row.has("relay") else "")
	var follow := ""
	if state == "done" and not row.has("compare"):
		follow = "rain-bower" if outcome == "study" else "herd-spring"
	return {"key":KEY, "goal":SITE, "person":PERSON, "stage":state,
		"outcome":outcome, "follow":follow, "facts":row.duplicate(true),
		"distinguished":row.has("boot") and row.has("animal")}

static func _whole(n: Variant, lo: int, hi: int) -> bool:
	return (n is int or n is float) and is_finite(float(n)) and n >= lo and n <= hi and n == floor(n)

static func _note(key: String, note: Variant, row: Dictionary, now: int) -> bool:
	if not note is Array or note.size() != (2 if key in ["enter", "return"] else 4):
		return false
	if not _whole(note[0], int(row.opened), now): return false
	match key:
		"enter": return note[1] in ["foot", "buggy"]
		"return": return note[1] in ["lift", "reed", "buggy"]
		"boot", "animal":
			if not _whole(note[2], 0, 359): return false
			if key == "boot":
				var elapsed := int(note[0]) - int(row.enter[0])
				return note[3] == "boot" and _whole(note[1], elapsed + 5, PRINT_LIFE - 1)
			return note[3] is String and SPECIES.has(note[3]) and _whole(note[1], 0, SPECIES[note[3]] - 1)
		"observe", "compare":
			if not _whole(note[1], 0, 1439) or not _whole(note[2], 0, 100): return false
			if key == "compare" and row.has("study"): return note[3] == "rain-bower"
			return note[3] in SUBJECTS
	return false

static func valid(value: Variant, now: int) -> bool:
	if not value is Dictionary or now < 0 or now > 2147483647: return false
	if value.is_empty(): return true
	var row: Dictionary = value
	if row.size() > 3 + DATES.size() + NOTES.size(): return false
	if not _whole(row.get("version"), 1, 1) or row.get("person") != PERSON or row.get("place") != PLACE:
		return false
	if not _whole(row.get("opened"), 0, now): return false
	for key in row:
		if typeof(key) not in [TYPE_STRING, TYPE_STRING_NAME] or (key not in DATES and key not in NOTES and key not in ["version", "person", "place"]):
			return false
	for key in DATES:
		if row.has(key) and not _whole(row[key], int(row.opened), now): return false
	if not row.has("enter"):
		return row.size() == 4 + int(row.has("later"))
	for key in NOTES:
		if row.has(key) and not _note(key, row[key], row, now): return false
	var start := int(row.enter[0])
	var latest := start
	for key in ["buggy", "witness", "boot", "animal", "observe", "meet"]:
		if not row.has(key): continue
		var at := int(row[key][0]) if key in NOTES else int(row[key])
		if at < start: return false
		latest = maxi(latest, at)
	if row.enter[1] == "buggy" and row.get("buggy") != start: return false
	if row.has("boot") and row.has("meet") and row.boot[0] > row.meet: return false
	if row.has("witness") and row.has("meet") and row.witness > row.meet: return false
	if row.has("study") and (row.has("relay") or not row.has("observe")): return false
	if row.has("study") or row.has("relay"):
		var choice := int(row.get("study", row.get("relay")))
		if not row.has("meet") or choice < latest: return false
		latest = choice
	elif row.has("return"): return false
	if row.has("later") and (row.later < latest or row.has("return")): return false
	if row.has("return") and row["return"][0] < latest: return false
	return not row.has("compare") or (row.has("return") and row.compare[0] >= row["return"][0])

## Copy on write. {} means rejected, never an instruction to erase a case.
## Notes are [time, mode], [time, age, local bearing, species] or
## [time, local minute of day, rain percent, subject].
static func advance(row: Dictionary, op: String, now: int, proof: Array = []) -> Dictionary:
	if not valid(row, now) or (op not in NOTES and not proof.is_empty()): return {}
	var next := row.duplicate(true)
	var state := stage(row)
	match op:
		"accept", "later":
			if state == "offer":
				next = {"version":1, "person":PERSON, "place":PLACE, "opened":now}
			elif op == "accept" or state in ["done", "later"]: return {}
			if op == "later": next["later"] = now
		"resume":
			if state != "later": return {}
			next.erase("later")
		_:
			if row.has(op) or state in ["offer", "later"]: return {}
			match op:
				"enter":
					if state != "field": return {}
					if proof == ["buggy"]: next["buggy"] = now
				"witness", "boot", "meet":
					if state != "search": return {}
				"animal", "observe", "buggy":
					if state not in ["search", "decide"]: return {}
				"study", "relay":
					if state != "decide": return {}
				"return":
					if state != "return": return {}
				"compare":
					if state != "done": return {}
				_: return {}
			if op in NOTES: next[op] = [now] + proof
			else: next[op] = now
	return next if valid(next, now) else {}

## Called after valid(), including for a JSON round trip through floats.
static func restore(data: Dictionary) -> Dictionary:
	var row := data.duplicate(true)
	if row.is_empty(): return row
	row.version = 1
	for key in DATES:
		if row.has(key): row[key] = int(row[key])
	for key in NOTES:
		if not row.has(key): continue
		for i in row[key].size() - 1: row[key][i] = int(row[key][i])
	return row
