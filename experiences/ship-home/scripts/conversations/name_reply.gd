# SPDX-License-Identifier: GPL-3.0-or-later
extends RefCounted
## A single, optional last-page reply. The account suggestion is only a
## starting value. Only the caller can commit the exact name shown here.
const Page = preload("page.gd")
const Paper = Page.Paper
const Editor = preload("name_reply_keys.gd")
const Draft = Editor.Draft
const Pointer = preload("../menu_pointer.gd")
const EDIT := 0
const CONFIRM := 1
const MEMORY := 2
const LEAVE := 3
const ROWS := [
	Rect2(196, 546, 582, 58), Rect2(790, 546, 294, 58),
	Rect2(196, 612, 582, 54), Rect2(790, 612, 294, 54)
]
var editor: Editor
var pending := false
var _profile := ""
var _submit: Callable
var _memory := ""
var _answering := false
var _value := ""
var error := ""
var _last_tap := Vector2.INF
var _until := 0

static func t(text: String) -> String:
	return Page.L.t(text, "name-reply")

static func issue(text: String, profile: String) -> String:
	if Draft.trim(text).is_empty():
		return t("Enter a name.")
	if text.length() > Draft.LIMIT:
		return t("Use at most %d characters.") % Draft.LIMIT
	if text == profile or text == Draft.Passport.label(profile):
		return t("Your profile ID can’t be your name. Pick another one.")
	if Draft.trim(text) != text or text.contains("  "):
		return t("Leave just one space between words, none at either end.")
	if not Draft.valid(text):
		return t("Use visible characters. Leave out square and angle brackets.")
	return ""

func _init(options: Dictionary, profile: String) -> void:
	_profile = profile
	_submit = options.submit
	_memory = options.memory.strip_edges()
	var suggestion: String = options.suggestion
	if issue(suggestion, profile).is_empty():
		_value = suggestion

func area(i: int) -> Rect2:
	if editor:
		return Editor.target(i)
	return ROWS[i] if i >= 0 and i < ROWS.size() else Rect2()

func hint() -> String:
	if error != "":
		return error
	return t("Select your name to change it.") if _value != "" else ""

func hit(at: Vector2) -> int:
	for i: int in (Editor.ENTRY + 1 if editor else ROWS.size()):
		if area(i).has_point(at):
			return i
	return -1

func protect(at: Vector2) -> void:
	# Two plain taps at the same spot may straddle a page, a keyboard or
	# a rejected save. MenuPointer need not flag the second as a double.
	_last_tap = at
	_until = Time.get_ticks_msec() + 300

func ignore_tap(at: Vector2, target: int, repeated: bool) -> bool:
	if Time.get_ticks_msec() < _until and at.distance_squared_to(_last_tap) <= 676.0:
		return true
	# Repeated letters and erasing are ordinary typing.
	return repeated and (not editor or target >= Editor.DONE)

func _problem() -> String:
	if editor.rejected:
		return t("Use at most %d characters.") % Draft.LIMIT if editor.field.text.length() >= Draft.LIMIT \
			else t("Use visible characters. Leave out square and angle brackets.")
	return issue(editor.field.text, _profile)

func _stop_edit() -> void:
	if editor:
		editor.close()
		editor = null

func dismiss() -> void:
	_stop_edit()
	_submit = Callable()
	_profile = ""
	_value = ""
	_memory = ""

func cancel_edit(panel) -> void:
	if editor:
		_stop_edit()
		panel.cursor = EDIT
		panel.stamp += 1
		panel._cancel()

func _key(panel, i: int) -> void:
	if i == Editor.CANCEL or i == Page.BACK:
		cancel_edit(panel)
	elif i == Editor.ENTRY:
		editor.place_caret(panel._start.x)
	elif i == Editor.DONE:
		if _problem().is_empty():
			_value = editor.field.text
			error = ""
			cancel_edit(panel)
	elif i >= 0 and i < Editor.DONE:
		editor.index = i
		editor.press(i)
		panel.cursor = i

# True means that the owner has already accepted and saved this value.
# Talk checks the very same conversation is still live before finishing.
func activate(panel, target: int) -> bool:
	if pending:
		return false
	if editor:
		_key(panel, target)
		return false
	match target:
		Page.BACK, LEAVE:
			panel.interrupt()
		EDIT:
			editor = Editor.new()
			editor.fit(panel)
			panel.add_child(editor)
			editor.start(_value)
			editor.edited.connect(panel.queue_redraw)
			panel.cursor = editor.index
			panel.stamp += 1
		MEMORY:
			_answering = not _answering
			# Read the alternate line through the existing speaker and
			# reveal clock. The authored pages and the draft stay intact.
			panel.page.restate(_memory if _answering else panel.page.pages.back(), panel.ship.preferences.values)
			panel.cursor = EDIT
			panel.stamp += 1
		CONFIRM:
			panel.cursor = EDIT
			panel.stamp += 1
			error = issue(_value, _profile)
			if not error.is_empty():
				return false
			pending = true
			var saved: Variant = _submit.call(_value) if _submit.is_valid() else false
			if saved is bool and saved:
				return true
			pending = false
			error = t("Could not save your name. Try again.")
	return false

func handle(panel, e: InputEvent) -> void:
	if pending or e is InputEventJoypadMotion or not e.is_pressed():
		return
	if e.is_echo() and not (editor and e is InputEventKey):
		return
	panel._cancel()
	# Physical letters (including the configured Use and Pause keys)
	# belong exclusively to the focused field.
	if editor and e is InputEventKey:
		var code: int = e.keycode if e.keycode else e.physical_keycode
		match code:
			KEY_ESCAPE, KEY_ENTER, KEY_KP_ENTER:
				if not e.echo:
					_key(panel, Editor.CANCEL if code == KEY_ESCAPE else Editor.DONE)
			_:
				editor.type_key(e)
		return
	if e.is_action_pressed("ui_cancel") or e.is_action_pressed("cancel_ship") or e.is_action_pressed("pause_ship"):
		panel._activate(Page.BACK)
		return
	if editor and e is InputEventJoypadButton:
		match e.button_index:
			JOY_BUTTON_LEFT_SHOULDER, JOY_BUTTON_RIGHT_SHOULDER:
				editor.press(33)
				return
			JOY_BUTTON_X, JOY_BUTTON_Y:
				editor.press(36 if e.button_index == JOY_BUTTON_X else 35)
				return
	if e.is_action_pressed("ui_accept") or e.is_action_pressed("interact") or e.is_action_pressed("field_interact"):
		panel._activate(panel.cursor)
		return
	if e is InputEventKey and e.keycode == KEY_TAB:
		panel.cursor = posmod(panel.cursor + (-1 if e.shift_pressed else 1), ROWS.size())
		return
	for direction: String in ["left", "right", "up", "down"]:
		if not e.is_action_pressed("ui_" + direction):
			continue
		if editor:
			editor.move(direction)
			panel.cursor = editor.index
		else:
			panel.cursor ^= 1 if direction in ["left", "right"] else 2
		return

static func _button(panel: Control, rect: Rect2, text: String, primary: bool, focus: bool, hot: bool, down: bool) -> void:
	var ink := Paper.command(panel, rect, primary, focus, hot, down)
	Paper.print_at(panel, rect.position + Vector2(16, rect.size.y * 0.5 + 8), text,
		rect.size.x - 32, 24, ink, HORIZONTAL_ALIGNMENT_CENTER)

func paint(panel: Control, selected: int, hot: int, pressed: int) -> void:
	var focus := hot if Pointer.steering() else selected
	if editor:
		# Keep the usual name tag, framing and portrait. Just the inner
		# writing area replaces the fully revealed question while typing.
		panel.draw_rect(Rect2(184, 364, 912, 299), Color("fffbed"))
		var problem := _problem()
		var count := "%d / %d" % [editor.field.text.length(), Draft.LIMIT]
		Paper.print_at(panel, Editor.STATUS.position + Vector2(0, 21),
			problem if problem != "" else t("Choose Done to return to your reply."), Editor.STATUS.size.x - 114,
			20, Paper.ROSE if problem != "" else Paper.MUTED)
		Paper.print_at(panel, Editor.STATUS.position + Vector2(Editor.STATUS.size.x - 110, 21),
			count, 110, 20, Paper.HEAD, HORIZONTAL_ALIGNMENT_RIGHT)
		_button(panel, area(Editor.CANCEL), t("Cancel"), false,
			focus == Editor.CANCEL, hot == Editor.CANCEL, pressed == Editor.CANCEL)
		editor.show_selection(focus, hot, problem.is_empty())
		return
	var rect := area(EDIT)
	var skin := Paper.row_skin(selected == EDIT, focus == EDIT, false, false, 21)
	if hot == EDIT:
		skin.bg_color = Paper.FERN
	panel.draw_style_box(skin, rect)
	var icon := rect.position + Vector2(34, 29)
	panel.draw_circle(icon, 21, Paper.CREAM, true, -1, true)
	Paper.Icons.draw(panel, "user", icon, 26, Paper.HEAD)
	Paper.print_at(panel, rect.position + Vector2(68, 38), _value if _value != "" else t("Your name"),
		rect.size.x - 130, 27, Paper.INK if _value != "" else Paper.MUTED, HORIZONTAL_ALIGNMENT_LEFT, 900)
	Paper.Icons.draw(panel, "next", rect.end - Vector2(30, 29), 22, Paper.HEAD)
	_button(panel, area(CONFIRM), t("Confirm"), true, focus == CONFIRM, hot == CONFIRM, pressed == CONFIRM)
	_button(panel, area(MEMORY), t("Ask me again") if _answering else t("What if I can’t remember my name?"),
		false, focus == MEMORY, hot == MEMORY, pressed == MEMORY)
	_button(panel, area(LEAVE), t("Leave"), false, focus == LEAVE, hot == LEAVE, pressed == LEAVE)
