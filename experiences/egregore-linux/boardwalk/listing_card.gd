# SPDX-License-Identifier: GPL-3.0-or-later
extends "res://market/plaza/scripts/counter_row.gd"
const Paper=preload("shop_paper.gd")
const Counter=preload("res://scripts/shop_counter.gd")
var selected:=false
var available:=false

func _ready():
 super()
 custom_minimum_size.y=Counter.TILE.y+2*Counter.RING

func _draw():
 var active:=has_focus() or inspected or is_hovered()
 Counter.cell(self,Rect2(Vector2.ONE*Counter.RING,size-Vector2.ONE*Counter.RING*2),selected,active)
 var mid:=size.x*.5
 if face:draw_texture_rect(face,Rect2(mid-27,8,54,54),false)
 if available:
  var pt:=Vector2(size.x-25,24)
  draw_circle(pt,13,Counter.HEAD if selected else Counter.CREAM,true,-1,true)
  if selected:
   draw_polyline(PackedVector2Array([pt+Vector2(-6,0),pt+Vector2(-2,4),pt+Vector2(6,-4)]),Counter.CREAM,2.5,true)
  else:
   draw_line(pt-Vector2(6,0),pt+Vector2(6,0),Counter.TEXT,2)
   draw_line(pt-Vector2(0,6),pt+Vector2(0,6),Counter.TEXT,2)
 caption(item_title,78,17,Counter.TEXT)
 caption(game,97,15,Paper.MUTED)
 if condition!="":caption(condition,118,17,Paper.TEAL)
 else:
  var font:=Counter.face()
  var x:=mid-font.get_string_size(price,0,-1,18).x*.5
  Counter.coin(self,Vector2(x-11,112))
  draw_string(font,Vector2(x+3,118),price,0,mid,18,Counter.TEXT)
