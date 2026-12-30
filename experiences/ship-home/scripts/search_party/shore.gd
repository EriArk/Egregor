# SPDX-License-Identifier: GPL-3.0-or-later
extends RefCounted
## A field case uses the island already under the pilot's feet. The rendered
## marks are short-lived. Only the adapter can validate a sighting and save it.
const Search = preload("adapter.gd")
const Case = Search.Case
const Readings = Search.Readings
const Journal = preload("journal.gd")
const Talk = preload("witness_talk.gd")
const L = preload("../game_language.gd")
const PREFIX := "field-search/"
const SAMPLE_PERIOD := .14
var marks := preload("field_marks.gd").new()
var field: Dictionary = {}
var _case: Dictionary = {}
var _lane
var remaining := .0
var _land := 0
var _until_sample := .0
var _retry := ""
var _return_approach := false
var _point := Vector3.INF
var _pick := ""
var _probe := ""
var _probe_point := Vector3.INF
var _scan_anchor := Vector3.INF

static func t(source: String) -> String:
	return L.t(source, "grass-field")

func clear() -> void:
	marks.clear()
	field = {}
	_case = {}
	_lane = null
	remaining = .0
	_land = 0
	_scan_anchor = Vector3.INF
	_until_sample = .0
	_retry = ""
	_return_approach = false
	_forget_focus()

func _forget_focus() -> void:
	_pick = ""
	_point = Vector3.INF
	_probe = ""
	_probe_point = Vector3.INF

func row(h) -> Dictionary:
	return Journal.active(h)

func _present(h) -> bool:
	return _land != 0 and h.outside and not h.crew.bridge.guest and not h.crew.seat \
		and not h.flight.remote_helm and is_instance_valid(h.wildlife.ranges) \
		and h.wildlife.ranges.get_instance_id() == _land and h.search.pilot == h.profile \
		and is_same(_case, h.flight.avionics.world.record.search_party)

func _available(h) -> bool:
	return _present(h) and not h.speech.visible and not h.paused and not h.rover.driving \
		and not h.editing and not h.transit_locked and not h.riding and h.kit.available()

func _commit(h, op: String, aim = null) -> bool:
	if not h.search.possible(h, op, aim): return false
	if not h.search.act(h, op, aim):
		h.notify(t("Couldn’t save the field notes. Try again."))
		return false
	_until_sample = .0
	_forget_focus()
	var facts: Dictionary = h.flight.avionics.world.record.search_party
	match op:
		"return":
			h.notify(t("Lio’s coordinates are in. The team knows where to find him.") if facts.has("relay") else t("The team has Lio’s notes in hand."))
		"boot", "animal":
			var sign: Array = facts[op]
			var pattern := t("Boot print · %d s ago · %03d°") if op == "boot" else t("Paw print · %d s ago · %03d°")
			h.notify(pattern % [sign[1], sign[2]])
		"observe", "compare":
			var note: Array = facts[op]
			var subject: String = {"family":"Family at the spring", "migrant":"Migrating flock",
				"herd-spring":"Watering hole", "rain-bower":"Rain shelter"}.get(note[3],"Watering hole")
			h.notify(t("%s · %02d:%02d · rain %d%%") % [t(subject), int(note[1]) / 60, int(note[1]) % 60, note[2]])
	return true

# A save refusal must not hammer the disk on every tick. The next explicit
# interaction retries the same fact against a fresh physical reading.
func _pass(h, op: String) -> void:
	if not h.search.possible(h, op):
		if _retry == op: _retry = ""
		return
	if _retry == op: return
	_retry = "" if _commit(h, op) else op

# Restoring a passenger puts them on the gangway. A spawn is not the
# arrival of a returning crew. Walk up to the transport or hand the notes
# over on using it. A failed write can be retried at that very same spot.
func _approach_return(h) -> void:
	if h.riding or h.editing: return
	var stop := Search._transport(h)
	if stop.is_empty(): return
	if not stop.here:
		if h.walker.global_position.distance_to(stop.point) > 3.: _return_approach = true
		if _retry == "return": _retry = ""
	elif _return_approach:
		_pass(h, "return")

func hand_over(h, kind: String) -> bool:
	if not h.search._shore(h) or not h.search._owner(h): return true
	var record: Dictionary = h.flight.avionics.world.record.search_party
	if Case.stage(record) != "return": return true
	var stop := Search._transport(h)
	if stop.get("kind", "") != kind or not stop.here or not h.search.possible(h,"return"): return true
	_retry = "" if _commit(h, "return") else "return"
	return _retry == ""

func tick(h, dt: float) -> void:
	if not h.outside or h.flight.mode != h.flight.Mode.BERTH or h.passage_site() != Case.SITE \
			or h.crew.bridge.guest or h.crew.seat or h.flight.remote_helm or h.profile.is_empty() \
			or h.search.pilot != h.profile or not is_instance_valid(h.wildlife.ranges):
		if _land != 0: clear()
		return
	var current: Dictionary = h.flight.avionics.world.record.search_party
	if current.is_empty() or current.has("later"):
		if _land != 0: clear()
		return
	var zone: int = h.wildlife.ranges.get_instance_id()
	if _land != zone:
		clear()
		_land = zone
	elif h.speech.visible:
		# Do not unload a talking actor because the portrait camera moved.
		return
	_until_sample -= dt
	if _until_sample > .0 and is_same(current, _case): return
	if not is_same(current, _case): _retry = ""
	_until_sample = SAMPLE_PERIOD
	_forget_focus()
	var phase := Case.stage(current)
	if not h.speech.visible and not h.paused and not h.transit_locked:
		if phase == "field":
			_pass(h, "enter")
		elif phase in ["search", "decide"] and h.rover.driving and not current.has("buggy"):
			_pass(h, "buggy")
		elif phase == "return":
			_approach_return(h)
	_case = h.flight.avionics.world.record.search_party
	field = h.search.field(h)
	_bearing(h)
	marks.sync(h, field)
	if field.is_empty() or not _available(h): return
	if _retry != "" and h.search.possible(h, _retry):
		_pick = _retry
		_point = h.walker.global_position + Vector3.UP * .65
		return
	_sample(h)

func _sample(h) -> void:
	var phase: String = field.stage
	var foot: Vector3 = h.walker.global_position
	if phase == "search":
		for kind: String in ["boot","animal"]:
			if _case.has(kind): continue
			var points: Array[Dictionary] = []
			points.assign(field.boots if kind == "boot" else field.animals)
			var sign := Readings.nearest(h, h.wildlife.ranges, points)
			if sign.is_empty(): continue
			var at: Vector3 = sign.point + Vector3.UP * .045
			if foot.distance_to(at) <= 1.9 and foot.distance_squared_to(at) < foot.distance_squared_to(_point):
				_point = at
				_pick = kind
			if Readings.scanner(h) and h.kit.aim(kind, at, h.walker) != "" \
					and foot.distance_squared_to(at) < foot.distance_squared_to(_probe_point):
				_probe = kind
				_probe_point = at
	var action := "compare" if phase == "done" else "observe"
	if phase not in ["search","decide","done"] or _case.has(action): return
	var shelter := action == "compare" and _case.has("study")
	var place: Vector3 = field.bower if shelter else field.spring
	if foot.distance_to(place) > 6. or not h.search.possible(h, action): return
	var point := place + Vector3.UP * (1.92 if shelter else .16)
	if _pick.is_empty():
		_pick = action
		_point = point
	if _probe.is_empty() and Readings.scanner(h) and h.kit.aim(action, point, h.walker) != "":
		_probe = action
		_probe_point = point

func station(h) -> String:
	if field.is_empty() or not _available(h): return ""
	var npc := marks.actor()
	if npc and h.walker.global_position.distance_squared_to(npc.global_position) <= 2.4 * 2.4 \
			and h.search.speaker(h, Case.PERSON, npc):
		return PREFIX + "person"
	if _pick.is_empty() or not h.store.writable: return ""
	return PREFIX + _pick

# The florist and the cash desk share a booth. Leave the right side and
# every visit after hearing her account to the normal freight terminal.
func counter(h) -> String:
	if field.get("stage","") != "search" or _case.has("witness") or not _available(h): return ""
	var npc: Node3D = h.search.speaker(h, Search.FLORIST)
	if not npc: return ""
	var desk: Vector3 = h.flight.to_global(h.flight.quay_desks[h.visit_berth()])
	var side := (npc.global_position - desk).slide(Vector3.UP).normalized()
	var tangent := side.cross(Vector3.UP)
	var offset: Vector3 = h.walker.global_position - desk
	return PREFIX + "florist" if offset.dot(tangent) <= .35 else ""

func depot(h) -> void:
	if not _available(h) or not h.at_quay() or h._station() != PREFIX + "florist": return
	h.walker.walking = false
	h.walker.attend(null)
	h.computer.open_terminal()

func caption(id: String) -> String:
	match id.trim_prefix(PREFIX):
		"person": return Talk.caption(Case.PERSON)
		"florist": return Talk.caption(Search.FLORIST)
		"boot": return t("Inspect the boot print")
		"animal": return t("Inspect the paw print")
		"observe": return t("Watch the spring")
		"compare": return t("Compare observations")
	return t("Try saving the notes again")

func target(h, id: String) -> Variant:
	if not _present(h): return null
	var op := id.trim_prefix(PREFIX)
	var npc: Node3D
	if op == "florist":
		npc = h.search.speaker(h, Search.FLORIST)
	elif op == "person":
		npc = marks.actor()
	elif op == _pick and _point.is_finite():
		return _point
	if npc: return npc.global_position + Vector3.UP * .82
	return null

func interact(h, id: String) -> void:
	if not _available(h) or h._station() != id: return
	var op := id.trim_prefix(PREFIX)
	if op in ["florist", "person"]:
		var identity: String = Search.FLORIST if op == "florist" else Case.PERSON
		var npc: Node3D = h.search.speaker(h, identity, null if op == "florist" else marks.actor())
		if npc: Talk.begin(h, h.search, identity, npc)
	elif op == _pick:
		_commit(h, op)
		_until_sample = .0

func scan_key(k, native_key: String) -> String:
	if _probe == "" or not _available(k.home) or k.current_warning or not Readings.scanner(k.home): return native_key
	if native_key != "" and (not k.known(native_key) or k.home.crew.bridge.field.rescan()): return native_key
	if k.aim(_probe, _probe_point, k.home.walker) == "": return native_key
	var key := PREFIX + _probe
	# A bearing belongs to one physical print, never to the whole species.
	# A change in the age of that same print should not reset its exposure.
	if k.locked == key and not _scan_anchor.is_equal_approx(_probe_point): k.progress = .0
	_scan_anchor = _probe_point
	return key

func finish_scan(k, key: String) -> void:
	if _probe.is_empty() or not _available(k.home) or not Readings.scanner(k.home) or k.current_warning: return
	if key.begins_with(PREFIX):
		if key != PREFIX + _probe or not _scan_anchor.is_equal_approx(_probe_point): return
	else:
		# The first reading at a spring/shelter discovers it in the ordinary
		# catalogue. The same exposure can also make a dated observation.
		# Never grant the latter on a failed save or a different target.
		if _probe not in ["observe","compare"] or not k.known(key): return
		var shelter := _probe == "compare" and _case.has("study")
		if key != ("rain-bower" if shelter else "herd-spring"): return
	_commit(k.home, _probe, _probe_point)

# Only this rendering sample is redirected. The adapter still proves
# everything at its original location, independent of the pin and HUD.
func _bearing(h) -> void:
	remaining = .0
	if field.is_empty() or not field.target.is_finite() or field.driving or field.hint == "rover":return
	var zone = h.wildlife.ranges
	if not _lane:
		if not zone.climate.fieldwalk:return
		_lane = zone.climate.fieldwalk.join(h.search.footpath())
	var goal: Vector3 = field.target
	if field.hint in ["trail","herd-spring"]: goal = field.spring
	var measurement := {}
	var next: Vector3 = _lane.toward(zone.to_local(h.walker.global_position),zone.to_local(goal),measurement)
	remaining = measurement.get("distance",.0)
	field.target = zone.to_global(next)

func waypoint(h) -> Vector3:
	return marks.target() if _present(h) else Vector3.INF

func heading() -> String:
	match field.get("hint",""):
		"boot": return t("Boot prints on the trail")
		"trail": return t("Follow the trail to the spring")
		"witness": return t("Florist at Reed 03")
		"rain-bower": return t("Rain shelter")
		"herd-spring": return t("Watering hole")
		"person": return t("Lio by the spring")
		"lift": return t("Back to the ship’s lift")
		"reed": return t("Return to Reed 03")
		"rover", "buggy": return t("Back to the buggy bay")
		"park": return t("Clearing by the trail")
		"track": return t("Road to the clearing")
	return ""
