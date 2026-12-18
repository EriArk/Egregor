# SPDX-License-Identifier: GPL-3.0-or-later
extends "res://market/plaza/scripts/counter_row.gd"
const Paper=preload("shop_paper.gd")
const Counter=preload("res://scripts/shop_counter.gd")
var storefront:=false
var selected:=false
var available:=false

func _ready():
 super()
 if storefront:custom_minimum_size.y=145

func draw_product(active:bool):
 Counter.cell(self,Rect2(Vector2.ONE*4,size-Vector2.ONE*8),selected,active)
 var mid:=size.x*.5
 if face:draw_texture_rect(face,Rect2(mid-31,10,62,62),false)
 if available:
  var pt:=Vector2(size.x-25,24)
  draw_circle(pt,13,Counter.HEAD if selected else Counter.CREAM,true,-1,true)
  if selected:
   draw_polyline(PackedVector2Array([pt+Vector2(-6,0),pt+Vector2(-2,4),pt+Vector2(6,-4)]),Counter.CREAM,2.5,true)
  else:
   draw_line(pt-Vector2(6,0),pt+Vector2(6,0),Counter.TEXT,2)
   draw_line(pt-Vector2(0,6),pt+Vector2(0,6),Counter.TEXT,2)
 caption(item_title,88,18,Counter.TEXT)
 caption(game,108,15,Paper.MUTED)
 if condition!="":caption(condition,130,17,Paper.TEAL)
 else:
  var font:=Counter.face()
  var x:=mid-font.get_string_size(price,0,-1,18).x*.5
  Counter.coin(self,Vector2(x-11,124))
  draw_string(font,Vector2(x+3,130),price,0,mid,18,Counter.TEXT)

func _draw():
 var active:=has_focus() or inspected or is_hovered()
 if storefront:draw_product(active);return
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
