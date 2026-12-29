# SPDX-License-Identifier: GPL-3.0-or-later
extends Control
## On-foot book. The desk owns pause, remapping, pointer, identity and writes.
## The only way to move the red marker is an acknowledgement from the desk.
const Reading = preload("reading.gd")
const W = Reading.W
const Sheet = preload("spread.gd")
const P = Sheet.P
const Pointer = preload("../menu_pointer.gd")
const PassBook = preload("../pilot_card/folio.gd")

signal close_requested()
signal route_requested(action: String, id: String, point: Vector3)
signal inspected(kind: String, detail: Dictionary)
const WorksCounter = preload("../harbour_works/counter.gd")
signal works_requested(order: Dictionary)
var _works := WorksCounter.new()

var _book: Reading
var _sheet := Sheet.new()
var _sky := Sheet.SkyChart.new()
var _island := Sheet.Island.new()
var _window := Control.new()
var _card := W.Card.new()
var _prompts
var _page := "island"
var _rows := []
var _index := 0
var _first := 0
var _tabs := {}
var _history: Array[Dictionary] = []
var _on_tab := false
var _whole := false
var _marker := ""
var _notice := ""
var _expanded := false
var _version := 0
var _report := false
var _targets := {}
var _hot := ""
var _press := ""
var _finger := -1
var _device := 0
var _start := Vector2.ZERO
var _drag := false
var _aim := false
var _pad := false
var _yard_check := 0


func _init() -> void:
	set_process(false)
	size = P.CANVAS
	focus_mode = FOCUS_NONE
	mouse_filter = MOUSE_FILTER_IGNORE
	_window.mouse_filter = MOUSE_FILTER_IGNORE
	_window.clip_contents = true
	_window.position = Sheet.MAP.position
	_window.size = Sheet.MAP.size
	_island.size = _window.size
	_window.hide()
	_window.add_child(_island)
	add_child(_window)
	visibility_changed.connect(_visibility)


func _visibility() -> void:
	_cancel()
	set_process(is_visible_in_tree() and _page == "tour")
	if not is_visible_in_tree():
		_invalidate()
	queue_redraw()


func _process(_delta: float) -> void:
	# The dispatch connection can go away without a final reply.
	var now := Time.get_ticks_msec()
	if not _book or _page != "tour" or not is_visible_in_tree() or now < _yard_check:
		return
	_yard_check = now + 250
	if not _book.current():
		clear_profile()
		close_requested.emit()
		return
	# Only the selected yard readings need a live manifest. The rest of
	# the chart can still consume a reply already in flight.
	if not _rows.is_empty():
		var row: Dictionary = _rows[_index]
		if row.kind == "build" or (row.kind == "tour" and row.key in ["yard", "forge"]):
			_book.board.refresh(_book.pilot)
	if _book.update_yard(_rows):
		# The open sheet is a view of the same receipt. A late reply or
		# disconnect may change its length, never the page or input focus.
		if _expanded and _rows[_index].kind == "build":
			_card.arrange(_rows[_index].body)
			_arrange()
		else:
			queue_redraw()


func fit(area: Vector2) -> void:
	_cancel()
	scale = Vector2.ONE * maxf(0.001, minf(area.x / size.x, area.y / size.y))
	position = (area - size * scale) * 0.5
	queue_redraw()


func set_prompts(prompts) -> void:
	if is_instance_valid(_prompts) and _prompts.has_signal("device_changed") and _prompts.device_changed.is_connected(queue_redraw):
		_prompts.device_changed.disconnect(queue_redraw)
	_prompts = prompts
	if is_instance_valid(_prompts) and _prompts.has_signal("device_changed"):
		_prompts.device_changed.connect(queue_redraw)
	queue_redraw()


func _invalidate() -> void:
	_works.cancel()
	_version += 1
	_report = false


func clear_profile() -> void:
	set_process(false)
	if _book:
		_book.board.release()
	_cancel()
	_invalidate()
	_window.hide()
	_island.release_book()
	_sky.clear()
	_card = W.Card.new()
	_sheet = Sheet.new()
	_book = null
	_rows = []
	_tabs.clear()
	_history.clear()
	_targets.clear()
	_index = 0
	_first = 0
	_page = "island"
	_on_tab = false
	_expanded = false
	_whole = false
	_marker = ""
	_notice = ""
	queue_redraw()


func bind_pilot(h, page: String = "", focus: String = "", marked: String = "", lamp: Vector3 = Vector3.INF) -> bool:
	var fresh := Reading.new()
	if not fresh.read(h, lamp) or (page != "" and page not in W.TABS):
		clear_profile()
		return false
	if _book != null and (_book.pilot != fresh.pilot or _book.actor != fresh.actor):
		clear_profile()
	if _book:
		fresh.board = _book.board
	fresh.board.listen(h)
	_remember()
	_book = fresh
	_history.clear()
	_marker = marked
	_island.bind(_book)
	if not _open(_page if page == "" else page, focus):
		clear_profile()
		return false
	return true


func set_marker(id: String) -> void:
	if _book == null or not _book.current() or (not id.is_empty() and not _book.points.has(id)):
		return
	_marker = id
	_notice = ""
	_arrange()


func _check_marker() -> void:
	if _marker.is_empty():
		return
	if _book.points.has(_marker):
		if _page != "island":
			return
		for row: Dictionary in _rows:
			if row.key == _marker and _book.route_valid(row):
				return
	# Never emit a chart command or award Clear for an expired point.
	var expired := _marker
	_marker = ""
	if _book.current() and _book.field_marker() == expired:
		_book.home.get_ref().day.unavailable_stop(expired)
		var replacement := _book.field_marker()
		if replacement != expired and _book.points.has(replacement):
			_marker = replacement


func _remember() -> void:
	if not _rows.is_empty():
		_tabs[_page] = {"key":_rows[_index].key, "offset":_index - _first}


func _open(page: String, focus := "", detail := false, scroll := 0) -> bool:
	if not _book.refresh():
		return false
	var entries := _book.rows(page)
	if page == "tour":
		WorksCounter.insert(_book.home.get_ref(), entries)
	if entries.is_empty():
		return false
	_cancel()
	_invalidate()
	_page = page
	set_process(is_visible_in_tree() and _page == "tour")
	_expanded = false
	_on_tab = false
	_notice = ""
	_rows = entries
	_check_marker()
	var mark: Dictionary = _tabs.get(page, {})
	if focus.is_empty():
		focus = mark.get("key", "")
	if focus.is_empty():
		match page:
			"island": focus = _marker if not _marker.is_empty() else _book.suggested()
			"atlas": focus = str(Reading.Board.interchange())
			"work": focus = "offer"
	_index = 0
	for i: int in _rows.size():
		if _rows[i].key == focus or (focus == "offer" and _rows[i].kind in ["offer", "empty"]):
			_index = i
			break
	var offset := int(mark.get("offset", 0)) if _rows[_index].key == mark.get("key") else 0
	_first = clampi(_index - offset, 0, maxi(0, _rows.size() - Sheet.VISIBLE))
	if _page == "atlas":
		_sky.prepare(_rows, _book.catalog)
	if detail and _rows[_index].key == focus and _rows[_index].get("kind") in ["port", "offer", "ferry", "build"]:
		_read_detail(false)
		_card.scroll(scroll)
	_arrange()
	return true


func _fail() -> void:
	if not _book.current():
		clear_profile()
		close_requested.emit()
		return
	_notice = W.t("Directory unavailable")
	queue_redraw()


func _turn(i: int, strip := false) -> void:
	_remember()
	if not _open(W.TABS[posmod(i, W.TABS.size())]):
		_fail()
		return
	_history.clear()
	_on_tab = strip


func _link(page: String, focus: String) -> void:
	_remember()
	var parent := {"page":_page, "key":_rows[_index].key, "detail":_expanded, "scroll":_card.first}
	if not _open(page, focus):
		_fail()
		return
	_history.append(parent)


func _back() -> void:
	if _works.cancel():
		_cancel()
		_notice = ""
		_arrange()
		return
	_cancel()
	_invalidate()
	if _expanded:
		_expanded = false
		_notice = ""
		_arrange()
	elif not _history.is_empty():
		_remember()
		var parent: Dictionary = _history.pop_back()
		if not _open(parent.page, parent.key, parent.detail, parent.scroll):
			_fail()
	else:
		close_requested.emit()


func _disabled() -> bool:
	var row: Dictionary = _rows[_index]
	if row.get("kind") == "works":
		return row.disabled
	return not _book.points.has(row.key) if _page == "island" else row.kind == "empty"


func _arrange() -> void:
	_window.visible = _page == "island"
	if _window.visible:
		_island.present(_index, _marker, _whole)
	elif _page == "atlas" and not _expanded:
		_sky.select(_index)
	_targets = Sheet.targets(_page, _first, _rows.size(), _expanded, _card, _island, _sky, _disabled())
	queue_redraw()


func _choose(i: int) -> void:
	_works.cancel()
	_on_tab = false
	_notice = ""
	_index = clampi(i, 0, _rows.size() - 1)
	_first = clampi(_first, maxi(0, _index - Sheet.VISIBLE + 1), _index)
	_arrange()


func _scroll(by: int) -> void:
	_on_tab = false
	if _expanded:
		_card.scroll(by)
		_arrange()
		return
	var first := clampi(_first + by, 0, maxi(0, _rows.size() - Sheet.VISIBLE))
	var step := by if first == _first else first - _first
	_first = first
	_choose(_index + step)


func _route(row: Dictionary) -> void:
	if not _book.route_valid(row):
		_notice = W.t("Check this route again")
		queue_redraw()
		return
	var op := _book.action(row.key, _marker)
	var expected: String = "" if op == "clear" else row.key
	var version := _version
	route_requested.emit(op, row.key, row.point)
	if version == _version and _marker != expected:
		_notice = W.t("Marker unchanged")
		queue_redraw()


func works_reply(reply: Dictionary) -> void:
	if not _book:
		return
	if not _book.current() or not _open("tour",reply.focus):
		_fail()
		return
	_notice = reply.message
	queue_redraw()


func _changed() -> void:
	_remember()
	if not _open(_page):
		_fail()
		return
	_notice = W.t("Details changed. Check again.")
	queue_redraw()


func _read_detail(report: bool) -> void:
	var row: Dictionary = _rows[_index]
	var body: Array[Dictionary] = _book.port_body(row) if row.kind == "port" else row.body
	_card.first = 0
	_card.arrange(body)
	_expanded = true
	_notice = ""
	_invalidate()
	_report = report


# Only an explicitly opened, drawn entry can leave the book. Returning to a
# previous detail or closing before the next draw never supplies evidence.
func _inspected(version: int) -> void:
	if version != _version or not _expanded or not is_visible_in_tree() or _book == null:
		return
	var row: Dictionary = _rows[_index]
	if not _book.matches(_page, row):
		_changed()
		return
	var prior := _book.field_marker()
	inspected.emit(row.kind, row.packet.duplicate(true))
	# A completed visit can also retire the matching field marker.
	if version == _version and _book != null and _book.current() and prior == _marker and not prior.is_empty():
		set_marker(_book.field_marker())


func _activate() -> void:
	if _on_tab:
		_on_tab = false
		queue_redraw()
		return
	if _disabled():
		return
	var row: Dictionary = _rows[_index]
	if row.get("kind") == "works":
		if _works.accept(row):
			works_requested.emit(row.order.duplicate(true))
		else:
			_notice = WorksCounter.review_text()
			queue_redraw()
		return
	match _page:
		"island": _route(row)
		"tour":
			if row.kind == "build" and not _expanded:
				_read_detail(false)
				_arrange()
			else:
				_link(row.page, row.focus)
		_:
			if not _book.matches(_page, row):
				_changed()
			elif not _expanded:
				_read_detail(true)
				_arrange()
			elif row.kind == "offer":
				_link("atlas", str(row.packet.source))
			else:
				_link("island", "alder" if _to_pier(row) else "deck")


static func _to_pier(row: Dictionary) -> bool:
	return row.kind == "ferry" or row.kind == "port" and row.packet.contact == Reading.Board.interchange()


func _verb() -> String:
	var row: Dictionary = _rows[_index]
	if row.get("kind") == "works":
		return _works.verb(row)
	if _disabled():
		return W.t("Unavailable")
	if row.get("kind") == "build":
		return W.t("Show on map" if _expanded else "Read build record")
	if _expanded:
		if row.kind == "offer":
			return W.t("Issuing port")
		return W.t("Find the pier") if _to_pier(row) else W.t("Find the gangway")
	match _page:
		"island":
			match _book.action(row.key, _marker):
				"clear": return W.t("Remove marker")
				"repin": return W.t("Restore route")
				_: return W.t("Set marker")
		"tour":
			match row.page:
				"work": return W.t("Read the timetable") if row.focus == "alder" else W.t("Browse jobs")
				"atlas": return W.t("Find a port")
				_: return W.t("Show on map")
	return W.t("Read conditions") if row.kind == "offer" else W.book("Open")


func input_surface() -> String:
	return _page + ("/adjust" if _works.pending() else "") + ("/detail" if _expanded else "") + ("/tabs" if _on_tab else "")


func _navigate(command: String) -> void:
	_cancel()
	match command:
		"back": _back()
		"enter": _activate()
		"zoom":
			_whole = not _whole
			_arrange()
		"left", "right": _turn(W.TABS.find(_page) + (-1 if command == "left" else 1), _on_tab)
		"up", "down":
			if _on_tab:
				_on_tab = false
			elif _expanded:
				_scroll(-1 if command == "up" else 1)
			elif _index == 0 and command == "up":
				_on_tab = true
			else:
				_choose(_index + (-1 if command == "up" else 1))
		"previous", "next": _scroll(-Sheet.VISIBLE if command == "previous" else Sheet.VISIBLE)
		"first", "last":
			if _expanded:
				_scroll(-_card.limit if command == "first" else _card.limit)
			else:
				_choose(0 if command == "first" else _rows.size() - 1)
	queue_redraw()


func handle_event(e: InputEvent) -> bool:
	if _book == null or not is_visible_in_tree():
		return false
	if not _book.current():
		clear_profile()
		close_requested.emit()
		return true
	if e is InputEventMouse or e is InputEventScreenTouch or e is InputEventScreenDrag:
		return _pointer(e)
	var command := PassBook._command(e)
	if _page == "island":
		if e is InputEventJoypadButton and e.button_index == JOY_BUTTON_X:
			command = "zoom"
		elif e is InputEventKey and not (e.alt_pressed or e.ctrl_pressed or e.meta_pressed):
			if (e.keycode if e.keycode else e.physical_keycode) == KEY_V:
				command = "zoom"
	if command.is_empty():
		return false
	if e.is_pressed() and not (e.is_echo() and command in ["back","enter","left","right","zoom"]):
		_pad = e is InputEventJoypadButton
		_navigate(command)
	return true


func _cancel() -> void:
	_finger = -1
	_press = ""
	_hot = ""
	_drag = false
	_aim = false


func _hit(point: Vector2) -> String:
	for key: String in _targets:
		if _targets[key].has_point(point):
			return key
	return ""


func _click(key: String) -> void:
	var number := key.get_slice("/", 1).to_int() if key.contains("/") else -1
	match key.get_slice("/", 0):
		"tab": _turn(number)
		"row", "pin", "tag", "port": _choose(number)
		"star", "region": _choose(_sky.charts[number])
		"action":
			_on_tab = false
			_navigate("enter")
		"previous", "next", "zoom", "back": _navigate(key)


func _pointer(e: InputEvent) -> bool:
	var touch: bool = e is InputEventScreenTouch or e is InputEventScreenDrag
	if e.device == InputEvent.DEVICE_ID_EMULATION or touch and e.index < 0:
		return true
	var finger: int = e.index if touch else -2
	if _finger != -1 and (finger != _finger or e.device != _device):
		return true
	var point: Vector2 = get_global_transform_with_canvas().affine_inverse() * e.position
	if not point.is_finite():
		_cancel()
		queue_redraw()
		return true
	var key := _hit(point)
	var cursor: bool = not touch and e.device == Pointer.DEVICE
	if _hot != key or cursor != _aim:
		_aim = cursor
		_hot = key
		if _aim and _finger == -1 and key.begins_with("row/"):
			_choose(key.get_slice("/", 1).to_int())
		queue_redraw()
	_pad = cursor
	if e is InputEventMouseMotion or e is InputEventScreenDrag:
		if _finger != finger:
			return true
		var delta := point - _start
		if delta.length() > 13.0:
			_drag = true
		var area := P.SHELF if _expanded or not Sheet.compact(_page) else P.INSPECTOR
		if _drag and area.has_point(_start) and absf(delta.y) > absf(delta.x):
			var height := 35.0 if _expanded else 55.0
			var steps := int(delta.y / height)
			if steps != 0:
				_scroll(-steps)
				_start.y += steps * height
		return true
	if e is InputEventMouseButton and e.button_index != MOUSE_BUTTON_LEFT:
		if e.pressed and not e.canceled and _finger == -1:
			match e.button_index:
				MOUSE_BUTTON_RIGHT: _navigate("back")
				MOUSE_BUTTON_WHEEL_DOWN, MOUSE_BUTTON_WHEEL_UP:
					_scroll(1 if e.button_index == MOUSE_BUTTON_WHEEL_DOWN else -1)
					_hot = _hit(point)
				_: return false
		return true
	if e.pressed and not e.canceled:
		if _finger != -1 or key == "action" and (e.double_tap if touch else e.double_click):
			return true
		_finger = finger
		_device = e.device
		_press = key
		_start = point
		_drag = false
		queue_redraw()
	elif _finger == finger:
		var ok: bool = not _drag and not e.canceled and not key.is_empty() and _press == key \
				and _start.distance_to(point) <= 13.0
		_finger = -1
		_drag = false
		_press = ""
		if touch:
			_hot = ""
		if ok:
			_click(key)
		queue_redraw()
	return true


func _focus() -> String:
	if _aim:
		return _hot
	if _on_tab:
		return "tab/" + str(W.TABS.find(_page))
	return "action" if _expanded else "row/" + str(_index)


func _zoom_text() -> String:
	return W.t("Closer") if _whole else W.t("Whole island")


func _hints() -> Array:
	var prompts := is_instance_valid(_prompts)
	var pad: bool = _prompts.legend_pad() if prompts else _pad
	var accept := "Enter"
	var cancel := "Esc"
	var pair := "[ ]"
	var zoom := "V"
	if pad:
		accept = _prompts.menu_key(true) if prompts else "A"
		cancel = _prompts.menu_key(false) if prompts else "B"
		pair = _prompts.glyph("tab_pair") if prompts and _prompts.gamepad else "LB  RB"
		if prompts and not _prompts.gamepad:
			pair = _prompts.button_name(JOY_BUTTON_LEFT_SHOULDER) + "  " + _prompts.button_name(JOY_BUTTON_RIGHT_SHOULDER)
		zoom = _prompts.button_name(JOY_BUTTON_X) if prompts else "X"
	var verb := W.book("Click") if _aim else W.book("Open") if _on_tab else _verb()
	var hints := [[accept,verb,pad]]
	if not _expanded or _card.limit > 0:
		hints.append(["↕", W.t("Scroll") if _expanded else W.book("Choose"), false])
	if _page == "island":
		hints.append([zoom, _zoom_text(), pad])
	hints.append([pair, W.book("Tabs"), false])
	hints.append([cancel, W.book("Back"), pad])
	return hints


func layout() -> Dictionary:
	if _book == null or _rows.is_empty():
		return {}
	return {"page":_page, "index":_index, "first":_first, "key":_rows[_index].key, "tab":W.TABS.find(_page),
		"kind":_rows[_index].get("kind", "stop"), "count":_rows.size(), "expanded":_expanded, "whole":_whole,
		"marker":_marker, "notice":_notice, "disabled":_disabled(), "pressed":_press, "hot":_hot,
		"focus":_focus(), "hints":_hints(), "targets":_targets.duplicate(), "verb":_verb(), "zoom_text":_zoom_text(),
		"scroll":_card.first, "limit":_card.limit if _expanded else 0}


func _draw() -> void:
	if not _book or _rows.is_empty():
		return
	var state := layout()
	if _window.visible:
		_island.focus_on(state.focus, _hot)
	_sheet.paint(self, state, _rows, _card, _sky)
	_works.drawn(_rows[_index])
	if _report:
		_report = false
		_inspected.call_deferred(_version)
