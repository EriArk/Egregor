# SPDX-License-Identifier: GPL-3.0-or-later
extends Control
## A single book surface for Inventory, the ship wall and Rusk. The host
## routes its normalised input, validates the place and owns persistence.
const Paper = preload("../world_paper.gd")
const Pointer = preload("../menu_pointer.gd")
const PilotCard = preload("../pilot_card/folio.gd")
const Entries = preload("counter.gd")
const Binding = Entries.Binding
const Loadout = Binding.Loadout
const Sheet = preload("spread.gd")
const Portrait = preload("portrait.gd")

signal proposal(action: Dictionary, ticket: int)
signal try_requested(sku: String)
signal close_requested()

var _book: Binding
var _pages: Entries
var _portrait := Portrait.new()
var _prompts
var _page := {}
var _rows := []
var _stack := []
var _marks := {}
var _index := 0
var _first := 0
var _tab := 0
var _on_tab := false
var _decision := false
var _agree := false
var _ticket := 0
var _pending := 0
var _stamp := 0
var _message := ""
var _error := false
var _targets := {}
var _hot := ""
var _aim := false
var _pad := false
var _press := ""
var _finger := -1
var _device := 0
var _origin := Vector2.ZERO
var _drag := false
var _review_at := -1
var _edit: LineEdit
var _keyboard := {}


func _init() -> void:
	size = Paper.CANVAS
	mouse_filter = MOUSE_FILTER_IGNORE
	focus_mode = FOCUS_NONE
	visibility_changed.connect(_visibility)


func _visibility() -> void:
	_cancel_pointer()
	if not is_visible_in_tree():
		_portrait.clear()
		if not _pending:
			_decision = false
			_agree = false
			if _editing():
				_pop()
			_arrange()
	else:
		_show_item()
	queue_redraw()


func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_FOCUS_OUT:
		_cancel_pointer()
		_agree = false
		queue_redraw()


func fit(area: Vector2) -> void:
	_cancel_pointer()
	scale = Vector2.ONE * maxf(0.001, minf(area.x / size.x, area.y / size.y))
	position = (area - size * scale) * 0.5
	queue_redraw()


func set_prompts(prompts) -> void:
	if is_instance_valid(_prompts) and _prompts.has_signal("device_changed") \
			and _prompts.device_changed.is_connected(queue_redraw):
		_prompts.device_changed.disconnect(queue_redraw)
	_prompts = prompts
	if is_instance_valid(_prompts) and _prompts.has_signal("device_changed"):
		_prompts.device_changed.connect(queue_redraw)
	queue_redraw()


func input_surface() -> String:
	return "kit/" + str(_stamp) if _book else ""


func clear_profile() -> void:
	_cancel_pointer()
	_end_edit()
	_portrait.clear()
	_stamp += 1
	_book = null
	_pages = null
	_page = {}
	_rows = []
	_targets.clear()
	_stack.clear()
	_marks.clear()
	_index = 0
	_first = 0
	_tab = 0
	_on_tab = false
	_decision = false
	_agree = false
	_pending = 0
	_status("")
	queue_redraw()


func _status(message: String, error := false) -> void:
	_message = message
	_error = error
	queue_redraw()


func bind_models(gear: Loadout, context: Dictionary, mode := "inventory") -> bool:
	if _pending or (_book and (context.get("owner") != _book.owner or not context.get("revision") is int \
			or context.revision < _book.revision)):
		return false
	var next := Binding.new()
	if not next.read(gear, context, mode):
		clear_profile()
		return false
	_remember()
	var same := _book != null and _book.mode == mode and _book.rental == next.rental and is_visible_in_tree()
	if not same:
		_end_edit()
		_stack.clear()
		_rows = []
	_book = next
	_pages = Entries.new(next)
	_status("")
	_decision = false
	_agree = false
	if _editing():
		_pop()
	var requested: String = context.sku if context.get("sku") is String else ""
	if mode == "smith" and Binding.market_model(requested):
		_turn(_pages.tabs.find(Entries.Catalog.profile(requested).family), false, requested)
	elif same:
		_refresh()
	else:
		_turn(_pages.tabs.find("rack") if _book.storage() else 0)
	return true


func apply_draft(ticket: int, action: Dictionary, draft: Loadout = null) -> Dictionary:
	if ticket <= 0 or ticket != _pending or not _book:
		return {}
	return _book.apply_draft(action, draft)


func rebind(ticket: int, gear: Loadout, context: Dictionary, accepted: bool, reason := "") -> bool:
	if ticket <= 0 or ticket != _pending or not _book or context.get("owner") != _book.owner \
			or not context.get("revision") is int or context.revision < _book.revision:
		return false
	var next := Binding.new()
	if not next.read(gear, context, _book.mode):
		return false
	var matched: bool = accepted and _book.matches(next)
	var entry: Dictionary = _rows[_index]
	var kind: String = entry.command.kind
	var notice := Entries.t("Saved.")
	if matched:
		match kind:
			"trade":
				var offer: Dictionary = entry.command.offer
				notice = Entries.t("Completed · %s") % Entries.offer_name(offer.kind)
			"favorite":
				notice = Entries.t("Model pinned.") if entry.command.enabled else Entries.t("Model unpinned.")
			"hang": notice = _book.stored_label()
			"take": notice = Entries.t("In the bag")
			"assign": notice = Entries.t("Belt updated.")
	_book = next
	_pages = Entries.new(next)
	_pending = 0
	_decision = false
	_agree = false
	if matched and not _stack.is_empty() and (kind not in ["trade", "favorite"] or _page.page == "style"):
		_pop()
	else:
		_refresh()
	if not matched:
		notice = reason if reason != "" else Entries.t("Save failed. Check your gear and retry.")
		if accepted:
			notice = Entries.t("Gear changed. Check it before retrying.")
	_status(notice, not matched)
	return true


func _send() -> void:
	var entry: Dictionary = _rows[_index]
	if _pending or not entry.has("command") or entry.get("disabled", false):
		return
	# An unavailable quote is still useful. Let the pilot read the cost
	# and the shortage, while keeping consent and the command unavailable.
	if entry.confirm and not _decision:
		_decision = true
		_review_at = Time.get_ticks_msec() if _aim and _hot == "action" else -1
		_agree = false
		_arrange()
		return
	if entry.get("reason", "") != "":
		return
	var action := _book.propose(entry.command)
	if action.is_empty():
		_decision = false
		_agree = false
		_arrange()
		_status(Entries.t("Gear changed. Check it before retrying."), true)
		return
	_ticket += 1
	_pending = _ticket
	_arrange()
	proposal.emit(action, _pending)


func _remember() -> void:
	if not _rows.is_empty() and _stack.is_empty() and _book:
		_marks[_book.mode + "/" + _page.page] = _mark()


func _mark() -> Dictionary:
	return {"page": _page, "key": _rows[_index].key, "index": _index, "offset": _index - _first}


func _turn(tab: int, on_strip := false, key := "") -> void:
	_remember()
	_stack.clear()
	_tab = posmod(tab, _pages.tabs.size())
	var id: String = _pages.tabs[_tab]
	var mark: Dictionary = _marks.get(_book.mode + "/" + id, {})
	_page = {"page": id}
	_restore({"key": key} if key != "" else mark)
	_on_tab = on_strip


func _open(page: Dictionary) -> void:
	_remember()
	_stack.append(_mark())
	_page = page.duplicate(true)
	var key := ""
	match _page.page:
		"option": key = _page.design[_page.field]
		"socket":
			key = _page.picks.get(_page.field, Entries.OMIT)
			if key == "":
				key = "buy"
		"slot":
			var slot := _book.slots.find(_page.item.id)
			if slot >= 0:
				key = "slot/" + str(slot)
		"compare": key = _book.hand
	_restore({"key": key})


func _pop() -> void:
	_end_edit()
	var saved: Dictionary = _stack.pop_back()
	_page = saved.page
	_restore(saved)


func _refresh() -> void:
	_restore(_mark())


# Resolve the ID again after each write, including pages further back in
# the stack. Never reuse an old command, displayed price, or slot array.
func _restore(mark: Dictionary) -> void:
	_status("")
	_on_tab = false
	if _page.has("item") and _page.item.get("id", "") != "":
		var live := _book.item(_page.item.id)
		if live.is_empty() or (_page.page == "repair" and live.source == "loan"):
			_turn(_tab)
			return
		_page.item = live
	# A network completion refreshes the same page without a new UI ticket.
	# Return to the serviced instance once its selected sockets have changed.
	if _page.get("kind") in Entries.Orders.SERVICES and _page.page in ["style", "socket"]:
		if not _book.gear_duty.has(_page.kind) or _page.item.on_wall \
				or (_page.kind == Entries.Orders.REFIT and Entries.Orders.missing(_page.item) != _page.picks.keys()):
			_pop()
			return
	if _page.has("part") and _page.part.get("id", "") != "":
		var index := _book.parts.find_custom(func(part): return part.id == _page.part.id)
		if index < 0:
			_turn(_tab)
			return
		_page.part = _book.parts[index]
	if _page.page == "engraving":
		_begin_edit()
	else:
		_rows = _pages.rows(_page)
	if _rows.is_empty():
		_turn(_tab)
		return
	_index = clampi(mark.get("index", 0), 0, _rows.size() - 1)
	for i: int in _rows.size():
		if _rows[i].key == mark.get("key", ""):
			_index = i
			break
	_first = clampi(_index - int(mark.get("offset", 0)), 0, maxi(0, _rows.size() - Sheet.VISIBLE))
	_arrange()


func _arrange() -> void:
	_cancel_pointer()
	_stamp += 1
	if _book:
		_targets = Sheet.targets(_pages, _rows.size(), _first, _decision, _editing())
		_show_item()
	queue_redraw()


func _show_item() -> void:
	if not _book or _rows.is_empty():
		return
	var sheathed: bool = _page.get("field") == "sheath" or (_page.page == "style" and _rows[_index].key == "sheath")
	_portrait.present(self, _rows[_index].thing, sheathed)


func _choose(index: int) -> void:
	_on_tab = false
	_index = clampi(index, 0, _rows.size() - 1)
	var offset := clampi(_first, maxi(0, _index - Sheet.VISIBLE + 1), _index)
	if offset != _first:
		_first = offset
		_targets = Sheet.targets(_pages, _rows.size(), _first, false, false)
	_status("")
	_show_item()


func _scroll(delta: int) -> void:
	var first := clampi(_first + delta, 0, maxi(0, _rows.size() - Sheet.VISIBLE))
	var change := first - _first
	_first = first
	_targets = Sheet.targets(_pages, _rows.size(), first, false, false)
	_choose(_index + (change if change != 0 else delta))

func _editing() -> bool:
	return _edit != null


func _begin_edit() -> void:
	_keyboard = {"language": 1 if Binding.Language.current() == "ru" else 0,
		"shift": false, "index": 0, "length": 0}
	_edit = LineEdit.new()
	_edit.name = "Engraving"
	_edit.position = Sheet.FIELD.position
	_edit.size = Sheet.FIELD.size
	_edit.max_length = 24
	_edit.context_menu_enabled = false
	_edit.virtual_keyboard_enabled = false
	_edit.mouse_filter = MOUSE_FILTER_IGNORE
	_edit.text = _page.design.engraving
	_edit.caret_column = _edit.text.length()
	Paper.stationery(_edit, 21)
	_edit.add_theme_stylebox_override("focus", StyleBoxEmpty.new())
	add_child(_edit)
	# MenuPad leaves typing (including WASD) to a focused LineEdit.
	if is_visible_in_tree():
		_edit.grab_focus()
	_edit.text_changed.connect(_typed)
	_typed(_edit.text)


func _end_edit() -> void:
	if _edit:
		_edit.release_focus()
		_edit.free()
		_edit = null
	_keyboard = {}


func _typed(value: String) -> void:
	var thing := Entries.preview_item(_page)
	thing.engraving = value.strip_edges()
	_keyboard.length = value.length()
	var valid := Entries.Bench.valid_engraving(thing.engraving)
	if not valid and _keyboard.index == 39:
		_keyboard.index = 38
	var entry := _pages.row("engraving", Entries.t("Engraving"), "", thing, "paint")
	entry.verb = Entries.t("Keep lettering")
	entry.disabled = not valid
	entry.note = Entries.t("No lettering") if thing.engraving == "" else thing.engraving
	_rows = [entry]
	_index = 0
	_status("" if valid else Entries.t("Remove unsupported characters."), not valid)
	_show_item()


func _use_value(value: String) -> void:
	var saved: Dictionary = _stack.back()
	if _page.page == "socket":
		if value == Entries.OMIT:
			saved.page.picks.erase(_page.field)
		else:
			saved.page.picks[_page.field] = value
	else:
		saved.page.design[_page.field] = value
	_pop()


func _keypad(i: int) -> void:
	_keyboard.index = i
	match i:
		33: _keyboard.language = (_keyboard.language + 1) % 3
		34: _keyboard.shift = not _keyboard.shift
		35: _edit.insert_text_at_caret(" ")
		36: _edit.delete_char_at_caret()
		37:
			_edit.text = _book.signature
			_edit.caret_column = _edit.text.length()
		38: _back()
		39:
			if not _error:
				_use_value(_edit.text.strip_edges())
		_:
			_edit.insert_text_at_caret(Sheet.key_label(i, _keyboard, _book.signature))
			_keyboard.shift = false
	if _edit:
		_typed(_edit.text)
	queue_redraw()


func _type(event: InputEventKey) -> bool:
	if event.alt_pressed or event.ctrl_pressed or event.meta_pressed:
		return false
	var code: int = event.keycode if event.keycode else event.physical_keycode
	if not event.pressed:
		return true
	match code:
		KEY_ESCAPE:
			if not event.echo:
				_back()
		KEY_ENTER, KEY_KP_ENTER:
			if not event.echo and not _error:
				_keypad(39)
		KEY_BACKSPACE: _keypad(36)
		KEY_DELETE:
			_edit.delete_text(_edit.caret_column, mini(_edit.text.length(), _edit.caret_column + 1))
		KEY_LEFT: _edit.caret_column = maxi(0, _edit.caret_column - 1)
		KEY_RIGHT: _edit.caret_column = mini(_edit.caret_column + 1, _edit.text.length())
		KEY_HOME: _edit.caret_column = 0
		KEY_END: _edit.caret_column = _edit.text.length()
		KEY_TAB: _keypad(33)
		_:
			if event.unicode < 32:
				return false
			_edit.insert_text_at_caret(String.chr(event.unicode))
	if _edit:
		_typed(_edit.text)
	return true


func _move_key(cmd: String) -> void:
	var i: int = _keyboard.index
	if cmd == "enter":
		_keypad(i)
		return
	var start := 38 if i >= 38 else 33 if i >= 33 else i - i % 11
	var count := 2 if i >= 38 else 5 if i >= 33 else 11
	match cmd:
		"left", "right":
			i = start + posmod(i - start + (-1 if cmd == "left" else 1), count)
		"up":
			if i >= 38: i = 33 if i == 38 else 37
			elif i >= 33: i = 22 + 2 * (i - 33)
			elif i >= 11: i -= 11
			else: i = 39
		"down":
			if i >= 38: i = 0
			elif i >= 33: i = 38 if i < 35 else 39
			elif i >= 22: i = 33 + mini(4, floori((i - 22) / 2.0))
			else: i += 11
	_keyboard.index = i if i != 39 or not _error else 38
	queue_redraw()


func _back() -> void:
	_cancel_pointer()
	if _decision:
		_decision = false
		_agree = false
		_arrange()
	elif not _stack.is_empty():
		_pop()
	else:
		_remember()
		close_requested.emit()


func _activate() -> void:
	if _decision:
		if _agree:
			_send()
		else:
			_back()
		return
	if _on_tab:
		_on_tab = false
		queue_redraw()
		return
	var entry: Dictionary = _rows[_index]
	if entry.get("disabled", false):
		_status(entry.note, true)
	elif entry.has("go"):
		_open(entry.go)
	elif entry.has("value"):
		_use_value(entry.value)
	elif entry.has("try_sku"):
		try_requested.emit(entry.try_sku)
	elif entry.has("command"):
		_send()
	elif entry.get("back", false):
		_back()


func _navigate(cmd: String) -> void:
	_cancel_pointer()
	if cmd == "back":
		_back()
	elif _editing():
		_move_key(cmd)
	elif cmd == "enter":
		_activate()
	elif _decision:
		if cmd in ["right", "left"]:
			_agree = cmd == "right" and _rows[_index].get("reason", "") == ""
	else:
		match cmd:
			"left", "right": _turn(_tab + (-1 if cmd == "left" else 1), _on_tab)
			"up", "down":
				if _on_tab:
					_on_tab = false
				elif cmd == "up" and _index == 0 and _stack.is_empty():
					_on_tab = true
				else:
					_choose(_index + (-1 if cmd == "up" else 1))
			"previous", "next": _scroll(-Sheet.VISIBLE if cmd == "previous" else Sheet.VISIBLE)
			"first": _choose(0)
			"last": _choose(_rows.size() - 1)
	queue_redraw()


static func _command(event: InputEvent) -> String:
	if event is InputEventKey and not (event.ctrl_pressed or event.alt_pressed or event.meta_pressed):
		for binding: String in ["cancel_ship", "confirm_place", "interact", "previous_item", "next_item",
				"ui_up", "ui_down", "ui_left", "ui_right", "ui_accept", "ui_cancel"]:
			if InputMap.has_action(binding) and event.is_action(binding):
				match binding:
					"cancel_ship", "ui_cancel": return "back"
					"previous_item", "ui_left": return "left"
					"next_item", "ui_right": return "right"
					"ui_up": return "up"
					"ui_down": return "down"
					_: return "enter"
	if event is InputEventAction and event.action == &"interact":
		return "enter"
	return PilotCard._command(event)


func handle_event(event: InputEvent) -> bool:
	if not _book or not visible or (is_inside_tree() and not is_visible_in_tree()):
		return false
	if _pending:
		return true
	if event is InputEventMouse or event is InputEventScreenTouch or event is InputEventScreenDrag:
		return _pointer(event)
	if _editing():
		if event is InputEventKey:
			_cancel_pointer()
			_pad = false
			return _type(event)
		if event is InputEventJoypadButton and event.button_index in [JOY_BUTTON_LEFT_SHOULDER, JOY_BUTTON_RIGHT_SHOULDER]:
			if event.pressed:
				_cancel_pointer()
				_pad = true
				_keypad(33)
			return true
	var cmd := _command(event)
	if cmd == "":
		return false
	if event.is_pressed() and not (event.is_echo() and cmd in ["enter", "back", "left", "right"]):
		_pad = event is InputEventJoypadButton
		_navigate(cmd)
	return true

func _cancel_pointer() -> void:
	_press = ""
	_hot = ""
	_aim = false
	_finger = -1
	_drag = false


func _hit(local: Vector2) -> String:
	for key: String in _targets:
		if _targets[key].has_point(local):
			return key
	return ""


func _click(target: String) -> void:
	if target in ["back", "cancel"]:
		_back()
	elif target == "action":
		_on_tab = false
		if _editing():
			_keypad(39)
		elif _decision:
			if _rows[_index].get("reason", "") == "":
				_send()
		else:
			_activate()
	elif target.begins_with("key/"):
		_keypad(target.get_slice("/", 1).to_int())
	elif target.begins_with("tab/"):
		_turn(target.get_slice("/", 1).to_int())
	elif target.begins_with("row/"):
		var index := target.get_slice("/", 1).to_int()
		var open := index == _index and not _on_tab
		_choose(index)
		# A tap in a list can read or navigate, never commit an action.
		if open and (_rows[index].has("go") or _rows[index].has("value")):
			_activate()
	elif target in ["previous", "next"]:
		_navigate(target)


func _pointer(event: InputEvent) -> bool:
	var touch := event is InputEventScreenTouch or event is InputEventScreenDrag
	if event.device == InputEvent.DEVICE_ID_EMULATION or (touch and event.index < 0):
		return true
	var finger: int = event.index if touch else -2
	if _finger != -1 and (finger != _finger or _device != event.device):
		return true
	var local: Vector2 = get_global_transform_with_canvas().affine_inverse() * event.position
	if not local.is_finite():
		_cancel_pointer()
		queue_redraw()
		return true
	var target := _hit(local)
	var aiming := not touch and event.device == Pointer.DEVICE
	if not touch:
		_pad = aiming
	if target != _hot or _aim != aiming:
		_hot = target
		_aim = aiming
		if _aim and _finger == -1 and target.begins_with("row/"):
			_choose(target.get_slice("/", 1).to_int())
		queue_redraw()
	if event is InputEventMouseMotion or event is InputEventScreenDrag:
		if _finger == finger:
			var delta := local - _origin
			_drag = _drag or delta.length() > 13.0
			if _drag and not _decision and not _editing() and Paper.SHELF.has_point(_origin) \
					and absf(delta.y) > absf(delta.x):
				var step := int(delta.y / 55.0)
				if step:
					_scroll(-step)
					_origin.y += step * 55.0
		return true
	if event is InputEventMouseButton and event.button_index != MOUSE_BUTTON_LEFT:
		if event.pressed and not event.canceled and _finger == -1:
			if event.button_index == MOUSE_BUTTON_RIGHT:
				_back()
			elif not _decision and not _editing() and event.button_index in [MOUSE_BUTTON_WHEEL_UP, MOUSE_BUTTON_WHEEL_DOWN]:
				_scroll(-1 if event.button_index == MOUSE_BUTTON_WHEEL_UP else 1)
				_hot = _hit(local)
		return true
	if event.pressed and not event.canceled:
		if _finger != -1:
			return true
		# MenuPointer posts plain mouse events with no double_click flag.
		# A quick second press over the same Review button must not pay.
		if target == "action":
			if (event.double_tap if touch else event.double_click):
				return true
			if aiming and _decision and _review_at >= 0 and Time.get_ticks_msec() - _review_at < 330:
				return true
		_finger = finger
		_device = event.device
		_press = target
		_origin = local
		_drag = false
	elif _finger == finger:
		var accept: bool = not event.canceled and target != "" and target == _press \
			and not _drag and local.distance_to(_origin) <= 13
		_finger = -1
		_press = ""
		_drag = false
		if touch:
			_hot = ""
		if accept:
			_click(target)
	queue_redraw()
	return true


func _focus() -> String:
	if _pending:
		return ""
	if _aim and _targets.has(_hot) and not (_hot == "action" and _disabled()):
		return _hot
	if _decision:
		return "action" if _agree else "cancel"
	if _editing():
		match _keyboard.index:
			38: return "cancel"
			39: return "action"
		return "key/" + str(_keyboard.index)
	return "tab/" + str(_tab) if _on_tab else "row/" + str(_index)


func _disabled() -> bool:
	return _rows[_index].get("disabled", false) or (_decision and _rows[_index].get("reason", "") != "")


func _verb() -> String:
	if _pending:
		return Entries.t("Saving…")
	if _decision:
		return Entries.t("Unavailable") if _disabled() else Entries.t("Confirm")
	return _rows[_index].verb


func _key_name(id: String, fallback: String) -> String:
	if is_instance_valid(_prompts) and InputMap.has_action(id):
		var value: String = _prompts.glyph(id)
		if value != "":
			return value
	return fallback


func _hints() -> Array:
	var live := is_instance_valid(_prompts)
	var pad: bool = _prompts.legend_pad() if live else _pad
	var accept := "Enter" if _editing() else _key_name("confirm_place", "Enter")
	var cancel := "Esc" if _editing() else _key_name("cancel_ship", "Esc")
	var pair := _key_name("previous_item", "[") + " " + _key_name("next_item", "]")
	if pad:
		accept = _prompts.menu_key(true) if live else "A"
		cancel = _prompts.menu_key(false) if live else "B"
		pair = _prompts.button_name(JOY_BUTTON_LEFT_SHOULDER) + "  " + _prompts.button_name(JOY_BUTTON_RIGHT_SHOULDER) \
			if live else "LB  RB"
	var verb := _verb()
	var choose := Entries.t("Choose")
	var back := Entries.t("Back")
	if _pending:
		return [["…", verb, false]]
	if _aim:
		verb = Entries.t("Click")
	elif _decision and not _agree:
		verb = Entries.t("Cancel")
	elif _on_tab:
		verb = Entries.t("Open")
	elif _editing() and pad:
		if _keyboard.index == 38:
			verb = Entries.t("Cancel")
		elif _keyboard.index != 39:
			verb = Entries.t("Select")
	if _decision:
		return [[accept, verb, pad], ["↔", choose, false], [cancel, back, pad]]
	if _editing():
		return [[accept, verb, pad], [pair if pad else "Tab", Entries.t("Alphabet"), false], [cancel, back, pad]]
	return [[accept, verb, pad], ["↕", choose, false], [pair, Entries.t("Tabs"), false], [cancel, back, pad]]


func layout() -> Dictionary:
	if not _book:
		return {}
	return {"page": _page.page, "heading": _pages.heading(_page), "index": _index, "first": _first,
		"key": _rows[_index].key, "count": _rows.size(), "tab": _tab, "focus": _focus(), "hot": _hot,
		"pressed": _press if not _drag else "", "targets": _targets.duplicate(), "hints": _hints(),
		"revision": _book.revision, "decision": _decision, "editing": _editing(), "pending": _pending > 0,
		"disabled": _disabled(), "verb": _verb(), "keyboard": _keyboard.duplicate(), "message": _message,
		"error": _error}


func _draw() -> void:
	if _book:
		Sheet.paint(self, _pages, layout(), _rows, _portrait.texture)
