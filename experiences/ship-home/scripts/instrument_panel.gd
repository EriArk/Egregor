# SPDX-License-Identifier: GPL-3.0-or-later
extends Control
## Canvas shared by the workstations. Positions are in ship console units.
const S=preload("terminal_style.gd")
const ICE=Color("9bd1ff")
const WELL=Color("0a1924")
const FACE=Color("142e3a")

func _init():
 mouse_filter=MOUSE_FILTER_IGNORE

func box(r:Rect2,fill:Color,rim:Color,radius:=12,width:=1):
 draw_style_box(S.frame(fill,rim,0,0,radius,width),r)

func text(at:Vector2,value:String,width:float,px:int,tint:Color,align:=HORIZONTAL_ALIGNMENT_LEFT):
 var font:=ThemeDB.fallback_font
 while px>14 and font.get_string_size(value,align,-1,px).x>width:px-=1
 draw_string(font,at,value,align,width,px,tint)

func center(at:Vector2,value:String,width:float,px:int,tint:Color):
 text(at-Vector2(width*.5,0),value,width,px,tint,HORIZONTAL_ALIGNMENT_CENTER)

func dots(r:Rect2,tone:Color,pitch:=20):
 for y in range(int(r.position.y),int(r.end.y),pitch):
  for x in range(int(r.position.x),int(r.end.x),pitch):
   draw_circle(Vector2(x,y),1.,Color(tone,.14))

func lead(points:PackedVector2Array,ink:Color,active:bool):
 if active:draw_polyline(points,Color(ink,.12),7,true)
 draw_polyline(points,ink,2. if active else 1.2,true)
 draw_circle(points[0],3.,ink,true,-1,true)
 draw_circle(points[-1],5.,WELL,true,-1,true)
 draw_circle(points[-1],4.,ink,false,1.8,true)

func hit(at:Rect2,title:String,callback:Callable)->Button:
 var button:=Button.new();add_child(button)
 button.focus_mode=FOCUS_NONE;button.mouse_default_cursor_shape=CURSOR_POINTING_HAND
 button.accessibility_name=title;button.position=at.position;button.size=at.size
 var hover:=S.frame(Color(S.INK,.06),Color(S.INK,.34),0,0,13)
 button.add_theme_stylebox_override("disabled",StyleBoxEmpty.new())
 for state in ["normal","pressed","hover","hover_pressed","focus"]:
  button.add_theme_stylebox_override(state,StyleBoxEmpty.new() if state=="normal" else hover)
 button.pressed.connect(callback)
 return button
