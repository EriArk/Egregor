# SPDX-License-Identifier: GPL-3.0-or-later
extends Control
## The controller that opened this book owns remapping, cursor and persistence.
## All pointer events use viewport coordinates. Never subscribe to global input.
const Entries = preload("entries.gd")
const Sheet = preload("spread.gd")
const Paper = preload("../world_paper.gd")
const Pointer = preload("../menu_pointer.gd")
const Course = preload("../academy_day/course.gd")
const Career = preload("../registry/career.gd")
const KeelBook = preload("../keel_book/fund.gd")

signal route_requested(place: String, revision: int)
signal title_requested(id: String, revision: int)
signal show_requested(projection: Dictionary, revision: int)
signal present_requested(projection: Dictionary, revision: int)
signal group_requested(projection: Dictionary, revision: int)
signal close_requested()

var _book: Entries
var _portrait: Texture2D
var _prompts
var _sheet := Sheet.new()
# A private overlay owned by the issuing visit, never part of Entries
# (which can project selected fields to nearby pilots).
var _receipt := {}
var _tab := 0
var _page := "card"
var _rows := []
var _index := 0
var _first := 0
var _marks := {}
var _parents: Array[String] = []
var _on_tab := false
var _hot := ""
var _aim := false
var _pad := false
var _pending := false
var _present_mode := ""
var _press := ""
var _finger := -1
var _pointer_device := 0
var _origin := Vector2.ZERO
var _drag := false
var _targets := {}


func _init() -> void:
	size = Paper.CANVAS
	mouse_filter = MOUSE_FILTER_IGNORE
	focus_mode = FOCUS_NONE
	visibility_changed.connect(_visibility)


func _visibility() -> void:
	_cancel_pointer()
	if not is_visible_in_tree() and _page == "share":
		_back()
	queue_redraw()


func set_prompts(prompts) -> void:
	if is_instance_valid(_prompts) and _prompts.has_signal("device_changed") and _prompts.device_changed.is_connected(queue_redraw):
		_prompts.device_changed.disconnect(queue_redraw)
	_prompts = prompts
	if is_instance_valid(_prompts) and _prompts.has_signal("device_changed"):
		_prompts.device_changed.connect(queue_redraw)
	queue_redraw()


func fit(area: Vector2) -> void:
	_cancel_pointer()
	var factor := minf(area.x / Paper.CANVAS.x, area.y / Paper.CANVAS.y)
	scale = Vector2.ONE * maxf(factor, 0.001)
	position = (area - size * scale) * 0.5
	queue_redraw()


func clear_profile() -> void:
	_cancel_pointer()
	_present_mode = ""
	_book = null
	_receipt = {}
	_portrait = null
	_tab = 0
	_page = "card"
	_index = 0
	_first = 0
	_on_tab = false
	_pending = false
	_rows = []
	_targets.clear()
	_marks.clear()
	_parents.clear()
	queue_redraw()


func bind_models(course: Course, career: Career, keel: KeelBook, identity: Dictionary,
		portrait: Texture2D = null, at_idra := false, audience := 0) -> bool:
	_present_mode = ""
	# Require an explicit clear before accepting another owner. A delayed
	# callback can never silently replace the open pilot or roll it back.
	if _book != null:
		if not identity.get("owner") is String or KeelBook.Rules.uuid(identity.owner) != _book.owner:
			return false
		if not identity.get("revision") is int or identity.revision < _book.revision:
			return false
	var next := Entries.new()
	if not next.read(course, career, keel, identity):
		clear_profile()
		return false
	_remember()
	if _page == "share":
		_page = _parents.pop_back() if not _parents.is_empty() else "card"
	next.at_idra = at_idra
	next.audience = 0 if at_idra else clampi(audience, 0, 3)
	_book = next
	_portrait = portrait
	_pending = false
	_restore()
	return true


# A synchronous handoff, consumed at most once. Even a later call with
# an identical revision and the same officer cannot reuse this choice.
func take_presentation(revision: int, to_group := false) -> Dictionary:
	var mode := _present_mode
	_present_mode = ""
	if mode.is_empty() or not _book or _book.at_idra == to_group or (to_group and _book.audience == 0) \
			or _book.revision != revision or not _book.current():
		return {}
	return _book.projection(mode)


func show_failed(message: String) -> void:
	# Consent has already been consumed. Show the reason on the returned
	# face, above the same button, even when START covers the ship HUD.
	if _page == "card" and _rows.size() == 3 and _rows[2].key == "share":
		_rows[2].sub = message
		queue_redraw()


func _remember() -> void:
	if _rows.is_empty() or _page == "share":
		return
	_marks[_page] = {"key": _rows[_index].key, "offset": _index - _first}


func _restore() -> void:
	_cancel_pointer()
	_rows = _book.rows(_page)
	if _rows.is_empty():
		_parents.clear()
		_tab = 0
		_page = "card"
		_rows = _book.rows(_page)
	_index = 0
	_on_tab = false
	var mark: Dictionary = _marks.get(_page, {})
	if not mark.is_empty():
		for i: int in _rows.size():
			if _rows[i].key == mark.key:
				_index = i
				break
	_first = clampi(_index - int(mark.get("offset", 0)), 0, maxi(0, _rows.size() - Sheet.VISIBLE))
	_arrange()


func _arrange() -> void:
	_targets = Sheet.targets(_page, _rows.size(), _first)
	queue_redraw()


func _choose(index: int) -> void:
	_on_tab = false
	_index = clampi(index, 0, _rows.size() - 1)
	var offset := clampi(_first, maxi(0, _index - Sheet.VISIBLE + 1), _index)
	if offset != _first:
		_first = offset
		_arrange()
	else:
		queue_redraw()


func _scroll(amount: int) -> void:
	_on_tab = false
	var first := clampi(_first + amount, 0, maxi(0, _rows.size() - Sheet.VISIBLE))
	if first == _first:
		_choose(_index + amount)
		return
	_index = clampi(_index + first - _first, first, mini(_rows.size(), first + Sheet.VISIBLE) - 1)
	_first = first
	_arrange()


func _turn(tab: int, stay_in_strip := false) -> void:
	_remember()
	_parents.clear()
	_tab = posmod(tab, Entries.TABS.size())
	_page = Entries.TABS[_tab]
	_restore()
	_on_tab = stay_in_strip


func _open(page: String) -> void:
	_remember()
	_parents.append(_page)
	_page = page
	var at := Entries.TABS.find(page)
	if at >= 0:
		_tab = at
	elif _book.records.has(page):
		_tab = Entries.TABS.find("careers")
	_restore()


func _back() -> void:
	if _parents.is_empty():
		_cancel_pointer()
		close_requested.emit()
		return
	_remember()
	_page = _parents.pop_back()
	_tab = Entries.TABS.find(_page)
	if _tab < 0:
		_tab = Entries.TABS.find("careers") if _book.records.has(_page) else Entries.TABS.find("permits")
	_restore()


func _activate() -> void:
	if _on_tab:
		_turn(_tab)
		return
	var item: Dictionary = _rows[_index]
	match item.action:
		"back":
			_back()
		"page":
			_open(item.value)
		_:
			if not _book.current():
				clear_profile()
				close_requested.emit()
				return
			var revision := _book.revision
			match item.action:
				"route":
					route_requested.emit(item.value, revision)
				"title":
					if not _pending and _book.can_wear(item.value):
						_pending = true
						queue_redraw()
						title_requested.emit(item.value, revision)
				"show", "present":
					var projection := _book.projection(item.value)
					if not projection.is_empty():
						_back()
						if item.action == "present" and _book.audience > 0 and not _book.at_idra:
							_present_mode = item.value
							group_requested.emit(projection, revision)
							_present_mode = ""
						elif _book.at_idra:
							_present_mode = item.value
							present_requested.emit(projection, revision)
							_present_mode = ""
						else:
							show_requested.emit(projection, revision)


func _navigate(command: String) -> void:
	_cancel_pointer()
	match command:
		"back": _back()
		"enter": _activate()
		"left", "right": _turn(_tab + (-1 if command == "left" else 1), _on_tab)
		"up", "down":
			if _on_tab:
				_on_tab = false
				queue_redraw()
			elif _index == 0 and command == "up" and _parents.is_empty():
				_on_tab = true
				queue_redraw()
			else:
				_choose(_index + (-1 if command == "up" else 1))
		"previous", "next": _scroll(-Sheet.VISIBLE if command == "previous" else Sheet.VISIBLE)
		"first": _choose(0)
		"last": _choose(_rows.size() - 1)


static func _command(event: InputEvent) -> String:
	if event is InputEventKey:
		if event.alt_pressed or event.ctrl_pressed or event.meta_pressed:
			return ""
		var code: int = event.keycode if event.keycode else event.physical_keycode
		match code:
			KEY_ENTER, KEY_KP_ENTER, KEY_SPACE: return "enter"
			KEY_ESCAPE, KEY_BACKSPACE, KEY_B: return "back"
			KEY_TAB: return "left" if event.shift_pressed else "right"
			KEY_LEFT, KEY_A, KEY_BRACKETLEFT: return "left"
			KEY_RIGHT, KEY_D, KEY_BRACKETRIGHT: return "right"
			KEY_UP, KEY_W: return "up"
			KEY_DOWN, KEY_S: return "down"
			KEY_PAGEUP: return "previous"
			KEY_PAGEDOWN: return "next"
			KEY_HOME: return "first"
			KEY_END: return "last"
	if event is InputEventJoypadButton:
		# Logical face buttons AFTER MenuPad._send, including its family swap.
		match event.button_index:
			JOY_BUTTON_B: return "enter"
			JOY_BUTTON_A: return "back"
			JOY_BUTTON_DPAD_LEFT, JOY_BUTTON_LEFT_SHOULDER: return "left"
			JOY_BUTTON_DPAD_RIGHT, JOY_BUTTON_RIGHT_SHOULDER: return "right"
			JOY_BUTTON_DPAD_UP: return "up"
			JOY_BUTTON_DPAD_DOWN: return "down"
	if event is InputEventAction:
		match String(event.action):
			"ui_accept", "confirm_place": return "enter"
			"ui_cancel", "cancel_ship": return "back"
			"ui_up": return "up"
			"ui_down": return "down"
			"ui_left", "previous_item": return "left"
			"ui_right", "next_item": return "right"
	return ""


func handle_event(event: InputEvent) -> bool:
	if _book == null or not visible or (is_inside_tree() and not is_visible_in_tree()):
		return false
	if event is InputEventMouse or event is InputEventScreenTouch or event is InputEventScreenDrag:
		return _pointer(event)
	var command := _command(event)
	if command.is_empty():
		return false
	if event.is_pressed() and not (event.is_echo() and command in ["back", "enter", "left", "right"]):
		_pad = event is InputEventJoypadButton
		_navigate(command)
		queue_redraw()
	return true


func _cancel_pointer() -> void:
	_hot = ""
	_aim = false
	_press = ""
	_finger = -1
	_drag = false


func _hit(at: Vector2) -> String:
	for target: String in _targets:
		if _targets[target].has_point(at):
			return target
	return ""


func _click(target: String) -> void:
	if target.begins_with("tab/"):
		_turn(target.get_slice("/", 1).to_int())
	elif target.begins_with("row/"):
		var index := target.get_slice("/", 1).to_int()
		_choose(index)
		# A single tap opens a page. Actions in the inspector require their
		# own target: touching a row to read it never sets a title or shares it.
		if _page == "card" or _rows[index].action == "page":
			_activate()
	elif target == "action":
		_on_tab = false
		_activate()
	elif target in ["back", "previous", "next"]:
		_navigate(target)


func _pointer(event: InputEvent) -> bool:
	var touch := event is InputEventScreenTouch or event is InputEventScreenDrag
	if event.device == InputEvent.DEVICE_ID_EMULATION or (touch and event.index < 0):
		return true
	var finger: int = event.index if touch else -2
	if _finger != -1 and (finger != _finger or event.device != _pointer_device):
		return true
	var local: Vector2 = get_global_transform_with_canvas().affine_inverse() * event.position
	if not local.is_finite():
		_cancel_pointer()
		queue_redraw()
		return true
	var target := _hit(local)
	var was_aim := _aim
	_aim = not touch and event.device == Pointer.DEVICE
	if not touch:
		_pad = _aim
	if target != _hot or was_aim != _aim:
		_hot = target
		if _aim and _finger == -1 and target.begins_with("row/") and _page not in ["share", "titles"]:
			_choose(target.get_slice("/", 1).to_int())
		queue_redraw()
	if event is InputEventMouseMotion or event is InputEventScreenDrag:
		if _finger != finger:
			return true
		var delta := local - _origin
		if not _drag and delta.length() > 13.0:
			_drag = true
		if _drag and _page != "card" and Paper.SHELF.has_point(_origin) and absf(delta.y) > absf(delta.x):
			var steps := int(delta.y / 55.0)
			if steps != 0:
				_scroll(-steps)
				_origin.y += steps * 55.0
		return true
	if event is InputEventMouseButton and event.button_index != MOUSE_BUTTON_LEFT:
		if not event.pressed or _finger != -1 or event.canceled:
			return true
		match event.button_index:
			MOUSE_BUTTON_RIGHT: _navigate("back")
			MOUSE_BUTTON_WHEEL_UP, MOUSE_BUTTON_WHEEL_DOWN:
				_scroll(-1 if event.button_index == MOUSE_BUTTON_WHEEL_UP else 1)
				_hot = _hit(local)
			_: return false
		return true
	if event.pressed and not event.canceled:
		if _finger != -1:
			return true
		# The show button and the later consent command share Paper.ACTION.
		# A second click of the opening gesture must not present the pass.
		if target == "action" and (event.double_tap if touch else event.double_click):
			return true
		_finger = finger
		_pointer_device = event.device
		_origin = local
		_press = target
		_drag = false
		queue_redraw()
	elif _finger == finger:
		var accept: bool = not _drag and not event.canceled and _press != "" and target == _press \
			and local.distance_to(_origin) <= 13.0
		_press = ""
		_finger = -1
		_drag = false
		if touch:
			_hot = ""
		if accept:
			_click(target)
		queue_redraw()
	return true


func _focus() -> String:
	var chosen := "tab/" + str(_tab) if _on_tab else "row/" + str(_index)
	return _hot if _aim else chosen


func _hints() -> Array:
	var prompts := is_instance_valid(_prompts)
	var pad: bool = _prompts.legend_pad() if prompts else _pad
	var accept := "Enter"
	var cancel := "Esc"
	var pair := "[ ]"
	if pad:
		accept = _prompts.menu_key(true) if prompts else "A"
		cancel = _prompts.menu_key(false) if prompts else "B"
		pair = _prompts.glyph("tab_pair") if prompts and _prompts.gamepad else "LB  RB"
		if prompts and not _prompts.gamepad:
			pair = _prompts.button_name(JOY_BUTTON_LEFT_SHOULDER) + "  " + _prompts.button_name(JOY_BUTTON_RIGHT_SHOULDER)
	var verb: String = _rows[_index].verb
	if _on_tab:
		verb = Entries.t("Open")
	elif _pending and _rows[_index].action == "title":
		verb = Entries.t("Saving…")
	if _aim:
		verb = Entries.t("Click")
	return [[accept, verb, pad], ["↕", Entries.t("Choose"), false], [pair, Entries.t("Tabs"), false],
		[cancel, Entries.t("Back"), pad]]


# A read-only description of the same rectangles used by drawing and input.
func layout() -> Dictionary:
	if _book == null:
		return {}
	return {"page": _page, "index": _index, "first": _first, "count": _rows.size(),
		"key": _rows[_index].key, "tab": _tab, "focus": _focus(), "hot": _hot,
		"targets": _targets.duplicate(), "hints": _hints(), "revision": _book.revision}


func show_receipt(value: Dictionary) -> void:
	if _receipt != value:
		_receipt = value
		queue_redraw()


func _draw() -> void:
	if _book == null:
		return
	_sheet.paint(self, _book, _portrait, layout(), _rows, _pending, _receipt if _page == "card" else {})
