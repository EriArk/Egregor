# SPDX-License-Identifier: GPL-3.0-or-later
extends RefCounted
## Public, unpaid works. A step is a physical observation or a living release.
## Sites are visit_berth indices, never sector coordinates or contact IDs.
const PREFIX := "lifeline/"
const CONTACT := {1: 1, 3: 8, 9: 18}
const CASES := {
	"fan": ["biology", "species_identified", ["crown", "holdfast"]],
	"shoal": ["biology", "stock_survived", ["shoal", "counter"]],
	"spawn": ["biology", "spawning_restored", ["bed", "reeds"]],
	"channel": ["biology", "habitat_revived", ["channel", "sill", "estuary"]],
	"air": ["rescue", "aid_delivered", ["intake", "oxygen"]],
	"ray": ["rescue", "casualty_stabilized", ["ray", "pulse"]],
	"net": ["rescue", "evacuation_finished", ["snare", "net"]],
	"launch": ["rescue", "search_party_home", ["tag", "relay", "lights"]]
}
# Facing seaward. Positive X is the angler's left. Slots are shared only
# between mutually exclusive stages of the same service.
const SLOTS := [Vector3(2.92, 0, 2.72), Vector3(-2.92, 0, 2.72),
		Vector3(1.47, 0, 4.12), Vector3(-1.47, 0, 4.12)]
const BUOYS := {
	"crown": [1, 0], "holdfast": [1, 1], "snare": [1, 3],
	"counter": [3, 0], "pulse": [3, 1], "sill": [3, 2], "relay": [3, 3],
	"intake": [9, 0], "oxygen": [9, 1], "estuary": [9, 2], "lights": [9, 3]
}
# Rank of the reading to act on after comparing all three probes.
# Oxygen and roots need help at their weakest, the net must be slack.
const TARGET := {
	"crown": 2, "holdfast": 0, "snare": 0,
	"counter": 2, "pulse": 1, "sill": 1, "relay": 2,
	"intake": 2, "oxygen": 0, "estuary": 1, "lights": 2
}
# A full displayed metre on either side of each boundary belongs to a single
# species. Use actual reach and a sector of water, not a thumbstick-only aim.
const BANDS := {
	"shoal": [3, "glassfin", 5, 8], "bed": [9, "loach", 10, 13],
	"reeds": [9, "glassfin", 5, 8], "channel": [1, "loach", 10, 13],
	"ray": [3, "ribbon", 11, 15], "net": [1, "glassfin", 5, 8],
	"tag": [9, "ribbon", 15, 17]
}


static func site(step: String) -> int:
	return BUOYS[step][0] if BUOYS.has(step) else BANDS[step][0]


static func job(step: String) -> String:
	for id: String in CASES:
		if step in CASES[id][2]:
			return id
	return ""


static func current(marks: Dictionary, id: String) -> String:
	for step: String in CASES[id][2]:
		if not marks.has(PREFIX + step):
			return step
	return ""


static func valid_stream(key: String) -> bool:
	return key.begins_with(PREFIX) and job(key.trim_prefix(PREFIX)) != ""


# CaptainRecord checks the type, bounds and date of every stream first.
static func ordered(marks: Dictionary) -> bool:
	for row: Array in CASES.values():
		var last := -1
		var gap := false
		for step: String in row[2]:
			if not marks.has(PREFIX + step):
				gap = true
			elif gap or int(marks[PREFIX + step]) < last:
				return false
			else:
				last = int(marks[PREFIX + step])
	return true


static func admitted(book, id: String) -> bool:
	return book != null and CASES.has(id) and book.can_lead(CASES[id][0], CASES[id][1])


static func correct(step: String, values: Array, lane: int) -> bool:
	if not TARGET.has(step) or values.size() != 3 or lane < 0 or lane >= values.size():
		return false
	var levels := values.duplicate()
	levels.sort()
	return levels[0] > 0 and levels[0] < levels[1] and levels[1] < levels[2] \
			and values[lane] == levels[TARGET[step]]


static func open_at(book, marks: Dictionary, berth: int) -> Array[String]:
	var list: Array[String] = []
	for id: String in CASES:
		var step := current(marks, id)
		if step != "" and site(step) == berth and admitted(book, id):
			list.append(step)
	return list


# local is the actual splash relative to the rod's foot in the casting frame:
# X along the pier, Z seaward, Y above still water. The normal rod spans ±.38.
static func hit(step: String, local: Vector3, reach: float, species: String) -> bool:
	if not BANDS.has(step) or not local.is_finite() or not is_finite(reach):
		return false
	var band: Array = BANDS[step]
	var d := Vector2(local.x, local.z).length()
	return species == band[1] and roundi(reach) >= band[2] and roundi(reach) <= band[3] \
			and reach >= 4.0 and reach <= 17.0 and absf(d - reach) < 0.055 \
			and absf(local.y) < 0.1 and local.z > 0.0 and absf(local.x) <= local.z * 0.38 + 0.025


static func benefit(step: String) -> Dictionary:
	var id := job(step)
	if id.is_empty() or CASES[id][2].back() != step:
		return {}
	var care: bool = CASES[id][0] == "biology"
	var points := 4 + 2 * (CASES.keys().find(id) % 4)
	return {"site": CONTACT[site(step)], "field": "habitat" if care else "comfort", "gain": points}


# The restored mouth or the returned launch spares one point of environmental
# pressure on separate working shifts. Idle recovery and input costs stay intact.
static func buffer(marks: Dictionary, now: int, period: int) -> int:
	if period <= 0 or now % period != 0:
		return 0
	var cycle := now % (4 * period)
	if cycle == 0 and int(marks.get(PREFIX + "estuary", now)) < now:
		return 1
	if cycle == period * 2 and int(marks.get(PREFIX + "lights", now)) < now:
		return 1
	return 0
