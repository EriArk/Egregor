# SPDX-License-Identifier: GPL-3.0-or-later
extends Control
## Desk owns the pilot and the transfer. Only a new snapshot moves an item
## between leaves, including when the owner replies inside take_requested.
const Paper = preload("../world_paper.gd")
const Activity = preload("../activity_paper.gd")
const Pointer = preload("../menu_pointer.gd")
const Kit = preload("../kit_folio/folio.gd")
const Sheet = preload("tray_spread.gd")
const L = preload("../game_language.gd")
const REPEAT_MS := 330
const SLOP := 13.0

signal close_requested()
signal take_requested(id: String, revision: int)

var _prompts
var _packet := {}
var _revision := -1
var _surface := 0
var _selected := ""
var _focus := ""
var _bag_index := 0
var _message := ""
var _pending := false
var _closing := false
var _last_take := -REPEAT_MS
var _targets := {}
var _pad := false
var _aim := false
var _hot := ""
var _press := Activity.Press.new()
var _origin := Vector2.ZERO


func _init() -> void:
	size = Paper.CANVAS
	mouse_filter = MOUSE_FILTER_IGNORE
	focus_mode = FOCUS_NONE
	visibility_changed.connect(_cancel_pointer)


func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_FOCUS_OUT:
		_cancel_pointer()


func set_prompts(prompts) -> void:
	if is_instance_valid(_prompts) and _prompts.has_signal("device_changed") \
			and _prompts.device_changed.is_connected(queue_redraw):
		_prompts.device_changed.disconnect(queue_redraw)
	_prompts = prompts
	if is_instance_valid(_prompts) and _prompts.has_signal("device_changed"):
		_prompts.device_changed.connect(queue_redraw)
	queue_redraw()


func fit(area: Vector2) -> void:
	_cancel_pointer()
	scale = Vector2.ONE * maxf(0.001, minf(area.x / size.x, area.y / size.y))
	position = (area - size * scale) * 0.5


func input_surface() -> String:
	return "" if _packet.is_empty() else "tray/" + str(_surface)


func clear_profile() -> void:
	_cancel_pointer()
	_surface += 1
	_packet = {}
	_targets = {}
	_revision = -1
	_selected = ""
	_focus = ""
	_bag_index = 0
	_message = ""
	_pending = false
	_closing = false
	_last_take = -REPEAT_MS
	_pad = false


func bind_items(packet: Dictionary, revision: int, error := "") -> bool:
	if revision < 0 or revision < _revision or not packet.get("items") is Array \
			or not packet.get("bag") is Array or packet.get("outfit") not in Sheet.Intake.SUITS:
		return false
	for field: String in ["name", "room"]:
		if not packet.get(field) is String or packet[field].strip_edges().is_empty():
			return false
	for label in packet.bag:
		if not label is String:
			return false
	# Fixed well order. Unknown or duplicate entries cannot turn into an
	# apparently successful transfer on the inventory page.
	var items := []
	for id: String in Sheet.IDS:
		if id in packet.items:
			items.append(id)
	if items.size() != packet.items.size():
		return false
	var same := not _closing and visible and _selected in items
	if _selected not in items:
		var index: int = _packet.items.find(_selected) if not _packet.is_empty() else 0
		_selected = "" if items.is_empty() else items[clampi(index, 0, items.size() - 1)]
	_packet = {"items": items, "room": packet.room, "name": packet.name,
			"outfit": packet.outfit, "bag": packet.bag.duplicate()}
	_revision = revision
	_bag_index = clampi(_bag_index, 0, maxi(0, _packet.bag.size() - 1))
	_message = error
	_pending = false
	_closing = false
	_arrange()
	if not same or not _targets.has(_focus):
		_focus = _selected if _selected != "" else "back"
	return true


func _arrange() -> void:
	_cancel_pointer()
	_surface += 1
	_targets = Sheet.targets(_packet.items, _packet.bag.size(), _pending)


func _close() -> void:
	if _closing:
		return
	_closing = true
	_cancel_pointer()
	close_requested.emit()


func _take(id: String) -> void:
	if _pending or _closing or _selected not in _packet.items or id not in [_selected, "all"]:
		return
	var now := Time.get_ticks_msec()
	if now - _last_take < REPEAT_MS:
		return
	_last_take = now
	_pending = true
	_message = ""
	_arrange()
	take_requested.emit(id, _revision)


func _choose(key: String) -> void:
	_focus = key
	if key in _packet.items:
		_selected = key
		_message = ""
	queue_redraw()


func _turn_bag(step: int) -> void:
	if _packet.bag.size() > 1:
		_bag_index = posmod(_bag_index + step, _packet.bag.size())
		queue_redraw()


func _activate(key: String, pointer: bool) -> void:
	if not _targets.has(key):
		return
	if key == "back":
		_close()
	elif key in ["previous", "next"]:
		_choose(key)
		_turn_bag(-1 if key == "previous" else 1)
	elif key in Sheet.COMMANDS:
		# A retry must address the last clicked command, even if the pad
		# had focused a different one before the click.
		_focus = key
		_take("all" if key == "all" else _selected)
	elif key in _packet.items:
		# Tapping only inspects. Confirm on a focused well is the
		# inventory shortcut for the primary, single-item command.
		if pointer:
			_choose(key)
		else:
			_take(key)


func _navigate(command: String) -> void:
	_cancel_pointer()
	if command == "back":
		_close()
		return
	if _pending:
		return
	if command == "enter":
		# The next snapshot can already be here, with focus on another
		# item or on Close. A second press must not operate that control.
		if Time.get_ticks_msec() - _last_take >= REPEAT_MS:
			_activate(_focus, false)
		return
	var row: Array = _packet.items.duplicate()
	if _targets.has("next"):
		row.append_array(["previous", "next"])
	if row.is_empty():
		return
	var home: String = _selected if _selected != "" else row[0]
	match command:
		"up":
			_choose(home if _focus in Sheet.COMMANDS else "back")
		"down":
			if _focus == "back":
				_choose(home)
			elif _focus in row and _targets.has("take"):
				_choose("take")
			else:
				_choose("back")
		"left", "right":
			var step := -1 if command == "left" else 1
			if _focus in Sheet.COMMANDS:
				_choose("all" if command == "left" else "take")
			elif _focus == "back":
				_choose(home)
			else:
				_choose(row[posmod(row.find(_focus) + step, row.size())])
		"first": _choose(row.front())
		"last": _choose(row.back())
		"previous", "next": _turn_bag(-1 if command == "previous" else 1)


func handle(e: InputEvent) -> bool:
	return handle_event(e)


func handle_event(e: InputEvent) -> bool:
	if _packet.is_empty() or _closing or not visible or (is_inside_tree() and not is_visible_in_tree()):
		return false
	if e is InputEventMouse or e is InputEventScreenTouch or e is InputEventScreenDrag:
		return _pointer(e)
	# MenuPad has already normalised the physical button family.
	var command := Kit._command(e)
	if command.is_empty():
		return false
	if e.is_pressed() and not (e.is_echo() and command in ["back", "enter"]):
		if not e is InputEventAction:
			_pad = e is InputEventJoypadButton
		_navigate(command)
	return true


func _cancel_pointer() -> void:
	_press.reset()
	_hot = ""
	_aim = false
	queue_redraw()


func _hit(point: Vector2) -> String:
	for key: String in _targets:
		if _targets[key].has_point(point):
			return key
	return ""


func _pointer(e: InputEvent) -> bool:
	var touch := e is InputEventScreenTouch or e is InputEventScreenDrag
	if e.device == InputEvent.DEVICE_ID_EMULATION or (touch and e.index < 0):
		return true
	if _press.active and _press.contact != Vector2i(e.device, e.index if touch else -1):
		return true
	var point: Vector2 = get_global_transform_with_canvas().affine_inverse() * e.position
	if not point.is_finite():
		_cancel_pointer()
		return true
	var target := _hit(point)
	var aim := not touch and e.device == Pointer.DEVICE
	if not touch:
		_pad = aim
	if target != _hot or aim != _aim:
		_hot = target
		_aim = aim
		queue_redraw()
	if e is InputEventMouseButton and e.button_index != MOUSE_BUTTON_LEFT:
		if e.pressed and not e.canceled and not _press.active:
			if e.button_index == MOUSE_BUTTON_RIGHT:
				_close()
			elif not _pending and e.button_index in [MOUSE_BUTTON_WHEEL_UP, MOUSE_BUTTON_WHEEL_DOWN]:
				var step := -1 if e.button_index == MOUSE_BUTTON_WHEEL_UP else 1
				if Sheet.BAG.has_point(point):
					_turn_bag(step)
				elif Paper.SHELF.has_point(point) and _selected != "":
					var items: Array = _packet.items
					_choose(items[posmod(items.find(_selected) + step, items.size())])
		return true
	if _press.active and point.distance_to(_origin) > SLOP:
		_press.target = -1
	var hit := _targets.keys().find(target)
	if e is InputEventScreenDrag or e is InputEventMouseMotion:
		_press.click(e, hit)
		return true
	if e.canceled:
		_cancel_pointer()
		return true
	if e.pressed:
		if _press.active or (e.double_tap if touch else e.double_click):
			return true
		if target in Sheet.COMMANDS and Time.get_ticks_msec() - _last_take < REPEAT_MS:
			return true
		_origin = point
	elif touch:
		_hot = ""
	queue_redraw()
	if _press.click(e, hit):
		_activate(target, true)
	return true


func _key(action: String, fallback: String) -> String:
	if is_instance_valid(_prompts) and InputMap.has_action(action):
		var label: String = _prompts.glyph(action)
		if not label.is_empty():
			return label
	return fallback


func _hints() -> Array:
	var live := is_instance_valid(_prompts)
	var pad: bool = _prompts.legend_pad() if live else _pad
	var accept := _key("confirm_place", "Enter")
	var back := _key("cancel_ship", "Esc")
	if pad:
		accept = _prompts.menu_key(true) if live else "A"
		back = _prompts.menu_key(false) if live else "B"
	var hints := []
	if _pending:
		hints.append(["…", L.t("Saving…", "pilot-card"), false])
	elif _targets.size() > 1:
		var verb := L.t("Click", "pilot-card") if _aim else Sheet.verb(_focus)
		hints.append([accept, verb, pad])
		hints.append(["↔ ↕", L.t("Choose", "pilot-card"), false])
	hints.append([back, Sheet.verb("back"), pad])
	return hints


func layout() -> Dictionary:
	if _packet.is_empty():
		return {}
	var focus := _hot if _aim and _hot != "" else _focus
	if _pending:
		focus = "back" if _aim and _hot == "back" else ""
	var down: String = _targets.keys()[_press.target] if _press.target >= 0 else ""
	return {"page": "tray", "revision": _revision, "key": _selected, "count": _packet.items.size(),
			"index": _packet.items.find(_selected), "bag_index": _bag_index, "pending": _pending,
			"focus": focus, "hot": _hot, "pressed": down, "targets": _targets.duplicate(),
			"hints": _hints(), "error": _message != "", "message": _message}


func _draw() -> void:
	if not _packet.is_empty():
		Sheet.paint(self, _packet, layout())
