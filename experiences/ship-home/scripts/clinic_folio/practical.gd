# SPDX-License-Identifier: GPL-3.0-or-later
extends RefCounted
## Practical desk at the council. Its inputs are existing, eligible records.
## Its only output is whether this exact set of exercises has been completed.
## No passage of time, dialogue, animation or click on a record can pass it.
const Visit = preload("visit.gd")
const Career = Visit.Career
const ROWS := 4
const COLUMNS := 7
const RELAY := 3
const ROUTES := {
	"chart": "Go through the beacon on the way out and back.",
	"logistics": "Take the passengers to their destination via the new interchange.",
	"space": "Escort the ship via the patrol beacon.",
	"ground": "Guide the group through the shelter.",
	"rescue": "Reach the casualty and bring them back.",
	"settlement": "Link the supply depot to the camp via the relay."
}
# Three integer controls and their measured outputs. The same coefficients
# drive the formula on the panel and the actual response of the instruments.
const RIGS := {
	"pilot": [["Port jet", "Starboard jet", "Brake"], [[1,-1,0], [1,1,0], [0,1,1]]],
	"engineering": [["Drive", "Clutch", "Load"], [[1,1,0], [0,1,1], [2,0,-1]]],
	"research": [["Aperture", "Exposure", "Filter"], [[1,1,0], [0,1,-1], [1,0,0]]],
	"magic": [["Source", "Focus", "Damping"], [[2,1,0], [0,1,1], [1,0,-1]]],
	"craft": [["Grain", "Beans", "Fruit"], [[1,1,1], [0,1,1], [2,0,1]]],
	"management": [["Early shift", "Swing shift", "Late shift"], [[1,1,0], [0,1,1], [1,0,1]]]
}
const GAUGES := {
	"pilot": ["Counterspin", "Thrust", "Docking force"],
	"engineering": ["Torque", "Traction", "Load margin"],
	"research": ["Light", "Offset", "Detail"],
	"magic": ["Power", "Flow", "Stability"],
	"craft": ["Portions", "Fibre", "Energy"],
	"management": ["Morning", "Evening", "Overlap"]
}
const SAMPLES := {
	"trade": ["Mass", "Seal", "Set a lot aside if either reading falls outside its range."],
	"industry": ["Grade", "Moisture", "Pick every ore sample that meets both limits."],
	"biology": ["Heat", "Salinity", "Move the fry to all suitable pools."]
}

var _tasks := []
var _level := 0
var _step := 0
var _round := 0
var _rng := RandomNumberGenerator.new()
var id := ""
var event := ""
var kind := ""
var error := ""
var focus := 0
var trail := []
var obstacles := []
var beacon := 0
var start := 0
var finish := 0
var knobs := []
var goal := []
var limits := []
var samples := []
var chosen := []


static func t(text: String) -> String:
	return Visit.t(text)


func begin(action: Dictionary) -> bool:
	if not _tasks.is_empty() or action.get("kind") != "trial" or not action.get("proofs") is Array:
		return false
	var mixed: bool = action.path == "mixed"
	var fields := []
	var tasks := []
	var catalog := Career.rules()
	if action.proofs.size() != (catalog.mixed if mixed else 1) or action.target < 1 or action.target > catalog.gates.size():
		return false
	for proof: Dictionary in action.proofs:
		if proof.owner != action.owner or not proof.contribution or not catalog.evidence.has(proof.key):
			return false
		var field: String = catalog.evidence[proof.key].career
		if (not mixed and field != action.path) or field in fields:
			return false
		if not ROUTES.has(field) and not (RIGS.has(field) and GAUGES.has(field)) and not SAMPLES.has(field):
			return false
		fields.append(field)
		tasks.append({"id": field, "event": proof.key,
			"variant": hash([proof.source, proof.key, action.target])})
	_tasks = tasks
	_level = action.target
	_start()
	return true


func _start() -> void:
	var task: Dictionary = _tasks[_step]
	id = task.id
	event = task.event
	_rng.seed = task.variant
	_round = 0
	_new_round()


func _new_round() -> void:
	focus = 0
	error = ""
	if ROUTES.has(id):
		kind = "route"
		_route()
	elif RIGS.has(id):
		kind = "rig"
		_rig()
	else:
		kind = "samples"
		_samples()


func rounds() -> int:
	if kind == "route":
		return 2 if id in ["chart", "rescue"] else 1
	return 2 if id in ["research", "magic", "pilot"] or _level >= 4 else 1


func progress() -> String:
	var line := t("Task %d / %d") % [mini(_step + 1, _tasks.size()), _tasks.size()]
	if rounds() > 1:
		line += "   ·   " + t("Pass %d / %d") % [_round + 1, rounds()]
	return line


func passed() -> bool:
	return not _tasks.is_empty() and _step == _tasks.size()


func _complete() -> void:
	error = ""
	if _round + 1 < rounds():
		_round += 1
		_new_round()
		return
	_step += 1
	if not passed():
		_start()


func goal_text() -> String:
	match kind:
		"route": return t("Return via the beacon.") if returning() else t(ROUTES[id])
		"samples": return t(SAMPLES[id][2])
		_: return t("New targets. Adjust all three readings to match.") if _round else t("Use A, B and C to bring all three readings on target.")


func help() -> String:
	match kind:
		"route": return t("One column per step. Stay in your lane or move one over. Avoid crosses.")
		"samples": return t("The limits count too. Select again to unmark.")
		_: return t("Adjust with − and +. Go down to check the result.")


func returning() -> bool:
	return _round == 1 and kind == "route"


func column() -> int:
	return COLUMNS - trail.size() if returning() else trail.size() - 1


func next_column() -> int:
	return column() + (-1 if returning() else 1)


func destination() -> int:
	return start if returning() else finish


func _route() -> void:
	# Build an actual traversable corridor first, then close side lanes.
	# The return trip uses the very same chart and the same beacon.
	if not returning():
		obstacles.clear()
		start = _rng.randi_range(0, ROWS - 1)
		var y := start
		for x: int in COLUMNS:
			if x > 0:
				var choices := []
				for lane: int in ROWS:
					if absi(lane - y) <= 1 and (lane != y or x % 2 == 0):
						choices.append(lane)
				# Require an actual change of lane before the first beacon.
				if x == RELAY and choices.size() > 1:
					choices.erase(start)
				y = choices[_rng.randi_range(0, choices.size() - 1)]
			if x == RELAY:
				beacon = y
			if x == COLUMNS - 1:
				finish = y
			var closed := []
			for lane: int in ROWS:
				if lane != y and (x in [0, RELAY, COLUMNS - 1] or (x == 1 and lane == start)
						or _rng.randi_range(1, 10) <= 2 + _level):
					closed.append(lane)
			obstacles.append(closed)
	trail = [finish if returning() else start]
	focus = trail[0]


func _move(lane: int) -> void:
	var x := next_column()
	if lane < 0 or lane >= ROWS:
		return
	focus = lane
	if absi(lane - int(trail.back())) > 1:
		error = t("Too far across. Undo a step and change lanes earlier.")
	elif x == RELAY and lane != beacon:
		error = t("Pass through the marked beacon.")
	elif x in [0, COLUMNS - 1] and lane != destination():
		error = t("Move into the lane with the destination marker.")
	elif lane in obstacles[x]:
		error = t("Lane blocked. Choose another lane or undo a step.")
	else:
		trail.append(lane)
		error = ""
		if trail.size() == COLUMNS:
			_complete()


func readings(values: Array) -> Array:
	var output := []
	for coefficients: Array in RIGS[id][1]:
		var value := 0
		for i: int in 3:
			value += int(values[i]) * int(coefficients[i])
		output.append(value)
	return output


func formula(channel: int) -> String:
	var text := ""
	var terms: Array = RIGS[id][1][channel]
	for i: int in 3:
		var n: int = terms[i]
		if n == 0:
			continue
		if not text.is_empty():
			text += " + " if n > 0 else " − "
		text += (str(absi(n)) if absi(n) > 1 else "") + "ABC"[i]
	return text


func _rig() -> void:
	# On the second pass the operator keeps the settings, but the reference
	# changes. Construct a reachable non-trivial target, never a preset answer.
	if _round == 0:
		knobs = [4, 4, 4]
	var values := []
	for i: int in 3:
		var span := mini(4, 1 + _level)
		var n := _rng.randi_range(4 - span, 4 + span)
		values.append(n if n != knobs[i] else n + 1)
	goal = readings(values)
	if goal == readings(knobs):
		values[0] = (int(values[0]) + 1) % 10
		goal = readings(values)


func _samples() -> void:
	limits = []
	samples = []
	chosen = []
	for axis: int in 2:
		var low := _rng.randi_range(14, 70)
		limits.append(Vector2i(low, low + 12 - _level))
	var count := _rng.randi_range(2, 4)
	var order := range(6)
	for i: int in range(5, 0, -1):
		var j := _rng.randi_range(0, i)
		var pick: int = order[i]
		order[i] = order[j]
		order[j] = pick
	for i: int in 6:
		var pair := []
		for bound: Vector2i in limits:
			pair.append(_rng.randi_range(bound.x, bound.y))
		if order[i] >= count:
			var side := _rng.randi_range(0, 1)
			var gap := _rng.randi_range(1, 7 - _level)
			pair[side] = limits[side].x - gap if _rng.randf() < 0.5 else limits[side].y + gap
		samples.append(pair)
		chosen.append(false)


func _check() -> void:
	if kind == "rig":
		var actual := readings(knobs)
		for i: int in 3:
			if actual[i] != goal[i]:
				var caption := t(GAUGES[id][i]) + "  ·  " + formula(i)
				error = t("%s is too low.") % caption if actual[i] < goal[i] else t("%s is too high.") % caption
				for j: int in 3:
					if RIGS[id][1][i][j] > 0:
						focus = j * 2 + int(actual[i] < goal[i])
						break
				return
	else:
		for i: int in samples.size():
			var inside := true
			for axis: int in 2:
				var value: int = samples[i][axis]
				inside = inside and value >= limits[axis].x and value <= limits[axis].y
			if chosen[i] != (not inside if id == "trade" else inside):
				error = t("Sample %d meets both limits.") % (i + 1) if inside else t("Sample %d is out of range.") % (i + 1)
				focus = i
				return
	_complete()


func key() -> String:
	if kind == "route":
		return "lane/" + str(focus)
	return "action" if focus == 6 else "part/" + str(focus)


func verb() -> String:
	if kind == "route":
		return t("Advance")
	if focus == 6:
		return t("Check")
	return t("Toggle") if kind == "samples" else t("Adjust")


func navigate(cmd: String) -> void:
	if passed():
		return
	if cmd == "enter":
		activate(key())
		return
	if kind == "route":
		match cmd:
			"left": activate("undo")
			"up": focus = maxi(0, focus - 1)
			"down": focus = mini(ROWS - 1, focus + 1)
			"right": _move(focus)
		return
	var columns := 2 if kind == "rig" else 3
	match cmd:
		"up": focus = maxi(0, focus - columns)
		"down": focus = mini(6, focus + columns)
		"left": focus = maxi(0, focus - 1)
		"right": focus = mini(6, focus + 1)
		"first": focus = 0
		"last": focus = 6


func activate(target: String) -> void:
	if passed():
		return
	if kind == "route":
		if target == "undo" and trail.size() > 1:
			trail.pop_back()
			focus = trail.back()
			error = ""
		elif target == "action":
			_move(focus)
		elif target.begins_with("lane/"):
			_move(target.get_slice("/", 1).to_int())
	elif target == "action":
		_check()
	elif target.begins_with("part/"):
		focus = clampi(target.get_slice("/", 1).to_int(), 0, 5)
		error = ""
		if kind == "samples":
			chosen[focus] = not chosen[focus]
		else:
			var channel := focus >> 1
			knobs[channel] = clampi(knobs[channel] + (-1 if focus % 2 == 0 else 1), 0, 9)
