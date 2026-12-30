# SPDX-License-Identifier: GPL-3.0-or-later
extends Control
## Modal leaf of Home. The caller owns remapping, MenuPointer, persistence
## and the live outfit. No global input, account commands or save access.
const Paper = preload("../world_paper.gd")
const Pointer = preload("../menu_pointer.gd")
const Kit = preload("../kit_folio/folio.gd")
const Sheet = preload("spread.gd")
const Portrait = preload("portrait.gd")
const Draft = preload("draft.gd")
const Composer = preload("composer.gd")
const L = preload("../game_language.gd")

signal close_requested()
signal appearance_requested(revision: int)
signal confirm_requested(name: String, callsign: String, outfit: String, revision: int)

var _draft: Draft
var _portrait := Portrait.new()
var _editor: Composer
var _prompts
var _mirror := false
var _initial_call := ""
var _initial_outfit := ""
var _staged_outfit := ""
var _mode := "form"
var _choice := ""
var _message := ""
var _targets := {}
var _surface := 0
var _pad := false
var _hot := ""
var _aim := false
var _press := ""
var _finger := -1
var _device := 0
var _origin := Vector2.ZERO
var _drag := false
var _review_at := -1


func _init() -> void:
	size = Paper.CANVAS
	mouse_filter = MOUSE_FILTER_IGNORE
	focus_mode = FOCUS_NONE
	visibility_changed.connect(_visibility)


func _visibility() -> void:
	_cancel_pointer()
	if _draft and not is_visible_in_tree() and (_mode == "review" or _editor):
		_back()
	queue_redraw()


func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_FOCUS_OUT:
		_cancel_pointer()
		if _mode == "review":
			_choice = "cancel"
		queue_redraw()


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
	_update()


func input_surface() -> String:
	return "intake/" + str(_surface) if _draft and _mode != "appearance" else ""


func _display() -> Node:
	return get_node_or_null("/root/GameDisplay") if is_inside_tree() else null


func clear_profile() -> void:
	_cancel_pointer()
	_end_edit()
	_portrait.clear()
	_draft = null
	_mirror = false
	_initial_call = ""
	_initial_outfit = ""
	_staged_outfit = ""
	_mode = "form"
	_choice = ""
	_message = ""
	_targets.clear()
	_review_at = -1
	_pad = false
	queue_redraw()


func bind_models(walker, identity: Dictionary, outfit: String, mirror: bool = false) -> bool:
	if _draft and not _draft.matches(identity):
		return false
	var returning := mirror and _mode == "appearance"
	var next := Draft.new()
	if not next.read(walker, identity, _display(), mirror):
		if not returning:
			clear_profile()
		return false
	# An appearance save can advance the revision and replace the model.
	# Carry only edits scoped by matches() to the same actor and profile.
	var saved_call := next.callsign
	var selected := outfit
	if returning:
		if outfit != "" and outfit not in Portrait.FlightSet.IDS:
			return false
		if _draft.callsign != _initial_call:
			next.callsign = _draft.callsign
		if _staged_outfit != _initial_outfit:
			selected = _staged_outfit
	else:
		clear_profile()
	if not _portrait.load_pilot(self, walker, selected):
		return false
	_draft = next
	_mirror = mirror
	_initial_call = saved_call
	_initial_outfit = outfit
	_staged_outfit = ""
	var start := "name" if _draft.pilot.is_empty() else "callsign"
	if _mirror:
		start = "appearance"
	elif _draft.ready():
		start = _look()
	_page("form", start)
	return true


func _current() -> bool:
	if _draft and _draft.current(_display()):
		return true
	clear_profile()
	close_requested.emit()
	return false


func retry(revision: int) -> bool:
	if _mode != "pending" or _draft.revision != revision or not _current():
		return false
	_page("form", "action", "Could not save. Review your details and try again.")
	return true


func _page(mode: String, choice: String, message := "") -> void:
	_cancel_pointer()
	_surface += 1
	_mode = mode
	_choice = choice
	_message = message
	_targets = Sheet.targets(_mode, _draft.alias, _portrait.choices.size(), _mirror)
	_update()


func _update() -> void:
	if _editor:
		var valid := _valid_edit()
		if not valid and _editor.index == Composer.DONE:
			_editor.index = Composer.CANCEL
			_choice = "cancel"
		_editor.highlight(_focus(), _hot, valid)
	queue_redraw()


func _look() -> String:
	return "look/" + str(_portrait.choices.find(_portrait.outfit))


func _choose_look(i: int) -> void:
	if _portrait.select(_portrait.choices[posmod(i, _portrait.choices.size())]):
		_message = ""
	else:
		_message = "Try another outfit."
	_choice = _look()
	_update()


func _begin_edit(key: String) -> void:
	if key == "name" and not _draft.alias:
		return
	_editor = Composer.new()
	add_child(_editor)
	_editor.start(_draft.pilot if key == "name" else _draft.callsign)
	_editor.edited.connect(_update)
	_page(key, Composer.key_id(_editor.index))


func _end_edit() -> void:
	if _editor:
		_editor.field.release_focus()
		_editor.free()
		_editor = null


func _valid_edit() -> bool:
	return not _editor.rejected and _draft.allowed(_editor.value())


func _finish_edit() -> void:
	if not _valid_edit():
		_update()
		return
	var value := _editor.value()
	if _mode == "name":
		_draft.pilot = value
	else:
		_draft.callsign = value
	_end_edit()
	_page("form", _mode)


func _back() -> void:
	if _editor:
		_end_edit()
		_page("form", _mode)
	elif _mode == "review":
		_page("form", "action")
	elif _mode == "form":
		_cancel_pointer()
		close_requested.emit()


func _review(pointer: bool) -> void:
	if not _draft.ready():
		_begin_edit("name" if _draft.pilot.is_empty() else "callsign")
		return
	_review_at = Time.get_ticks_msec() if pointer else -1
	_page("review", "cancel")


func _confirm() -> void:
	if _mode != "review" or not _current() or not _draft.ready():
		return
	_page("pending", "")
	confirm_requested.emit(_draft.pilot, _draft.callsign, _portrait.outfit, _draft.revision)


# The desk swaps its single modal sheet. Bind this folio again on either
# outcome. A real dismissal still discards everything via clear_profile.
func _appearance() -> void:
	if not _mirror or _mode != "form" or not _current():
		return
	if appearance_requested.get_connections().is_empty():
		_page("form", "appearance", "Editor unavailable.")
		return
	_staged_outfit = _portrait.outfit
	_portrait.clear()
	_page("appearance", "")
	appearance_requested.emit(_draft.revision)


func _activate(target: String, pointer := false) -> void:
	if target == "back" or target == "cancel":
		_back()
	elif _editor:
		if target == "action":
			_finish_edit()
		elif target.begins_with("key/"):
			var i := target.get_slice("/", 1).to_int()
			_editor.index = i
			_editor.press(i)
			_choice = target
			_update()
	elif _mode == "review":
		if target == "action":
			_confirm()
	elif target == "appearance":
		_appearance()
	elif target in ["name", "callsign"]:
		_begin_edit(target)
	elif target.begins_with("look/"):
		if pointer:
			_choose_look(target.get_slice("/", 1).to_int())
		else:
			_choice = "action"
			_update()
	elif target == "action":
		_review(pointer)
	elif target in ["left", "right"]:
		_turn(-1 if target == "left" else 1)


func _turn(direction: int) -> void:
	_portrait.rotate(direction * PI / 4.0)
	_update()


func _navigate(command: String) -> void:
	_cancel_pointer()
	if command == "back":
		_back()
		return
	if command == "enter":
		_activate(_focus())
		return
	if _editor:
		if command in ["previous", "next"]:
			_editor.press(33)
		else:
			_editor.move(command)
		_choice = Composer.key_id(_editor.index)
	elif _mode == "review":
		if command in ["left", "right", "first", "last"]:
			_choice = "action" if command in ["right", "last"] else "cancel"
	elif command in ["previous", "next"]:
		_turn(-1 if command == "previous" else 1)
		return
	elif command in ["left", "right"]:
		if _choice == "appearance":
			return
		_choose_look(_portrait.choices.find(_portrait.outfit) + (-1 if command == "left" else 1))
		return
	else:
		var rows := ["callsign", _look(), "action"]
		if _mirror:
			rows.push_front("appearance")
		elif _draft.alias:
			rows.push_front("name")
		match command:
			"first": _choice = rows.front()
			"last": _choice = rows.back()
			"up", "down":
				_choice = rows[clampi(rows.find(_choice) + (1 if command == "down" else -1), 0, rows.size() - 1)]
	_update()


static func _command(e: InputEvent) -> String:
	if e is InputEventJoypadButton:
		if e.button_index == JOY_BUTTON_LEFT_SHOULDER:
			return "previous"
		if e.button_index == JOY_BUTTON_RIGHT_SHOULDER:
			return "next"
	if e is InputEventKey or e is InputEventAction:
		for id: String in ["previous_item", "next_item"]:
			if (e is InputEventAction and e.action == StringName(id)) \
					or (e is InputEventKey and InputMap.has_action(id) and e.is_action(id)):
				return "previous" if id == "previous_item" else "next"
	if e is InputEventKey and not (e.ctrl_pressed or e.alt_pressed or e.meta_pressed):
		var code: int = e.keycode if e.keycode else e.physical_keycode
		match code:
			KEY_BRACKETLEFT: return "previous"
			KEY_BRACKETRIGHT: return "next"
			KEY_TAB: return "up" if e.shift_pressed else "down"
	# Uses the same remapped actions and logical B / A as PilotCard.
	return Kit._command(e)


func handle_event(e: InputEvent) -> bool:
	if not _draft or not visible or (is_inside_tree() and not is_visible_in_tree()):
		return false
	if _mode == "appearance" or not _current() or _mode == "pending":
		return true
	if e is InputEventMouse or e is InputEventScreenTouch or e is InputEventScreenDrag:
		return _pointer(e)
	if _editor:
		if e is InputEventKey:
			if e.pressed:
				_pad = false
				_cancel_pointer()
				var code: int = e.keycode if e.keycode else e.physical_keycode
				match code:
					KEY_ESCAPE:
						if not e.echo:
							_back()
					KEY_ENTER, KEY_KP_ENTER:
						if not e.echo:
							_finish_edit()
					_:
						_editor.type_key(e)
						_update()
			return true
		if e is InputEventJoypadButton and e.button_index in [JOY_BUTTON_X, JOY_BUTTON_Y]:
			if e.pressed:
				_cancel_pointer()
				_pad = true
				_editor.press(36 if e.button_index == JOY_BUTTON_X else 35)
				_update()
			return true
	var command := _command(e)
	if command == "":
		return false
	if e.is_pressed() and not (e.is_echo() and command in ["enter", "back"]):
		if not e is InputEventAction:
			_pad = e is InputEventJoypadButton
		_navigate(command)
	return true


func _cancel_pointer() -> void:
	_aim = false
	_hot = ""
	_press = ""
	_finger = -1
	_drag = false


func _hit(point: Vector2) -> String:
	for key: String in _targets:
		if _targets[key].has_point(point):
			return key
	return ""


func _pointer(e: InputEvent) -> bool:
	var touch := e is InputEventScreenTouch or e is InputEventScreenDrag
	if e.device == InputEvent.DEVICE_ID_EMULATION or (touch and e.index < 0):
		return true
	var finger: int = e.index if touch else -2
	if _finger != -1 and (finger != _finger or e.device != _device):
		return true
	var local: Vector2 = get_global_transform_with_canvas().affine_inverse() * e.position
	if not local.is_finite():
		_cancel_pointer()
		_update()
		return true
	var target := _hit(local)
	var aim := not touch and e.device == Pointer.DEVICE
	if not touch:
		_pad = aim
	if _aim != aim or target != _hot:
		_aim = aim
		_hot = target
		_update()
	if e is InputEventMouseMotion or e is InputEventScreenDrag:
		if _finger == finger:
			var delta := local - _origin
			_drag = _drag or delta.length() > 12.0
			if _drag and _press == "portrait":
				_portrait.rotate(delta.x * TAU / Sheet.DISPLAY.size.x)
				_origin = local
				queue_redraw()
		return true
	if e is InputEventMouseButton and e.button_index != MOUSE_BUTTON_LEFT:
		if e.pressed and not e.canceled and _finger == -1:
			if e.button_index == MOUSE_BUTTON_RIGHT:
				_navigate("back")
			elif _mode == "form" and e.button_index in [MOUSE_BUTTON_WHEEL_UP, MOUSE_BUTTON_WHEEL_DOWN]:
				var step := -1 if e.button_index == MOUSE_BUTTON_WHEEL_UP else 1
				if Sheet.WINDOW.has_point(local):
					_turn(step)
				elif target.begins_with("look/"):
					_choose_look(_portrait.choices.find(_portrait.outfit) + step)
		return true
	if e.pressed and not e.canceled:
		if _finger != -1:
			return true
		# Review and the final command use the same rectangle. MenuPointer
		# sends two plain clicks rather than a double-click flag.
		if target == "action" and _mode == "review" and ((e.double_tap if touch else e.double_click) \
				or (_review_at >= 0 and Time.get_ticks_msec() - _review_at < 330)):
			return true
		_device = e.device
		_finger = finger
		_press = target
		_origin = local
		_drag = false
		queue_redraw()
	elif _finger == finger:
		var activate: bool = not e.canceled and not _drag and target != "" and target == _press \
			and local.distance_to(_origin) <= 12.0
		_press = ""
		_finger = -1
		_drag = false
		if touch:
			_hot = ""
		if activate:
			_activate(target, true)
		_update()
	return true


func _focus() -> String:
	if _aim:
		return "" if _hot == "portrait" else _hot
	# Physical Enter finishes this field. Pad confirm types the selected key.
	if _editor and not _pad and _valid_edit():
		return "action"
	return _choice


func _verb() -> String:
	if _aim:
		return L.t("Click", "pilot-card")
	if _editor and not _pad:
		return Sheet.action(_mirror, _mode)
	if _choice == "cancel":
		return Sheet.t("Cancel")
	if _editor and _pad and _choice != "action":
		if _editor.index == 33:
			return Sheet.t("Alphabet")
		if _editor.index in [34, 35, 36]:
			return _editor.keys.get_child(_editor.index).text
		return Sheet.t("Type")
	if _choice == "action" or _editor or _mode == "pending":
		return Sheet.action(_mirror, _mode)
	if _choice.begins_with("look/"):
		return Sheet.t("Continue")
	return Sheet.t("Edit")


func _key(id: String, fallback: String) -> String:
	if is_instance_valid(_prompts) and InputMap.has_action(id):
		var label: String = _prompts.glyph(id)
		if label != "":
			return label
	return fallback


func _hints() -> Array:
	if _mode == "pending":
		return [["…", _verb(), false]]
	var live := is_instance_valid(_prompts)
	var pad: bool = _prompts.legend_pad() if live else _pad
	var accept := "Enter" if _editor else _key("confirm_place", "Enter")
	var back := "Esc" if _editor else _key("cancel_ship", "Esc")
	var pair := _key("previous_item", "[") + " " + _key("next_item", "]")
	if pad:
		accept = _prompts.menu_key(true) if live else "A"
		back = _prompts.menu_key(false) if live else "B"
		pair = _prompts.button_name(JOY_BUTTON_LEFT_SHOULDER) + "  " \
			+ _prompts.button_name(JOY_BUTTON_RIGHT_SHOULDER) if live else "LB  RB"
	var items := [[accept, _verb(), pad]]
	if _editor:
		items.append([pair if pad else "Tab", Sheet.t("Alphabet"), false])
	elif _mode == "review":
		items.append(["↔", L.t("Choose", "pilot-card"), false])
	else:
		items.append(["↕", L.t("Choose", "pilot-card"), false])
		if _choice != "appearance" and _portrait.choices.size() > 1:
			items.append(["↔", Sheet.t("Uniform"), false])
		items.append([pair, Sheet.t("Turn"), false])
	items.append([back, L.t("Back", "pilot-card"), pad])
	return items


# Geometry and interaction state only. Never return the avatar key, the
# verified owner, boarding data or draft text through inspection hooks.
func layout() -> Dictionary:
	if not _draft or _mode == "appearance":
		return {}
	var message := Sheet.t(_message)
	var error := _message != ""
	if _editor:
		error = not _valid_edit()
		var length := _editor.field.text.length()
		if error and Draft.Passport.label(_editor.value()) != _editor.value():
			message = Sheet.t("Remove brackets and repeated spaces.")
		elif _editor.rejected or (length > 0 and error):
			message = Sheet.t("Use 1–24 visible characters.")
		elif error:
			message = Sheet.t("Enter a name") if _mode == "name" else Sheet.t("Choose a call sign")
		else:
			message = "%d / %d" % [length, Draft.LIMIT]
	return {"mode": _mode, "mirror": _mirror, "revision": _draft.revision, "alias": _draft.alias,
		"editing": _editor != null, "pending": _mode == "pending", "outfit": _portrait.outfit,
		"angle": _portrait.angle, "message": message, "error": error, "focus": _focus(), "hot": _hot,
		"pressed": _press if not _drag and _press == _hot else "", "hints": _hints(), "targets": _targets.duplicate()}


func _draw() -> void:
	if _draft and _mode != "appearance" and _draft.current(_display()):
		Sheet.paint(self, layout(), _draft.pilot, _draft.callsign, _draft.appeared, _portrait)
