# SPDX-License-Identifier: GPL-3.0-or-later
extends "walk.gd"
## Rivet keeps the same two round trips. A work call changes which one
## leaves Brin's bench next. Hands, gait and conversations still use Walk.
const Slip = preload("../slipway_art/works.gd")
const SHIFT := preload("../keel_book/yard.gd").SHIFT
const Site = Slip.Site
const Loft = Slip.Loft
# The crane and press are also bends in public paths. Keep the entire
# fourteen-second stop on the tool side, clear of both walking segments.
const WORK_SIDE := {"gantry": Vector3(-.94,0,.38), "ways": Vector3(.92,0,.18)}
var departures: Dictionary[String, float] = {}
var _stage := ""
var _started := 0
var _due := 0
var _receipt_until := 0
var _next := ""
var _offset := 0.
var _tick := -1

static func work_post(id: String) -> Vector3:
	return Site.at(id) + WORK_SIDE[id]


# The press can run independently of a personal booking, even with no
# traced ingredients. A finished lot in latest cannot start the press.
static func _running(batch: Variant, tick: int) -> int:
	if not batch is Dictionary or batch.get("dest") != Site.Channel.HOME:
		return 0
	var first: Variant = batch.get("start")
	var last: Variant = batch.get("due")
	if not (first is int or first is float) or not (last is int or last is float):
		return 0
	return int(last) if first >= 0 and first <= tick and tick < last and is_finite(last) else 0

func assign(record: Dictionary, tick: int) -> void:
	var local := tick >= 0 and Slip._local(record)
	if tick < _tick:
		_offset = 0.
	if tick < _tick or not local:
		_stage = ""
		_started = 0
		_due = 0
	if tick < _tick or not local or (_receipt_until > 0 and tick >= _receipt_until):
		_next = ""
		_receipt_until = 0
	_tick = tick
	if not local:
		return
	var stage: String = record.stage if not Slip._order(record).is_empty() else ""
	var due := _running(record.get("production"),tick)
	var latest: Variant = record.get("latest")
	# Yard.production can finish and restart in the same second. Receive
	# only a traced batch we actually watched, once. A missed second is
	# fine, but don't send Rivet after an old load on a later yard shift.
	var finished: bool = _due > 0 and _due <= tick and tick < _due + SHIFT and latest is Dictionary \
			and latest.get("dest") == Site.Channel.HOME and latest.get("start") == _started \
			and latest.get("due") == _due and latest.get("cast") == false \
			and latest.get("inputs") is Array and not latest.inputs.is_empty()
	if stage != _stage or due != _due:
		_receipt_until = _due + SHIFT if finished else 0
		if finished or (stage != _stage and stage in ["framed","painted","trial","issued"]):
			_next = "gantry"
		elif due > 0:
			_next = "ways"
		else:
			_next = ""
	_stage = stage
	_started = int(record.production.start) if due > 0 else 0
	_due = due

# Both departure times follow a stay at exactly the same bench. Retiming
# only the stationary part preserves every eased step, including a return
# from the other end. Repeated reports never restart a walk or a gesture.
func sample(clock: float, reduced := false) -> void:
	super.sample(clock+_offset,reduced)
	if action == "walk":
		if _receipt_until > 0 and _next.is_empty() and steps[segment].points[0] == work_post("gantry"):
			_receipt_until = 0
		return
	if not _next.is_empty() and departures.has(_next):
		if p == end:
			_offset = departures[_next] - minf(left,3.) - clock
			_next = ""
			super.sample(clock+_offset,reduced)
		elif p == work_post(_next):
			_next = ""
			# Make a late signal visible even on the last frame of a stop.
			if left < 3.:
				_offset -= 3. - left
				super.sample(clock+_offset,reduced)
		elif left > 2.:
			_offset += left - 2.
			super.sample(clock+_offset,reduced)
	if p == end:
		# The allocated coupling stays on the counter even if the press
		# is running for a different hull. Inspect the press from the ways.
		if _stage == "reserved":
			target = Loft.BED
		elif _due > 0:
			action = "inspect"
			target = Loft.PRESS
		elif _stage == "framed":
			action = "inspect"
			target = Slip.Cradle.BELT
		elif _stage == "painted":
			action = "measure"
			target = Slip.Cradle.POSTS[0]
		elif _stage in ["trial","issued"]:
			action = "report"
			target = Slip.Tally.FRAME
	elif p == work_post("ways") and _due > 0:
		target = Loft.PRESS
	elif p == work_post("gantry"):
		if _receipt_until > 0:
			action = "check"
			target = Loft.LIFT
		elif _stage in ["reserved","framed","painted"]:
			action = "check"
			target = Slip.Cradle.BELT if _stage == "framed" else Slip.Cradle.POSTS[0]
		elif _stage == "issued":
			target = Site.WALK_IN
