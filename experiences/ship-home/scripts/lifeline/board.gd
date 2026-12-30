# SPDX-License-Identifier: GPL-3.0-or-later
extends "service.gd"
## Share the rod's field card, pointer ownership, Back action and hint strip.
const Notes = preload("notes.gd")
const Activity = preload("../activity_controls.gd")
const Guide = preload("../conversations/field_guide.gd")
var _jobs: Array[String] = []
var _index := 0
var _mouse := Input.MOUSE_MODE_CAPTURED
var _notice := ""
var _problem := ""
var _tilt := 0


func modal() -> bool:
	return not _jobs.is_empty()


func available() -> bool:
	return not _stamp.is_empty()


func _open(rod) -> void:
	var h = rod.home
	if not present(h):
		leave(h)
		rod.refresh()
		return
	var p = h.store.pilot
	var marks: Dictionary = p.world.record.marks
	var local := Routes.open_at(p.career, marks, berth)
	for key: String in local:
		_jobs.append(Routes.job(key))
	for id: String in Routes.CASES:
		if id not in _jobs:
			_jobs.append(id)
	_index = 0
	_tilt = 0
	_mouse = Input.mouse_mode
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	rod.panel.abort_contacts()
	rod.gauge.hide()
	draw(rod)


func _dismiss(rod) -> void:
	if modal():
		Input.mouse_mode = _mouse
		_jobs.clear()
		rod.panel.abort_contacts()
	_problem = ""


func close(rod) -> void:
	_dismiss(rod)
	leave(rod.home)
	_notice = ""


func _back(rod) -> void:
	var scanning := station != null
	cancel(rod.home)
	_problem = ""
	if scanning:
		draw(rod)
	else:
		_dismiss(rod)
		rod.refresh()


func _browse(rod, move: int) -> void:
	var h = rod.home
	if move == 0 and begin(h, _jobs[_index]):
		_notice = ""
		if not station:
			_dismiss(rod)
			rod.phase = rod.Phase.READY
			rod.outcome = ""
			rod.refresh()
			return
	else:
		_index = posmod(_index + (move if move else 1), _jobs.size())
	draw(rod)


func _measure(rod, index: int) -> void:
	_problem = ""
	if station.lane != index:
		station.select(index)
	elif station.can_submit():
		if not Routes.correct(step, station.readings, index):
			_problem = Notes.t("Compare all three readings. Try another float.")
		else:
			var result := finish(rod.home)
			if not result.is_empty():
				_notice = Notes.report(result)
				_dismiss(rod)
				rod.phase = rod.Phase.READY
				rod.outcome = ""
				rod.refresh()
				return
			_problem = Notes.t("Could not save. Try again.")
	draw(rod)


func _shortcut(event: InputEvent) -> bool:
	return event.is_action_pressed("pick_item") or (Activity.key(event) == KEY_X and event.pressed and not event.echo)


func _move(event: InputEvent) -> int:
	if not event is InputEventJoypadMotion:
		return Activity.step(event)
	if event.axis != JOY_AXIS_LEFT_X:
		return 0
	if absf(event.axis_value) < 0.30:
		_tilt = 0
	if absf(event.axis_value) < 0.65 or _tilt != 0:
		return 0
	_tilt = 1 if event.axis_value > 0 else -1
	return _tilt


func handle(rod, event: InputEvent) -> bool:
	if not available():
		return false
	var panel = rod.panel
	if not modal():
		# A cast anywhere else, including a captured left click, stays a cast.
		if Guide.pointer(event):
			var hit: int = panel.hit(event.position)
			if (event is InputEventMouse and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED) \
					or (hit != 0 and panel.pressed == Guide.NONE):
				return false
			if panel.tap(event, hit) != 0:
				return true
		elif not _shortcut(event):
			return false
		_notice = ""
		if step != "":
			cancel(rod.home)
			rod.refresh()
		else:
			_open(rod)
		return true
	if not present(rod.home):
		close(rod)
		rod.refresh()
		return true
	if event.is_action_pressed("cancel_ship"):
		_back(rod)
		return true
	var pick := -1
	if Guide.pointer(event):
		pick = panel.tap(event, panel.hit(event.position))
		if pick == Guide.LEAVE:
			_back(rod)
			return true
	else:
		var move := _move(event)
		if move != 0:
			pick = posmod(station.lane + move, 3) if station else 1 + move
		elif not event is InputEventJoypadMotion and Activity.primary(event):
			pick = station.lane if station else 1
	if pick in range(3):
		panel.abort_contacts()
		if station:
			_measure(rod, pick)
		else:
			_browse(rod, pick - 1)
	return true


func tick(rod, dt: float) -> void:
	if rod.home.paused or rod.home.suspended_for_focus:
		return
	if not present(rod.home):
		close(rod)
		rod.refresh()
		return
	if station:
		station.advance(dt)
		draw(rod)


func draw(rod) -> void:
	var title := Notes.t(Notes.TITLES[_jobs[_index]])
	var back := Notes.t("Back")
	var p = rod.home.store.pilot
	if not station:
		var marks: Dictionary = p.world.record.marks
		var id := _jobs[_index]
		var local: bool = Routes.current(marks, id) in Routes.open_at(p.career, marks, berth)
		var action := Notes.t("Start") if local else Notes.t("Next")
		rod.panel.present(title, Notes.describe(p.career, marks, id), "%d/%d" % [_index + 1, _jobs.size()],
				false, ["‹", action, "›"], 1, -1, back)
		return
	var items := []
	for value: int in station.readings:
		items.append(str(value) if value else "?")
	var detail := Notes.t("Hold the ring at each of the three floats until a number appears.")
	if station.can_submit():
		detail = Notes.t("Confirm the selected reading.")
	if _problem != "":
		detail = _problem
	rod.panel.present(title, Notes.task(step) + "\n" + detail, "%d/3" % (3 - items.count("?")),
			_problem != "", items, station.lane, -1, back)


func button() -> String:
	return Notes.t("Shore work") if step == "" else Notes.t("Stop tracking")


func windup() -> void:
	_notice = ""
	_splash = {}


func note(rod) -> String:
	if step == "":
		return _notice if rod.phase == rod.Phase.READY else ""
	if rod.phase == rod.Phase.LANDED:
		if matches(rod):
			return Notes.t("That’s the one. Release it alive to log the catch.")
		return Notes.t("This cast missed the survey area. Try again.")
	return Notes.task(step)


func hints() -> Array:
	return [["activity_select", Notes.t("Move")], ["activity_use", Notes.t("Confirm")],
			["cancel_ship", Notes.t("Back")]]


# A normal release is free. Only an armed, matching cast has a step to save.
func release(rod) -> bool:
	if not matches(rod):
		return true
	var result := finish(rod.home)
	if result.is_empty():
		rod.outcome = Notes.t("Could not save. Try again.")
		return false
	_notice = Notes.report(result)
	return true
