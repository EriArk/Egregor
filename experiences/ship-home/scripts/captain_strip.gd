# SPDX-License-Identifier: GPL-3.0-or-later
extends "instrument_panel.gd"
## A strip indexes the computer's existing rows. It never commits an action.
var pc
var buttons:Array[Button]=[]
var arrows:Array[Button]=[]
var first:=0
var capacity:=4
var heading_font:=FontVariation.new()

func setup(computer):
 pc=computer
 heading_font.base_font=ThemeDB.fallback_font;heading_font.variation_embolden=.55
 for i in capacity:
  var b:=hit(Rect2(),"",choose.bind(i));buttons.append(b)
  b.gui_input.connect(wheel)
 for dir in [-1,1]:
  arrows.append(hit(Rect2(),"Previous page" if dir<0 else "Next page",turn.bind(dir)))
 hide()

func wheel(e:InputEvent):
 if e is InputEventMouseButton and e.pressed and e.button_index in [MOUSE_BUTTON_WHEEL_UP,MOUSE_BUTTON_WHEEL_DOWN]:
  pc.step(1 if e.button_index==MOUSE_BUTTON_WHEEL_DOWN else -1)
  get_viewport().set_input_as_handled()

func choose(i:int):
 if first+i<pc.items.size():pc.select(first+i)

func turn(dir:int):
 var target:=first+dir*capacity
 if target>=0 and target<pc.items.size():pc.select(target)

func arrange(y:float,h:float):
 first=pc.index-pc.index%capacity
 var pages:bool=pc.items.size()>capacity
 var count:int=mini(pc.items.size()-first,capacity)
 var pitch:float=(1096. if pages else 1204.)/maxi(count,1)
 for i in buttons.size():
  var b:=buttons[i]
  b.visible=i<count
  if not b.visible:continue
  var row:Dictionary=pc.items[first+i]
  b.accessibility_name=row.name+"  "+row.measure
  b.position=Vector2((96 if pages else 42)+i*pitch,y)
  b.size=Vector2(pitch-10,h)
 for i in 2:
  var b:=arrows[i];b.visible=pages
  b.disabled=first==0 if i==0 else first+count>=pc.items.size()
  b.size=Vector2(44,h);b.position=Vector2(42 if i==0 else 1192,y)
 queue_redraw()

func chrome(header:=true):
 var x:=837. if pc.services_button.visible else 1078.
 if header:text(Vector2(431,42),pc.latest_label.text,x-431,20,S.INK,HORIZONTAL_ALIGNMENT_RIGHT)
 if header:text(Vector2(431,68),pc.atlas_count.text,x-431,17,S.GOLD,HORIZONTAL_ALIGNMENT_RIGHT)
 for i in 2:
  var b:=arrows[i]
  if b.visible:
   box(b.get_rect(),FACE,S.LINE)
   S.Icons.draw(self,"back" if i==0 else "next",b.get_rect().get_center(),26,S.LINE if b.disabled else S.AQUA)

func strong(at:Vector2,value:String,w:float,px:int,tint:Color):
 while px>14 and heading_font.get_string_size(value,HORIZONTAL_ALIGNMENT_LEFT,-1,px).x>w:px-=1
 draw_string(heading_font,at,value,HORIZONTAL_ALIGNMENT_LEFT,w,px,tint)

func prose(r:Rect2,value:String,px:int,tone:Color):
 var font:=ThemeDB.fallback_font
 while px>14 and font.get_multiline_string_size(value,HORIZONTAL_ALIGNMENT_LEFT,r.size.x,px).y>r.size.y:px-=1
 draw_multiline_string(font,r.position+Vector2(0,font.get_ascent(px)),value,HORIZONTAL_ALIGNMENT_LEFT,r.size.x,px,-1,tone)

func badge(at:Vector2,key:String,tone:Color,radius:=24.):
 draw_circle(at,radius,tone,true,-1,true)
 S.Icons.draw(self,key,at,radius*1.18,WELL)

func route(r:Rect2,a:String,b:String,tint:Color):
 var c:=r.get_center()
 var gap:=r.size.x*.245
 var origin:=c-Vector2(gap,14)
 var dest:=c+Vector2(gap,-14)
 draw_dashed_line(origin,dest,Color(tint,.5),2.,6.)
 for point in [origin,dest]:
  draw_circle(point,19,WELL)
  draw_circle(point,13,tint,false,2.,true)
  draw_circle(point,6,tint)
 draw_circle(c-Vector2(0,14),24,WELL)
 S.Icons.draw(self,"next",c-Vector2(0,14),31,tint)
 center(origin+Vector2(0,42),a,gap*1.9,20,S.INK)
 center(dest+Vector2(0,42),b,gap*1.9,20,S.INK)
