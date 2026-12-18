# SPDX-License-Identifier: GPL-3.0-or-later
extends "res://market/plaza/scripts/counter_row.gd"
const Paper=preload("shop_paper.gd")
var selected:=false
var available:=false

func _draw():
 var active:=has_focus() or inspected or is_hovered()
 var fill:=Color("ffe2a7") if active else Color("d4efdd") if selected else Color("f4ecd5")
 var edge:=Paper.TEAL if active or selected else Color.TRANSPARENT
 draw_style_box(Paper.paint(fill,20,0,edge,3 if active else 2),Rect2(Vector2.ZERO,size))
 var center:=Vector2(size.x*.5,48)
 draw_circle(center,36,Color("fff8e6"))
 if face:draw_texture_rect(face,Rect2(center-Vector2.ONE*32,Vector2.ONE*64),false)
 if available:
  var point:=Vector2(size.x-21,21)
  draw_circle(point,13,Paper.TEAL if selected else Paper.PAPER)
  if selected:
   draw_polyline(PackedVector2Array([point+Vector2(-6,0),point+Vector2(-1,5),point+Vector2(7,-5)]),Color.WHITE,3,true)
  else:
   draw_line(point-Vector2(6,0),point+Vector2(6,0),Paper.INK,2)
   draw_line(point-Vector2(0,6),point+Vector2(0,6),Paper.INK,2)
 caption(item_title,106,20,Paper.INK)
 caption(game,127,15,Paper.MUTED)
 caption(condition if condition!="" else price+" Sparks",152,17,Paper.TEAL if condition!="" else Color("8f5418"))
