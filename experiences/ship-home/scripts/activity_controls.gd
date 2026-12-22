# SPDX-License-Identifier: GPL-3.0-or-later
extends RefCounted
## Activity-local aliases. Never modify global menu navigation or pad actions.
static func key(e:InputEvent) -> int:
 if not e is InputEventKey:return KEY_NONE
 return e.physical_keycode if e.physical_keycode else e.keycode

static func mouse(e:InputEvent,button:int) -> bool:
 return e is InputEventMouseButton and e.button_index==button and e.pressed

static func primary(e:InputEvent,down:=true) -> bool:
 if e is InputEventMouseButton and e.button_index==MOUSE_BUTTON_LEFT:return e.pressed==down
 if key(e) in [KEY_SPACE,KEY_ENTER,KEY_KP_ENTER]:return e.pressed==down and not e.echo
 return e.is_action_pressed("interact") if down else e.is_action_released("interact")

static func secondary(e:InputEvent) -> bool:
 return mouse(e,MOUSE_BUTTON_RIGHT) or (key(e)==KEY_R and e.pressed and not e.echo) or e.is_action_pressed("pick_item")

static func wheel(e:InputEvent) -> int:
 return int(mouse(e,MOUSE_BUTTON_WHEEL_DOWN))-int(mouse(e,MOUSE_BUTTON_WHEEL_UP))

static func step(e:InputEvent) -> int:
 if e is InputEventKey and e.pressed and not e.echo:
  if key(e) in [KEY_A,KEY_LEFT]:return -1
  if key(e) in [KEY_D,KEY_RIGHT]:return 1
 if e.is_action_pressed("ui_left"):return -1
 if e.is_action_pressed("ui_right"):return 1
 return wheel(e)

static func wasd() -> Vector2:
 return Vector2(int(Input.is_physical_key_pressed(KEY_D))-int(Input.is_physical_key_pressed(KEY_A)),
  int(Input.is_physical_key_pressed(KEY_S))-int(Input.is_physical_key_pressed(KEY_W))).normalized()

static func direction() -> Vector2:
 var keys:=wasd()
 if not keys.is_zero_approx():return keys
 return Input.get_vector("ui_left","ui_right","ui_up","ui_down")
