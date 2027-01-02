# SPDX-License-Identifier: GPL-3.0-or-later
extends Control
## Routed by the owning scene, after MenuPad normalisation. No input hook,
## account lookup, save, registration or live actor installation here.
const Look = preload("adapter.gd")
const Studio = preload("studio.gd")
const Sheet = preload("spread.gd")
const Paper = preload("../world_paper.gd")
const Activity = preload("../activity_paper.gd")
const Pointer = preload("../menu_pointer.gd")
const Kit = preload("../kit_folio/folio.gd")
const L = preload("../game_language.gd")
const SLOP := 12.0
const GUARD_MS := 260

signal preview_changed(draft: Dictionary, revision: int)
signal confirm_requested(look: Dictionary, revision: int)
signal back_requested()

var _studio := Studio.new()
var _walker: WeakRef
var _visual: WeakRef
var _look := {}
var _revision := -1
var _surface := 0
var _pending := false
var _leaving := false
var _retry := false
var _ready_at := 0
var _tab := "features"
var _focus := "confirm"
var _rows := []
var _targets := {}
var _prompts
var _pad := false
var _aim := false
var _hot := ""
var _press := Activity.Press.new()
var _origin := Vector2.ZERO
var _spinning := false
var _last_x := 0.0


func _init() -> void:
	size = Paper.CANVAS
	mouse_filter = MOUSE_FILTER_IGNORE
	focus_mode = FOCUS_NONE
	visibility_changed.connect(_visibility)


func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_FOCUS_OUT:
		_cancel_pointer()


func _ready() -> void:
	_visibility()


func _visibility() -> void:
	_cancel_pointer()
	var awake := is_visible_in_tree() and not _leaving
	if awake and not _look.is_empty():
		_ready_at = Time.get_ticks_msec() + GUARD_MS
	_studio.set_awake(awake)


func set_prompts(prompts) -> void:
	if is_instance_valid(_prompts) and _prompts.has_signal("device_changed") \
			and _prompts.device_changed.is_connected(queue_redraw):
		_prompts.device_changed.disconnect(queue_redraw)
	_prompts = prompts
	if is_instance_valid(_prompts) and _prompts.has_signal("device_changed"):
		_prompts.device_changed.connect(queue_redraw)
	queue_redraw()


func fit(area := Vector2.ZERO) -> void:
	_cancel_pointer()
	if area == Vector2.ZERO:
		area = get_viewport_rect().size if is_inside_tree() else Paper.CANVAS
	scale = Vector2.ONE * maxf(.001, minf(area.x / size.x, area.y / size.y))
	position = (area - size * scale) * .5


func input_surface() -> String:
	return "" if _look.is_empty() else "arrival-look/" + str(_surface)


func clear_profile() -> void:
	_cancel_pointer()
	_surface += 1
	_studio.clear()
	_walker = null
	_visual = null
	_look = {}
	_revision = -1
	_pending = false
	_leaving = false
	_retry = false
	_ready_at = 0
	_tab = "features"
	_focus = "confirm"
	_rows = []
	_targets = {}
	_pad = false


func _current() -> bool:
	if not _walker or not _visual:
		return false
	var actor = _walker.get_ref()
	var model = _visual.get_ref()
	return is_instance_valid(actor) and is_instance_valid(model) and actor.get("visual") == model \
			and not actor.is_queued_for_deletion() and not model.is_queued_for_deletion()


func draft() -> Dictionary:
	return _look.duplicate() if _current() else {}


func bind_models(walker, initial: Dictionary, revision: int) -> bool:
	if revision < 0 or revision < _revision:
		return false
	var look := Look.starter() if initial.is_empty() else Look.clean(initial)
	if look.is_empty() or not is_instance_valid(walker) or not walker.has_method("fitting_copy") \
			or not is_instance_valid(walker.get("visual")) or not walker.visual is Node3D \
			or walker.is_queued_for_deletion() or walker.visual.is_queued_for_deletion() \
			or walker.visual.find_children("*", "Skeleton3D", true, false).is_empty():
		clear_profile()
		return false
	var reuse: bool = _current() and _walker.get_ref() == walker
	if not reuse:
		clear_profile()
		if not _studio.mount(self, walker, look):
			return false
		_walker = weakref(walker)
		_visual = weakref(walker.visual)
	elif look != _look:
		_studio.show_look(look)
	_look = look
	_revision = revision
	if not reuse or _leaving or _pending:
		_ready_at = Time.get_ticks_msec() + GUARD_MS
	_pending = false
	_leaving = false
	_retry = false
	_arrange()
	_studio.set_awake(is_visible_in_tree())
	return true


## A failed write may resume the same fitting. Stale acknowledgements
## cannot unlock a different visit or a replaced walker.
func retry(revision: int) -> bool:
	if not _pending or revision != _revision or not _current():
		return false
	_pending = false
	_retry = true
	_ready_at = Time.get_ticks_msec() + GUARD_MS
	_arrange()
	return true


func _arrange() -> void:
	_cancel_pointer()
	_surface += 1
	_rows = Sheet.rows(_tab, _look)
	_targets = Sheet.targets(_rows)
	if not _targets.has(_focus):
		_focus = "confirm"


func _finish(confirm: bool) -> void:
	if _pending or _leaving or Time.get_ticks_msec() < _ready_at or not _current():
		return
	_cancel_pointer()
	_surface += 1
	if confirm:
		_pending = true
		_retry = false
		_focus = "confirm"
		# The first listener can close and clear the editor synchronously.
		# All listeners must receive the revision of this same preview.
		var accepted_revision := _revision
		confirm_requested.emit(_look.duplicate(), accepted_revision)
	else:
		_leaving = true
		_studio.set_awake(false)
		back_requested.emit()


func _select(tab: String) -> void:
	_tab = tab
	_focus = tab
	_arrange()


func _change(field: String, step: int, choice := -1) -> void:
	if field not in _rows:
		return
	_focus = field
	queue_redraw()
	var values: Array = Look.CHOICES[field]
	var index := choice if choice >= 0 else posmod(values.find(_look[field]) + step, values.size())
	if index >= values.size() or values[index] == _look[field]:
		return
	_look[field] = values[index]
	_retry = false
	if field == "top":
		_arrange()
	_studio.show_look(_look)
	preview_changed.emit(_look.duplicate(), _revision)


func _activate(key: String, pointer := false) -> void:
	if key.is_empty() or not _studio.available(key):
		return
	if pointer and key in Sheet.TOOLS:
		_focus = key
	queue_redraw()
	match key:
		"confirm", "back":
			_finish(key == "confirm")
		"features", "outfit":
			_select(key)
			if not pointer:
				_focus = _rows[0]
		"stage", "frame", "photo":
			_focus = "frame"
			var close: bool = _studio.zoom == 0 or (key == "photo" and _studio.zoom < Studio.SHOTS.size() - 1)
			_studio.frame(Studio.SHOTS.size() - 1 if close else 0, true)
		"turn_left", "turn_right":
			_studio.turn(Studio.TURN if key == "turn_left" else -Studio.TURN)
		"in", "out", "zoom":
			var index := (_studio.zoom + 1) % Studio.SHOTS.size()
			_studio.frame(_studio.zoom - 1 if key == "out" else index)
			if not _studio.available(_focus):
				_focus = "in" if _focus == "out" else "out"
			if not _studio.available(_hot):
				_hot = ""
		_:
			var field := key.get_slice("/", 0)
			var part := key.get_slice("/", 1) if key.contains("/") else ""
			if part.is_valid_int():
				_change(field, 0, part.to_int())
			elif pointer and field.ends_with("Color"):
				_change(field, 0)
			else:
				_change(field, -1 if part == "prev" else 1)


# The camera column is reachable from the adjacent confirmation button.
# Shoulder and zoom shortcuts also work without leaving a colour row.
func _move_tool(command: String) -> void:
	var turn := _focus in ["turn_left", "turn_right"]
	var left := _focus in ["turn_left", "out"]
	match command:
		"up":
			if turn:
				_focus = _tab
			elif _focus == "frame":
				_focus = "in" if _studio.available("in") else "out"
			else:
				_focus = "turn_left" if left else "turn_right"
		"down":
			if turn:
				_focus = "out" if left else "in"
				if not _studio.available(_focus):
					_focus = "in" if left else "out"
			else:
				_focus = _tab if _focus == "frame" else "frame"
		"left":
			if turn:
				_focus = "turn_left"
			elif _focus != "frame" and _studio.available("out"):
				_focus = "out"
		"right":
			if _focus == "frame":
				_focus = "confirm"
			elif _focus == "turn_left":
				_focus = "turn_right"
			elif _focus == "out" and _studio.available("in"):
				_focus = "in"
			else:
				_focus = _rows[_rows.size() - (2 if turn else 1)]


func _navigate(command: String) -> void:
	_cancel_pointer()
	if _focus in Sheet.TOOLS and command in ["left", "right", "up", "down"]:
		_move_tool(command)
		return
	match command:
		"back", "turn_left", "turn_right", "zoom", "in", "out":
			_activate(command)
		"enter":
			_activate(_focus)
		"first": _focus = _rows[0]
		"last": _focus = "confirm"
		"previous", "next":
			_select("outfit" if _tab == "features" else "features")
		"up", "down":
			var order := [_tab] + _rows + ["confirm"]
			var here := order.find(_focus)
			_focus = order[posmod(here + (-1 if command == "up" else 1), order.size())]
		"left", "right":
			if _focus in Sheet.TABS:
				_select("outfit" if _tab == "features" else "features")
			elif _focus in _rows:
				_change(_focus, -1 if command == "left" else 1)
			else:
				_focus = "frame" if command == "left" else "confirm"


static func _command(e: InputEvent) -> String:
	if e is InputEventJoypadButton:
		match e.button_index:
			JOY_BUTTON_LEFT_SHOULDER: return "turn_left"
			JOY_BUTTON_RIGHT_SHOULDER: return "turn_right"
			JOY_BUTTON_X: return "zoom"
			JOY_BUTTON_Y: return "next"
	if e is InputEventKey and not (e.ctrl_pressed or e.alt_pressed or e.meta_pressed):
		var code: int = e.keycode if e.keycode else e.physical_keycode
		match code:
			KEY_BRACKETLEFT: return "turn_left"
			KEY_BRACKETRIGHT: return "turn_right"
			KEY_TAB: return "next"
			KEY_Z: return "zoom"
			KEY_EQUAL, KEY_PLUS, KEY_KP_ADD: return "in"
			KEY_MINUS, KEY_KP_SUBTRACT: return "out"
	return Kit._command(e)


func handle(e: InputEvent) -> bool:
	return handle_event(e)


func handle_event(e: InputEvent) -> bool:
	if _look.is_empty() or not visible or (is_inside_tree() and not is_visible_in_tree()):
		return false
	if not _current():
		clear_profile()
		return true
	if _leaving or _pending:
		return true
	if e is InputEventMouse or e is InputEventScreenTouch or e is InputEventScreenDrag:
		return _pointer(e)
	var command := _command(e)
	if command.is_empty():
		return false
	if e.is_pressed() and not (e.is_echo() and command in ["back", "enter", "previous", "next", "zoom"]):
		if not e is InputEventAction:
			_pad = e is InputEventJoypadButton
		_navigate(command)
	return true


func _cancel_pointer() -> void:
	_press.reset()
	_hot = ""
	_aim = false
	_spinning = false
	queue_redraw()


func _hit(point: Vector2) -> String:
	for key: String in _targets:
		if _targets[key].has_point(point) and _studio.available(key):
			return key
	return ""


func _down() -> String:
	return _targets.keys()[_press.target] if _press.target >= 0 else ""


func _pointer(e: InputEvent) -> bool:
	var touch := e is InputEventScreenTouch or e is InputEventScreenDrag
	if e.device == InputEvent.DEVICE_ID_EMULATION or (touch and e.index < 0):
		return true
	if _press.active and _press.contact != Vector2i(e.device, e.index if touch else -1):
		return true
	var point: Vector2 = get_global_transform_with_canvas().affine_inverse() * e.position
	var motion := e is InputEventMouseMotion or e is InputEventScreenDrag
	if not point.is_finite() or (not motion and e.canceled):
		_cancel_pointer()
		return true
	var target := _hit(point)
	var aim := not touch and e.device == Pointer.DEVICE
	if not touch:
		_pad = aim
	if e is InputEventMouseButton and e.button_index != MOUSE_BUTTON_LEFT:
		if not e.pressed or _press.active:
			return true
		if e.button_index == MOUSE_BUTTON_RIGHT:
			_finish(false)
		elif e.button_index in [MOUSE_BUTTON_WHEEL_UP, MOUSE_BUTTON_WHEEL_DOWN]:
			var up: bool = e.button_index == MOUSE_BUTTON_WHEEL_UP
			if Paper.SHELF.has_point(point):
				_activate("in" if up else "out")
			elif target != "":
				_change(target.get_slice("/", 0), -1 if up else 1)
		return true
	if _press.active and point.distance_to(_origin) > SLOP:
		if _down() == "stage":
			_spinning = true
		_press.target = -1
	if _spinning:
		_studio.turn((_last_x - point.x) * TAU / Sheet.STAGE.size.x)
		_last_x = point.x
		if not motion:
			_cancel_pointer()
		return true
	if target != _hot or aim != _aim:
		_hot = target
		_aim = aim
		queue_redraw()
	var index := _targets.keys().find(target)
	if motion:
		_press.click(e, index)
		return true
	if e.pressed:
		if _press.active or (e.double_tap if touch else e.double_click):
			return true
		if target in ["confirm", "back"] and Time.get_ticks_msec() < _ready_at:
			return true
		_origin = point
		_last_x = point.x
	elif touch:
		_hot = ""
	queue_redraw()
	if _press.click(e, index):
		_activate(target, true)
	return true


func _hints() -> Array:
	if _pending:
		return [["…", L.t("Saving…", "pilot-card"), false]]
	var live := is_instance_valid(_prompts)
	var pad: bool = _prompts.legend_pad() if live else _pad
	var accept := "A" if pad else "Enter"
	var cancel := "B" if pad else "Esc"
	var turn := "L  R" if pad else "[ ]"
	var zoom := "X" if pad else "Z"
	var page := "Y" if pad else "Tab"
	if live and pad:
		accept = _prompts.menu_key(true)
		cancel = _prompts.menu_key(false)
		turn = _prompts.button_name(JOY_BUTTON_LEFT_SHOULDER) + "  " + _prompts.button_name(JOY_BUTTON_RIGHT_SHOULDER)
		zoom = _prompts.button_name(JOY_BUTTON_X)
		page = _prompts.button_name(JOY_BUTTON_Y)
	elif live:
		if InputMap.has_action("confirm_place"):
			accept = _prompts.glyph("confirm_place")
		if InputMap.has_action("cancel_ship"):
			cancel = _prompts.glyph("cancel_ship")
	var action := L.t("Click", "pilot-card") if _aim else Sheet.verb(_focus, _studio.zoom, _retry)
	var hints := [[accept, action, pad], ["↔ ↕", Sheet.t("Select"), false]]
	if _retry:
		hints.append(["!", Sheet.t("Couldn’t save"), false])
	else:
		hints.append([page, L.t("Outfit" if _tab == "features" else "Features", "pilot"), pad])
		hints.append([turn, Sheet.t("Turn"), false])
		hints.append([zoom, Sheet.t("Zoom"), pad])
	hints.append([cancel, Sheet.verb("back", 0, false), pad])
	return hints


func layout() -> Dictionary:
	if _look.is_empty():
		return {}
	var focus := _hot.get_slice("/", 0) if _aim and _hot != "" and _studio.available(_hot) else _focus
	if _pending or _leaving:
		focus = ""
	return {"page": "arrival-look", "revision": _revision, "tab": _tab,
			"rows": _rows.duplicate(), "targets": _targets.duplicate(), "focus": focus,
			"hot": _hot, "pressed": _down(), "pending": _pending, "retry": _retry,
			"zoom": _studio.zoom, "angle": _studio.angle, "hints": _hints()}


func _draw() -> void:
	if not _look.is_empty() and _current():
		Sheet.paint(self, _look, _studio, layout())
