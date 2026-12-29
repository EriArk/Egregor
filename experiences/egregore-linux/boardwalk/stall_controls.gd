# SPDX-License-Identifier: GPL-3.0-or-later
extends RefCounted
## Local focus routes for the native controls in a single open counter.
## MenuPad owns layout, stick repeat, pointer capture and the two face keys.
const Words=preload("res://scripts/game_language.gd")

static func t(source:String)->String:
 return Words.t(source,"stalls-paper")

static func direction(e:InputEvent)->Vector2i:
 if not (e is InputEventKey or e is InputEventJoypadButton):return Vector2i.ZERO
 return Vector2i(int(e.is_action_pressed("ui_right",true))-int(e.is_action_pressed("ui_left",true)),
  int(e.is_action_pressed("ui_down",true))-int(e.is_action_pressed("ui_up",true)))

static func available(b:Control)->bool:
 return is_instance_valid(b) and b.is_visible_in_tree() and b.focus_mode!=Control.FOCUS_NONE and not (b is BaseButton and b.disabled)

static func buttons(parent:Node)->Array[Button]:
 var result:Array[Button]=[]
 for node in parent.find_children("*","Button",true,false):
  var b:=node as Button
  if available(b):result.append(b)
 return result

static func focus(b:Control):
 if not available(b):return
 b.grab_focus()
 # A rebuild can change the size of a scroll page after focus_entered.
 var p:=b.get_parent_control()
 while p:
  if p is ScrollContainer:p.ensure_control_visible(b)
  p=p.get_parent_control()

static func step(row:Array,current:Control,delta:int):
 if row.is_empty():return
 var index:=row.find(current)
 focus(row[clampi(index+delta,0,row.size()-1)] if index>=0 else row[0])

static func grid_index(index:int,columns:int,count:int,d:Vector2i)->int:
 if d.y:
  var start:=index-index%columns+d.y*columns
  if start<0 or start>=count:return -1
  return mini(start+index%columns,count-1)
 var next:=index+d.x
 if next<0 or next>=count or next/columns!=index/columns:return -1
 return next
