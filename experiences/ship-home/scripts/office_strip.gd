# SPDX-License-Identifier: GPL-3.0-or-later
extends "captain_strip.gd"
## Selection stays with ship_computer. Cards, diagram links and wheel events
## can inspect a row but never run its dispatch or spend a credit.
const LEAF=Color("a5e6a4")
var has_chart:=false

func display(y:int,h:int,preview_at:=Vector2.ZERO):
 arrange(y,h)
 pc.title.hide();pc.figures.hide();pc.description.hide()
 pc.reference_slide.hide();pc.slide_caption.hide()
 has_chart=preview_at!=Vector2.ZERO and pc.previews.visible and pc.previews.get_child_count()>0
 pc.detail.visible=has_chart
 if has_chart:
  var height:float=pc.previews.get_child(0).custom_minimum_size.y
  pc.detail.position=preview_at-Vector2(0,height*.5);pc.detail.size=Vector2(616,height)

func card(row:Dictionary)->Array:
 return [row.get("symbol","cargo"),S.AQUA,row.name,row.measure]

func ribbon(header:=true):
 chrome(header)
 for i in buttons.size():
  if not buttons[i].visible:continue
  var r:=buttons[i].get_rect()
  var bits:=card(pc.items[first+i])
  var tone:Color=bits[1]
  var active:bool=first+i==pc.index
  box(r,FACE.lerp(tone,.17 if active else .015),tone if active else S.LINE,15,2 if active else 1)
  var c:=r.get_center()
  badge(Vector2(r.position.x+39,c.y),bits[0],tone if active else tone.lerp(FACE,.27),24)
  strong(Vector2(r.position.x+76,c.y-4),bits[2],r.size.x-86,21,S.INK)
  text(Vector2(r.position.x+76,c.y+23),bits[3],r.size.x-86,17,tone if active else S.MUTED)
  if active:box(Rect2(c.x-29,r.end.y-5,58,5),tone,tone,2)

func gauge(r:Rect2,value:float,limit:float,ink:Color):
 box(r,Color(S.LINE,.72),Color.TRANSPARENT,5,0)
 var length:=r.size.x*clampf(value/maxf(1.,limit),0.,1.)
 if length>0:box(Rect2(r.position,Vector2(maxf(3.,length),r.size.y)),ink,Color.TRANSPARENT,5,0)

func label_box(r:Rect2,icon:String,title:String,value:String,tone:Color):
 box(r,FACE,S.LINE,13)
 S.Icons.draw(self,icon,Vector2(r.position.x+38,r.get_center().y),31,tone)
 text(r.position+Vector2(70,28),title,r.size.x-82,16,S.MUTED)
 strong(r.position+Vector2(70,58),value,r.size.x-82,23,tone)
