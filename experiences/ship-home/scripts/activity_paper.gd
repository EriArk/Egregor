# SPDX-License-Identifier: GPL-3.0-or-later
extends RefCounted
## Native activity controls use the same paper as the drawn book. Keep focus
## separate from the selected item (e.g. a dye swatch while choosing Apply).
const Paper=preload("res://scripts/world_paper.gd")
const Language=preload("res://scripts/game_language.gd")

## Clicks belong to one control and one contact until release. A drag out,
## focus change or second finger cannot transfer a press to a different action.
class Press:
 var target:=-1
 var contact:=Vector2i.ZERO
 var active:=false

 func reset():
  active=false;target=-1

 func owns(e:InputEvent)->bool:
  if e.device==InputEvent.DEVICE_ID_EMULATION:return false
  var finger:=Vector2i(e.device,e.index if e is InputEventScreenTouch or e is InputEventScreenDrag else -1)
  if active and finger!=contact:
   if not e.is_pressed() or (contact.x==finger.x and contact.y>=0 and finger.y>=0):return false
   reset()
  if not active:contact=finger
  return true

 func click(e:InputEvent,hit:int)->bool:
  if not owns(e):return false
  if e is InputEventMouseMotion or e is InputEventScreenDrag:
   if target!=hit:target=-1
   return false
  if e.pressed:
   active=true;target=hit
   return false
  var accept:bool=active and target>=0 and target==hit and not e.canceled
  reset()
  return accept

static func t(source:String,domain:="activities-paper")->String:
 return Language.t(source,domain) if ProjectSettings.get_setting("application/egregore/desktop",false) else source

static func fit(b:Button,width:float,px:=20):
 var font:=Paper.face()
 b.add_theme_font_override("font",font)
 while px>14 and font.get_string_size(b.text,0,-1,px).x>width:px-=1
 b.add_theme_font_size_override("font_size",px)
 b.text_overrun_behavior=TextServer.OVERRUN_TRIM_ELLIPSIS

static func highlight(b:Button,focused:bool,selected:=false,danger:=false):
 var state:=int(focused)*2+int(selected)+int(danger)*4
 if b.get_meta("activity_state",-1)==state:return
 b.set_meta("activity_state",state)
 for key in ["normal","hover","disabled"]:
  var skin:StyleBoxFlat=b.get_theme_stylebox(key).duplicate()
  skin.bg_color=Paper.FOG if key=="disabled" else Paper.SELECTED if selected or focused else Paper.FERN if key=="hover" else Paper.CREAM
  skin.border_color=Paper.HONEY if focused else Paper.SEA if selected or key=="hover" else Paper.RULE
  if danger and key!="disabled":
   if focused or key=="hover":skin.bg_color=Paper.PEACH
   if not focused:skin.border_color=Paper.ROSE
  skin.set_border_width_all(3 if focused else 2 if selected else 1)
  b.add_theme_stylebox_override(key,skin)
