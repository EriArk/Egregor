# SPDX-License-Identifier: GPL-3.0-or-later
extends "../intake_folio/composer.gd"
## The intake keyboard fitted inside Page.frame(4, true). MenuPad still
## owns the events. None of the native buttons receives a second click.
const INPUT := Rect2(194, 366, 540, 56)
const STATUS := Rect2(196, 423, 888, 28)
const GRID_TOP := 452
const ENTRY := CANCEL + 1
var _repeat_key := -1
var _selection := []

static func target(i: int) -> Rect2:
	if i == ENTRY:
		return INPUT
	if i == DONE:
		return Rect2(918, 366, 168, 56)
	if i == CANCEL:
		return Rect2(746, 366, 162, 56)
	if i < 0 or i > DONE:
		return Rect2()
	var row := floori(i / 11.0)
	var col := i % 11
	var width := 897.0 / (11 if i < 33 else 4)
	var x := roundf(col * width)
	return Rect2(194 + x, GRID_TOP + row * 54, roundf((col + 1) * width) - x - 5, 50)

func _ready() -> void:
	super._ready()
	field.name = "SpokenName"
	field.position = INPUT.position
	field.size = INPUT.size
	# Keep the first excess character visible. Never silently accept a
	# truncated name after typing the 25th character.
	field.max_length = Draft.LIMIT + 1
	field.placeholder_text = L.t("Your name", "name-reply")
	field.add_theme_font_size_override("font_size", 26)
	field.add_theme_stylebox_override("normal", P.frame(Color("fffef8"), P.SEA, 16, 5, 18, 2))
	for i: int in DONE + 1:
		var button := keys.get_child(i) as Button
		var rect := target(i)
		button.position = rect.position
		button.size = rect.size
	index = DONE

func fit(panel: Control) -> void:
	var factor := maxf(0.001, minf(panel.size.x / P.CANVAS.x, panel.size.y / P.CANVAS.y))
	scale = Vector2.ONE * factor
	position = (panel.size - P.CANVAS * factor) * 0.5

func start(initial: String) -> void:
	super.start(initial)
	if not initial.is_empty():
		field.select_all()
	else:
		index = 0
	edited.connect(_fit_text)
	_fit_text()

func _fit_text() -> void:
	var font := field.get_theme_font("font")
	var px := 26
	while px > 16 and font.get_string_size(field.text, 0, -1, px).x > INPUT.size.x - 38:
		px -= 1
	field.add_theme_font_size_override("font_size", px)

# Talk owns pointer capture, so the ignored LineEdit never receives a
# second GUI event. A tap places the caret in the same fitted font.
func place_caret(x: float) -> void:
	var font := field.get_theme_font("font")
	var px := field.get_theme_font_size("font_size")
	var start_x := INPUT.position.x + field.get_theme_stylebox("normal").content_margin_left
	var before := start_x
	var at := 0
	for i: int in field.text.length():
		var after := start_x + font.get_string_size(field.text.left(i + 1), 0, -1, px).x
		if x < (before + after) * 0.5:
			break
		before = after
		at = i + 1
	field.deselect()
	field.caret_column = at
	field.grab_focus()

func close() -> void:
	if field.is_inside_tree() and field.has_focus():
		field.release_focus()
	field.focus_mode = FOCUS_NONE
	field.editable = false
	hide()
	queue_free()

func _replace_selection() -> bool:
	if not field.has_selection():
		return false
	var first := field.get_selection_from_column()
	var last := field.get_selection_to_column()
	field.deselect()
	field.delete_text(first, last)
	field.caret_column = first
	rejected = false
	return true

func press(i: int) -> void:
	if i < 33 or i == 35 or i == 36:
		if _replace_selection() and i == 36:
			return
	# LinkKeys.refresh() restores its own sizes and selection on every press.
	_selection.clear()
	super.press(i)

func type_key(event: InputEventKey) -> void:
	var code: int = event.keycode if event.keycode else event.physical_keycode
	# Holding Space or Use to open the field must not overwrite the
	# selected suggestion. Only repeat a key first pressed in this editor.
	if event.echo and code != _repeat_key:
		return
	_repeat_key = code
	if event.ctrl_pressed or event.meta_pressed or event.alt_pressed:
		if code == KEY_A and (event.ctrl_pressed or event.meta_pressed):
			field.select_all()
		return
	match code:
		KEY_DELETE, KEY_BACKSPACE:
			if _replace_selection():
				return
		KEY_LEFT, KEY_RIGHT, KEY_HOME, KEY_END:
			if field.has_selection() and code in [KEY_LEFT, KEY_RIGHT]:
				field.caret_column = field.get_selection_from_column() if code == KEY_LEFT else field.get_selection_to_column()
				field.deselect()
				return
			field.deselect()
		KEY_TAB:
			pass
		_:
			if event.unicode < 32:
				return
			_replace_selection()
	super.type_key(event)

func show_selection(selected: int, hot: int, valid: bool) -> void:
	if _selection == [selected, hot, valid]:
		return
	_selection = [selected, hot, valid]
	highlight(key_id(selected), key_id(hot), valid)
	for i: int in DONE + 1:
		var button := keys.get_child(i) as Button
		button.add_theme_font_size_override("font_size", 25 if i < 33 else 22)
