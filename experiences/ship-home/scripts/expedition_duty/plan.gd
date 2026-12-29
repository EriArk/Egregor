# SPDX-License-Identifier: GPL-3.0-or-later
extends RefCounted
## One case per lab shift. Only the four fields in duty survive the counter.
const LAB := 15
const SHIFT := 600
const KEYS := ["orchard-water", "orchard-sand", "orchard-pollen"]


static func team_id(e: Dictionary) -> String:
	return "orchard-field-%d" % e.slot


static func member(e: Dictionary, index: int) -> String:
	# PassengerService.member uses this seat identity on the ferry and at camp.
	return "%s/%d" % [team_id(e), index]


static func priority(w) -> Array:
	var counts: Array = w.expedition.get("archive", [0, 0, 0])
	var offset := posmod(floori(float(w.now) / SHIFT) + int(w.ports[str(LAB)].batches), KEYS.size())
	var order := [0, 1, 2]
	order.sort_custom(func(a, b): return counts[a] < counts[b] if counts[a] != counts[b] else posmod(a - offset, 3) < posmod(b - offset, 3))
	return order


static func offer(w, kind: String, choice: int) -> Dictionary:
	if kind not in ["commission", "expedition"] or choice not in [1, 2] or (kind == "commission" and choice != 1):
		return {}
	var order := priority(w)
	var slot := floori(float(w.now) / SHIFT)
	var e := {"slot": slot, "role": "researcher", "carrier": "reed", "phase": "ready",
			"need": (1 << int(order[0])) | (1 << int(order[choice])), "samples": 0,
			"archive": w.expedition.get("archive", [0, 0, 0]).duplicate()}
	e.duty = {"kind": kind, "first": KEYS[order[0]],
			"receiver": member(e, 0) if kind == "commission" else "", "handed": false}
	return e


static func first(e: Dictionary) -> int:
	return KEYS.find(e.duty.first)


static func control(e: Dictionary) -> int:
	return [1, 2, 4].find(int(e.need) ^ (1 << first(e)))


static func receiver(e: Dictionary) -> int:
	if e.duty.receiver == "":
		return -1
	return 0 if e.duty.receiver == member(e, 0) else 1


# Called after the ordinary trip validator has checked slot, archive, mask and phase.
# The tiebreaker is a live production counter. Never replay it on a saved order.
static func valid(e: Dictionary) -> bool:
	var d: Variant = e.get("duty")
	if not d is Dictionary or d.size() != 4 or d.get("kind") not in ["commission", "expedition"] \
			or d.get("first") not in KEYS or not d.get("receiver") is String or not d.get("handed") is bool:
		return false
	if e.role != "researcher" or e.has("rover") or (e.phase in ["ready", "out"] and e.carrier != "reed"):
		return false
	var bit := 1 << first(e)
	if not (int(e.need) & bit) or d.receiver not in ["", member(e, 0), member(e, 1)]:
		return false
	if d.kind == "commission" and d.receiver != member(e, 0):
		return false
	var counts: Array = e.archive.duplicate()
	for i in KEYS.size():
		if e.phase == "done" and int(e.need) & (1 << i):
			counts[i] -= 1
		if counts[i] < 0 or counts[i] > e.slot:
			return false
	if counts[first(e)] != counts.min():
		return false
	if d.kind == "commission" and counts[control(e)] > counts[3 - first(e) - control(e)]:
		return false
	if e.phase in ["ready", "out"]:
		return not d.handed and e.samples == 0 and (d.kind == "commission" or d.receiver == "")
	if e.phase != "field":
		return d.receiver != "" and d.handed and e.samples == e.need
	if d.receiver == "":
		return not d.handed and e.samples == 0
	return int(e.samples) in [bit, int(e.need)] if d.handed else int(e.samples) in [0, bit]


static func step(e: Dictionary) -> String:
	if e.phase != "field":
		return "file" if e.phase == "lab" else e.phase
	if receiver(e) < 0:
		return "assign"
	if not e.duty.handed:
		return "handoff" if e.samples else "first"
	return "seal" if e.samples == e.need else "control"


static func open_samples(e: Dictionary) -> int:
	if not e.has("duty"):
		return int(e.get("need", 0))
	match step(e):
		"first": return 1 << first(e)
		"control": return 1 << control(e)
	return 0
