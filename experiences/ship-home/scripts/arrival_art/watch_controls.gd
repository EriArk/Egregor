# SPDX-License-Identifier: GPL-3.0-or-later
extends Control
## The owner routes the whole shot here. Only a request to cut returns true.
## No viewport input hook, playback, game clock or persistent state of our own.
const Strip = preload("watch_controls_strip.gd")
const Activity = preload("../activity_paper.gd")
const Preferences = preload("../ship_preferences.gd")
const L = preload("../game_language.gd")
const VOLUME := "Game volume"
const SUBTITLES := "Subtitles"
# Half-open intervals match the two voice poses in watch_cast.gd.
const CUES := [
	[29.8, 32.24, "Ves", "Orri, the ring’s lit. All clear down here."],
	[32.72, 35.86, "Orri", "I see it, Ves. Bring them to me when they wake up."]
]

var _ship
var _prompts
var _press := Activity.Press.new()
var _hot := -1
var _arrival := false
var _skipped := false
var _local_text := true
var _gain := 0
var _forced := false
var _subtitles := true
var _elapsed := 0.
var _error_end := 0.
var _cue := -1
var _language := ""

func _init() -> void:
	size = Strip.P.CANVAS
	mouse_filter = MOUSE_FILTER_IGNORE
	focus_mode = FOCUS_NONE
	visibility_changed.connect(_cancel)
	hide()

func _enter_tree() -> void:
	get_viewport().size_changed.connect(_fit)
	_fit()

func _exit_tree() -> void:
	get_viewport().size_changed.disconnect(_fit)
	_cancel()

func _fit() -> void:
	_cancel()
	var area := get_viewport_rect().size
	scale = Vector2.ONE * maxf(.001, minf(area.x / size.x, area.y / size.y))
	position = (area - size * scale) * .5

func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_FOCUS_OUT:
		_cancel()

func _cancel() -> void:
	_press.reset()
	_hot = -1
	queue_redraw()

func bind(h) -> void:
	finish()
	_ship = h
	_prompts = h.get("prompts")
	if is_instance_valid(_prompts) and _prompts.has_signal("device_changed"):
		_prompts.device_changed.connect(queue_redraw)
	_local_text = bool(h.preferences.values.get(SUBTITLES, true))
	_arrival = false
	_skipped = false
	show()
	at(0., false)

func finish() -> void:
	hide()
	_cancel()
	if is_instance_valid(_prompts) and _prompts.has_signal("device_changed") \
			and _prompts.device_changed.is_connected(queue_redraw):
		_prompts.device_changed.disconnect(queue_redraw)
	_prompts = null
	_ship = null
	_cue = -1
	_error_end = 0.

func _window(seconds: float) -> int:
	for i in CUES.size():
		if seconds >= CUES[i][0] and seconds < CUES[i][1]:
			return i
	return -1

# Speech can read this even with text switched off, before bind or while seeking.
func caption(at: float) -> Dictionary:
	var index := _window(at)
	if index < 0:
		return {}
	var row: Array = CUES[index]
	return {"speaker": L.t(row[2], "academy-day-talk"), "text": L.t(row[3], "watch-controls")}

func at(elapsed: float, arrival: bool) -> void:
	if not is_instance_valid(_ship):
		return
	if arrival != _arrival:
		_cancel()
		_arrival = arrival
		_skipped = false
		_error_end = 0.
		show()
	if _skipped:
		return
	_elapsed = elapsed
	var cue := -1 if arrival else _window(elapsed)
	var language := L.current()
	if cue != _cue or language != _language or (_error_end > 0. and elapsed >= _error_end):
		_cue = cue
		_language = language
		if elapsed >= _error_end:
			_error_end = 0.
		queue_redraw()
	if not arrival:
		_sync()

func _sync() -> void:
	var values: Dictionary = _ship.preferences.values
	var gain := int(values.get(VOLUME, 0))
	# Do not overwrite a deliberate Off when a voice channel goes silent.
	var forced := gain <= 0 or AudioServer.is_bus_mute(0) \
			or int(values.get("Character voices", 100)) <= 0 or int(values.get("Effects", 100)) <= 0
	var chosen := _local_text
	if Preferences.OPTIONS.has(SUBTITLES) and values.get(SUBTITLES) is bool:
		chosen = values[SUBTITLES]
	var enabled := forced or chosen
	if gain != _gain or forced != _forced or enabled != _subtitles:
		_gain = gain
		_forced = forced
		_subtitles = enabled
		queue_redraw()

func _activate(action: int) -> bool:
	if action == Strip.SKIP:
		_skipped = true
		hide()
		return true
	if _arrival or action < 0:
		return false
	_sync()
	var prefs = _ship.preferences
	var error: Error = OK
	if action == Strip.TEXT:
		if _forced:
			return false
		# Use the common option when registered. Older installations only
		# remember the choice for this viewing, never add a field to a save.
		if Preferences.OPTIONS.has(SUBTITLES) and prefs.values.get(SUBTITLES) is bool:
			error = prefs.change(_ship, SUBTITLES, 1)
		else:
			_local_text = not _local_text
	else:
		var levels := Preferences.choices(VOLUME)
		var index := levels.find(prefs.values.get(VOLUME))
		var delta := -1 if action == Strip.QUIETER else 1
		# Preferences.change cycles. Neither end of a volume control should.
		if index < 0 or index + delta < 0 or index + delta >= levels.size():
			return false
		error = prefs.change(_ship, VOLUME, delta)
	_error_end = _elapsed + 3. if error != OK else 0.
	_sync()
	queue_redraw()
	return false

func _shortcut(e: InputEvent) -> int:
	if e is InputEventJoypadButton:
		match e.button_index:
			JOY_BUTTON_DPAD_LEFT, JOY_BUTTON_LEFT_SHOULDER: return Strip.QUIETER
			JOY_BUTTON_DPAD_RIGHT, JOY_BUTTON_RIGHT_SHOULDER: return Strip.LOUDER
			JOY_BUTTON_X: return Strip.TEXT
			JOY_BUTTON_A, JOY_BUTTON_B:
				# Day normally receives raw buttons. MenuPad already swapped
				# the pair when dispatching a logical confirm.
				var nav = _ship.get("menu_nav")
				if is_instance_valid(_prompts) and not (nav and nav.dispatching):
					return Strip.SKIP if _prompts.button_name(e.button_index) == _prompts.menu_key(true) else -1
				return Strip.SKIP if e.button_index == JOY_BUTTON_B else -1
	elif e is InputEventKey:
		if e.alt_pressed or e.ctrl_pressed or e.meta_pressed:
			return -1
		var key: int = e.keycode if e.keycode else e.physical_keycode
		match key:
			KEY_LEFT: return Strip.QUIETER
			KEY_RIGHT: return Strip.LOUDER
			KEY_ENTER, KEY_KP_ENTER, KEY_SPACE, KEY_ESCAPE: return Strip.SKIP
		if key == KEY_C or e.physical_keycode == KEY_C:
			return Strip.TEXT
	elif e is InputEventAction:
		match String(e.action):
			"ui_left", "previous_item": return Strip.QUIETER
			"ui_right", "next_item": return Strip.LOUDER
			"ui_accept", "confirm_place", "ui_cancel", "cancel_ship": return Strip.SKIP
	return -1

func _pointer(e: InputEvent) -> bool:
	var touch := e is InputEventScreenTouch or e is InputEventScreenDrag
	if e.device == InputEvent.DEVICE_ID_EMULATION or (touch and e.index < 0):
		return false
	if e is InputEventMouseButton and e.button_index != MOUSE_BUTTON_LEFT:
		return false
	if _press.active and _press.contact != Vector2i(e.device, e.index if touch else -1):
		return false
	var point: Vector2 = get_global_transform_with_canvas().affine_inverse() * e.position
	var hit := Strip.hit(point, _arrival)
	if hit == Strip.SKIP and ((e is InputEventMouseButton and e.double_click) \
			or (e is InputEventScreenTouch and e.double_tap)):
		hit = -1
	var hot := -1 if touch else hit
	var prior := _press.target
	var clicked := _press.click(e, hit)
	if hot != _hot or prior != _press.target:
		_hot = hot
		queue_redraw()
	return _activate(hit) if clicked else false

func handle(event: InputEvent) -> bool:
	if not is_instance_valid(_ship) or _skipped or not visible or (is_inside_tree() and not is_visible_in_tree()):
		return false
	if event is InputEventMouse or event is InputEventScreenTouch or event is InputEventScreenDrag:
		return _pointer(event)
	if not event.is_pressed() or event.is_echo():
		return false
	var action := _shortcut(event)
	if action < 0 or (_arrival and action != Strip.SKIP):
		return false
	_cancel()
	return _activate(action)

func _draw() -> void:
	if is_instance_valid(_ship) and not _skipped:
		Strip.paint(self, _prompts, _arrival, _gain, _subtitles, _forced,
				caption(_elapsed) if _cue >= 0 else {}, _hot, _press.target, _error_end > 0.)
