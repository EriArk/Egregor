# SPDX-License-Identifier: GPL-3.0-or-later
extends Control
## Mounted by Day.desk. MenuPad has already remapped the face buttons.
## Only a release on the original target may act. Dragging moves the blue
## sheet but cannot inspect it, even when the gesture ends over the action.
const Story = preload("story.gd")
const Paper = preload("spread.gd")
const Pointer = preload("../menu_pointer.gd")
const PassBook = preload("../pilot_card/folio.gd")
const P = Paper.P
const Survey = Paper.Survey
const SLOP := 13.

signal close_requested()
signal stay_requested(visit: Story.Visit)
signal lab_requested(visit: Story.Visit)

var _story: Story
var _page := {}
var _targets := {}
var _prompts
var _aim := false
var _pad := false
var _tabs := false
var _hot := ""
var _finger := -1
var _device := 0
var _press := ""
var _start := Vector2.ZERO
var _start_index := 0
var _drag := false
var _hand := Vector2.INF
var _shown := false
var _stay_sent := false


func _init() -> void:
	size = P.CANVAS
	mouse_filter = MOUSE_FILTER_IGNORE
	focus_mode = FOCUS_NONE
	visibility_changed.connect(_visibility)


func _visibility() -> void:
	if not visible:
		clear_profile()
	else:
		queue_redraw()


func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_FOCUS_OUT:
		_cancel()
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
	_cancel()
	scale = Vector2.ONE*maxf(.001,minf(area.x/size.x,area.y/size.y))
	position = (area-size*scale)*.5
	queue_redraw()


func bind_models(day, id: String) -> bool:
	clear_profile()
	var scene := Story.new()
	if not scene.open(day,id):
		return false
	_story = scene
	_arrange()
	return true


func clear_profile() -> void:
	_cancel()
	_story = null
	_shown = false
	_stay_sent = false
	_page = {}
	_targets = {}
	_tabs = false
	queue_redraw()


func _arrange() -> void:
	_page = _story.page()
	_targets = Paper.targets(_page)
	_shown = false
	queue_redraw()


func return_to_records() -> bool:
	if not _story or _story.visit.key != Story.Visit.CHART or _story.choices().size() < 2:
		return false
	_choose(1)
	return _story.field_page()


func lab_unavailable() -> void:
	_page.caption = Story.Visit.t("No chart for the biostation.")
	_page.failed = true
	queue_redraw()


func input_surface() -> String:
	if _page.has("survey"):
		return "records/tabs" if _tabs else "records"
	return _page.get("scene","") + ("/tabs" if _tabs else "")


func _focus() -> String:
	if _aim:
		return _hot
	return "tab/"+str(_story.index) if _tabs else "action"


func _hints() -> Array:
	var prompt := is_instance_valid(_prompts)
	var pad: bool = _prompts.legend_pad() if prompt else _pad
	var enter: String = _prompts.menu_key(true) if pad and prompt else ("A" if pad else "Enter")
	var esc: String = _prompts.menu_key(false) if pad and prompt else ("B" if pad else "Esc")
	var action: String = Paper.book("Click") if _aim else Paper.book("Open") if _tabs else _page.verb
	var hints := [[enter,action,pad]]
	if not _page.tabs.is_empty():
		var pair := "← →"
		if pad:
			pair = _prompts.glyph("tab_pair") if prompt and _prompts.gamepad else "LB  RB"
			if prompt and not _prompts.gamepad:
				pair = _prompts.button_name(JOY_BUTTON_LEFT_SHOULDER)+"  "+_prompts.button_name(JOY_BUTTON_RIGHT_SHOULDER)
		hints.append([pair,Paper.book("Choose"),false])
	hints.append([esc,Paper.book("Back"),pad])
	return hints


func layout() -> Dictionary:
	if not _story:
		return {}
	return _page.merged({"page":input_surface(),"targets":_targets.duplicate(),"focus":_focus(),
			"hot":_hot,"pressed":_press,"hand":_hand,"hints":_hints()})


func _draw() -> void:
	if _story:
		Paper.paint(self,layout())
		_shown = true


func offered(visit: Story.Visit) -> bool:
	return _story != null and _story.visit == visit and _stay_sent and _page.after_rest and _story.index == 1


func _leave() -> void:
	clear_profile()
	close_requested.emit()


func _choose(index: int) -> void:
	if _story.choices().is_empty():
		return
	var before := _story.index
	_story.select(index)
	if _story.index != before:
		_arrange()


func _navigate(command: String) -> void:
	_cancel()
	match command:
		"back":
			if _story.scene in ["roof","yard"]:
				_story.act()
				_arrange()
			elif _tabs and not _page.after_rest:
				_tabs = false
			else:
				_leave()
				return
		"enter":
			if _tabs:
				_tabs = false
			elif _shown:
				if _story.field_page():
					lab_requested.emit(_story.visit)
					return
				if _page.after_rest and _story.index == 1:
					# Desk owns the visit check and teardown, possibly during emit.
					if not _stay_sent:
						_stay_sent = true
						stay_requested.emit(_story.visit)
					return
				if _story.act():
					_leave()
					return
				_arrange()
		"left","previous": _choose(_story.index-1)
		"right","next": _choose(_story.index+1)
		"first": _choose(0)
		"last": _choose(-1)
		"up": _tabs = not _story.choices().is_empty()
		"down": _tabs = false
	queue_redraw()


func handle_event(e: InputEvent) -> bool:
	if not _story or not is_visible_in_tree():
		return false
	if not _story.visit.current():
		_leave()
		return true
	if e is InputEventMouse or e is InputEventScreenTouch or e is InputEventScreenDrag:
		return _pointer(e)
	var command := PassBook._command(e)
	if command.is_empty():
		return false
	if e.is_pressed() and not e.is_echo():
		_pad = e is InputEventJoypadButton
		_navigate(command)
	return true


func _cancel() -> void:
	if _story and _press == "tracing" and _drag:
		_choose(_start_index)
	_finger = -1
	_hot = ""
	_press = ""
	_drag = false
	_hand = Vector2.INF
	_aim = false


func _hit(point: Vector2) -> String:
	for key: String in _targets:
		if _targets[key].has_point(point):
			return key
	return ""


func _locate(at: Vector2) -> void:
	var p := at-P.CATALOGUE.position
	var radius := 22.
	var nearest := _story.index
	for i in Story.MARKS.size():
		var dist := Survey.point(i,_story.index).distance_to(p)
		if dist < radius:
			radius = dist
			nearest = i
	_choose(nearest)


func _pointer(e: InputEvent) -> bool:
	var touch := e is InputEventScreenTouch or e is InputEventScreenDrag
	if e.device == InputEvent.DEVICE_ID_EMULATION or touch and e.index < 0:
		return true
	var finger: int = e.index if touch else -2
	if _finger != -1 and (_finger != finger or _device != e.device):
		return true
	var point: Vector2 = get_global_transform_with_canvas().affine_inverse()*e.position
	if not point.is_finite():
		_cancel()
		queue_redraw()
		return true
	_aim = not touch and e.device == Pointer.DEVICE
	_pad = _aim
	_hot = _hit(point)
	queue_redraw()
	if e is InputEventMouseMotion or e is InputEventScreenDrag:
		if finger == _finger and point.distance_to(_start) > SLOP:
			_drag = true
		if _drag and _press == "bread":
			_hand = (point-P.CATALOGUE.position).clamp(Vector2(42,64),P.CATALOGUE.size-Vector2(42,64))
		if _drag and _press == "tracing":
			var delta := point-_start
			_choose(Survey.closest(Story.offset(_start_index)*Survey.SCALE+delta))
		return true
	if e is InputEventMouseButton and e.button_index != MOUSE_BUTTON_LEFT:
		if e.pressed and _finger == -1 and not e.canceled:
			match e.button_index:
				MOUSE_BUTTON_RIGHT: _navigate("back")
				MOUSE_BUTTON_WHEEL_UP: _navigate("left")
				MOUSE_BUTTON_WHEEL_DOWN: _navigate("right")
				_: return false
		return true
	if e.pressed and not e.canceled:
		if _finger != -1 or (e.double_tap if touch else e.double_click):
			return true
		_finger = finger
		_device = e.device
		_start = point
		_start_index = _story.index
		_press = _hot
		_drag = false
	elif _finger == finger:
		if e.canceled:
			_cancel()
			return true
		var click := not _drag and _press == _hot and _start.distance_to(point) <= SLOP
		# Dropping a torn piece into the broth is the same action as Dip and eat.
		# A cancelled gesture or a drop on the button itself is never enough.
		var dip := _hand.is_finite() and _press == "bread" and \
				(point-P.CATALOGUE.position).distance_to(Paper.Plates.BOWL) <= Paper.Plates.BROTH
		_hand = Vector2.INF
		var key := _press
		_finger = -1
		_press = ""
		_drag = false
		if touch:
			_hot = ""
		if dip:
			_tabs = false
			_navigate("enter")
		elif click:
			_tabs = false
			match key.get_slice("/",0):
				"tab": _choose(key.get_slice("/",1).to_int())
				"action": _navigate("enter")
				"back": _navigate("back")
				"tracing": _locate(point)
	return true
