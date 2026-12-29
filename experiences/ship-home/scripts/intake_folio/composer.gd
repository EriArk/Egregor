# SPDX-License-Identifier: GPL-3.0-or-later
extends Control
## The same LineEdit and keyboard as Pilot. Only the host dispatches events.
## The last stock key (Done) occupies the book's usual action rectangle.
const Keys = preload("../link_keys.gd")
const P = preload("../world_paper.gd")
const L = preload("../game_language.gd")
const Draft = preload("draft.gd")
const FIELD := Rect2(P.CATALOGUE.position, Vector2(P.CATALOGUE.size.x, 52))
const GRID := Rect2(P.CATALOGUE.position + Vector2(0, 64), P.CATALOGUE.size - Vector2(0, 64))
const DONE := 37
const CANCEL := 38
signal edited()
var field := LineEdit.new()
var keys := Keys.new()
var index := 0
var rejected := false
var _last := ""


static func key_id(i: int) -> String:
	if i == DONE:
		return "action"
	if i == CANCEL:
		return "cancel"
	return "key/" + str(i)


static func area(i: int) -> Rect2:
	if i == DONE:
		return P.ACTION
	if i == CANCEL:
		return P.DECISION
	var col := i % 11 if i < 33 else i - 33
	var row := floori(i / 11.0)
	var unit := (GRID.size.x + 5.0) / (11 if i < 33 else 4)
	return Rect2(GRID.position + Vector2(roundf(unit * col), row * 58),
		Vector2(roundf(unit * (col + 1)) - roundf(unit * col) - 5, 54))


func _ready() -> void:
	mouse_filter = MOUSE_FILTER_IGNORE
	size = P.CANVAS
	field.name = "PilotDraft"
	field.position = FIELD.position
	field.size = FIELD.size
	field.max_length = Draft.LIMIT
	field.context_menu_enabled = false
	field.virtual_keyboard_enabled = false
	field.mouse_filter = MOUSE_FILTER_IGNORE
	P.stationery(field, 23)
	field.add_theme_stylebox_override("focus", StyleBoxEmpty.new())
	add_child(field)
	keys.field = field
	keys.mouse_filter = MOUSE_FILTER_IGNORE
	keys.page = 1 if L.current() == "ru" else 0
	add_child(keys)
	keys.size = size
	for i in DONE + 1:
		var button := keys.get_child(i) as Button
		button.mouse_filter = MOUSE_FILTER_IGNORE
		button.focus_mode = FOCUS_NONE
		button.position = area(i).position
		button.size = area(i).size
		button.clip_text = true
		button.add_theme_font_size_override("font_size", 23 if i < 33 or i == DONE else 19)
	keys.show_keys()
	field.grab_focus()
	field.text_changed.connect(_changed)
	field.text_change_rejected.connect(_rejected)


func start(initial: String) -> void:
	_last = initial
	field.text = initial
	field.caret_column = initial.length()


func _rejected(_rest: String) -> void:
	rejected = true
	edited.emit()


func _changed(text: String) -> void:
	# Reject control characters before they can affect the displayed draft.
	rejected = Draft._controls.search(text) != null
	if rejected:
		var at := field.caret_column
		field.text = _last
		field.caret_column = clampi(at - 1, 0, _last.length())
	else:
		_last = text
	edited.emit()


func value() -> String:
	return Draft.trim(field.text)


func highlight(focus: String, hot: String, valid: bool) -> void:
	for i in DONE + 1:
		var button := keys.get_child(i) as Button
		var id := key_id(i)
		if i == DONE:
			button.disabled = not valid
			P.command_button(button, true, focus == id and valid)
			continue
		var selected := focus == id
		var skin := P.row_skin(selected or (keys.shift and i == 34), selected, false, false, 13)
		if hot == id and not selected:
			skin.bg_color = P.FERN
		button.add_theme_stylebox_override("normal", skin)


func move(command: String) -> void:
	var i := index
	if i >= DONE:
		if command in ["left", "right"]:
			index = CANCEL if command == "left" else DONE
		elif command == "up":
			index = 36 if i == DONE else 33
		else:
			index = 10 if i == DONE else 0
	elif command in ["left", "right"]:
		var width := 11 if i < 33 else 4
		var first := i - i % 11 if i < 33 else 33
		index = first + posmod(i - first + (-1 if command == "left" else 1), width)
	elif command == "up":
		if i < 11:
			index = CANCEL if i < 6 else DONE
		else:
			index = i - 11 if i < 33 else 23 + (i - 33) * 3
	elif command == "down":
		if i < 22:
			index = i + 11
		elif i < 33:
			index = 33 + floori((i - 22) * 4.0 / 11.0)
		else:
			index = CANCEL if i < 35 else DONE


func press(i: int) -> void:
	if i < 0 or i >= DONE:
		return
	rejected = false
	keys.cursor = i
	keys.press(i)


func type_key(event: InputEventKey) -> void:
	var code: int = event.keycode if event.keycode else event.physical_keycode
	if event.alt_pressed or event.meta_pressed or event.ctrl_pressed:
		return
	rejected = false
	match code:
		KEY_BACKSPACE: press(36)
		KEY_DELETE:
			field.delete_text(field.caret_column, mini(field.text.length(), field.caret_column + 1))
		KEY_LEFT: field.caret_column = maxi(0, field.caret_column - 1)
		KEY_RIGHT: field.caret_column = mini(field.text.length(), field.caret_column + 1)
		KEY_HOME: field.caret_column = 0
		KEY_END: field.caret_column = field.text.length()
		KEY_TAB:
			if not event.echo:
				press(33)
		_:
			if event.unicode > 0:
				field.insert_text_at_caret(String.chr(event.unicode))
