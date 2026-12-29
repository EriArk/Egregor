# SPDX-License-Identifier: GPL-3.0-or-later
extends RefCounted
## Keep global actions intact. Only add private aliases for buttons or
## keys without a named action. Desktop bindings are resolved by context.
const BASE := {"swap":"field_swap","fire":"field_use","aim":"field_aim",
	"previous":"field_prev","next":"field_next"}
const FOOT := {"strike":"foot_strike","heavy":"foot_heavy","reload":"foot_reload"}
const PAD := {"strike":JOY_BUTTON_B,"heavy":JOY_BUTTON_RIGHT_STICK,
	"reload":JOY_BUTTON_X,"dodge":JOY_BUTTON_DPAD_RIGHT,"side":JOY_BUTTON_DPAD_LEFT}
const KEYS := {"strike":KEY_B,"heavy":KEY_H,"reload":KEY_R}
const EXTRA := ["dodge","side"]
const PRESS := .40
const RELEASE := .12
var _revision := -2
var _keys := {}
var _pad := {}
var held := {}
var _neutral := {}
var device := -1


func _add(id: String, code: int, pad: bool) -> String:
	var key := "school_range_%s_%s_%d" % [id,"pad" if pad else "key",code]
	if not InputMap.has_action(key):
		InputMap.add_action(key)
		if pad:
			var button := InputEventJoypadButton.new()
			button.device = -1
			button.button_index = code
			InputMap.action_add_event(key,button)
		else:
			var press := InputEventKey.new()
			press.physical_keycode = code
			InputMap.action_add_event(key,press)
	return key


func sync(bindings) -> void:
	var revision: int = bindings.revision if bindings else -1
	if revision == _revision:
		return
	_revision = revision
	_keys = BASE.duplicate()
	_pad = {"fire":"field_use","aim":"field_aim","swap":"field_swap"}
	for id: String in PAD:
		var key: int = bindings.physical(2,PAD[id]) if bindings else PAD[id]
		_pad[id] = _add(id,key,true)
	for id: String in FOOT:
		_keys[id] = FOOT[id] if InputMap.has_action(FOOT[id]) else _add(id,KEYS[id],false)
	# Respect keys the player has already assigned to other on-foot actions.
	var spare := [KEY_X,KEY_T,KEY_N,KEY_K,KEY_L,KEY_O,KEY_Y,KEY_COMMA,KEY_PERIOD,KEY_SEMICOLON,
		KEY_MINUS,KEY_EQUAL,KEY_5,KEY_6,KEY_7,KEY_8,KEY_9,KEY_0,KEY_F3,KEY_F4,
		KEY_F5,KEY_F6,KEY_F7,KEY_F8,KEY_F9,KEY_F10,KEY_BRACKETLEFT]
	for id: String in EXTRA:
		while not spare.is_empty():
			var code: int = spare.pop_front()
			if bindings and code in bindings.slots[0]:
				continue
			_keys[id] = _add(id,code,false)
			break


static func pad_event(e: InputEvent) -> bool:
	return e is InputEventJoypadButton or e is InputEventJoypadMotion


static func source(e: InputEvent) -> Vector3i:
	if e is InputEventJoypadMotion:
		return Vector3i(1,e.device,e.axis)
	if e is InputEventJoypadButton:
		return Vector3i(2,e.device,e.button_index)
	if e is InputEventMouseButton:
		return Vector3i(3,e.device,e.button_index)
	if e is InputEventKey:
		return Vector3i(4,e.device,e.physical_keycode if e.physical_keycode else e.keycode)
	if e is InputEventScreenTouch:
		return Vector3i(5,e.device,e.index)
	return Vector3i.ZERO


func identify(e: InputEvent) -> String:
	if e is InputEventMouse and e.device == InputEvent.DEVICE_ID_EMULATION:
		return ""
	# Pair a physical release to the press even at exactly zero on a
	# trigger, or if preferences changed while a key was held.
	var captured: Variant = held.find_key(source(e))
	if captured != null:
		return captured
	var map: Dictionary = _pad if pad_event(e) else _keys
	for id: String in map:
		if InputMap.has_action(map[id]) and e.is_action(map[id]):
			return id
	return ""


# -1 is the matching release, 0 a duplicate or an unrelated controller,
# +1 the first press. Trigger noise never restarts an empty magazine.
func edge(id: String, e: InputEvent) -> int:
	var code := source(e)
	var high := e.is_pressed()
	var low := not high
	if e is InputEventJoypadMotion:
		high = e.axis_value >= PRESS
		low = e.axis_value <= RELEASE
	if _neutral.has(code):
		if low:
			_neutral.erase(code)
		return 0
	if held.has(id):
		if held[id] != code or not low:
			return 0
		held.erase(id)
		return -1
	if not high or e.is_echo():
		return 0
	if pad_event(e):
		for other: Vector3i in held.values():
			if other.x in [1,2] and other.y != e.device:
				return 0
		device = e.device
	elif held.is_empty():
		device = -1
	held[id] = code
	return 1


func cancel() -> void:
	for code: Vector3i in held.values():
		if code.x == 1:
			_neutral[code] = true
	held.clear()
	device = -1


func wait_for_release() -> void:
	for pad: int in Input.get_connected_joypads():
		for axis: int in [JOY_AXIS_TRIGGER_LEFT,JOY_AXIS_TRIGGER_RIGHT]:
			if Input.get_joy_axis(pad,axis) > RELEASE:
				_neutral[Vector3i(1,pad,axis)] = true


func neutral() -> void:
	for code: Vector3i in _neutral.keys():
		if code.y not in Input.get_connected_joypads() or Input.get_joy_axis(code.y,code.z) <= RELEASE:
			_neutral.erase(code)


func glyph(prompts, id: String) -> String:
	var map: Dictionary = _pad if prompts.gamepad else _keys
	if not map.has(id) or not InputMap.has_action(map[id]):
		return ""
	var label := ""
	for event in InputMap.action_get_events(map[id]):
		if prompts.gamepad:
			if event is InputEventJoypadMotion:
				return prompts.trigger(event.axis == JOY_AXIS_TRIGGER_LEFT)
			if event is InputEventJoypadButton:
				return prompts.button_name(event.button_index)
		elif event is InputEventMouseButton:
			return {1:"LMB",2:"RMB",3:"MMB"}.get(event.button_index,"M%d" % event.button_index)
		elif event is InputEventKey:
			label = OS.get_keycode_string(event.physical_keycode if event.physical_keycode else event.keycode)
	return label
