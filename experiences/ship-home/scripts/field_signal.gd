# SPDX-License-Identifier: GPL-3.0-or-later
extends Button
## The same small, clickable voice strip follows a pilot on foot and in flight.
const Deck=preload("res://addons/avatar/deck_ui.gd")
var channel:=""
var caption:=""
var talking:=false
var muted:=true

func _ready():
 flat=true;focus_mode=FOCUS_NONE;mouse_default_cursor_shape=CURSOR_POINTING_HAND
 set_anchors_preset(PRESET_CENTER_TOP)
 offset_top=12;offset_bottom=50
 mouse_entered.connect(queue_redraw);mouse_exited.connect(queue_redraw)

func update_call(link,state:String,key:=""):
 var names=link.speaker_names()
 talking=not names.is_empty()
 channel=link.radio.active.capitalize() if link.radio.active else "Call"
 muted=link.muted
 if talking:
  caption=" + ".join(names.slice(0,2))
  if names.size()>2:caption+="  +%d"%(names.size()-2)
 elif key and muted and link.audio_state=="Connected":caption="Hold "+key+" to talk"
 else:caption=state
 tooltip_text=channel+"   /   "+caption+"   /   "+("Mic off" if muted else "Mic live")
 var width=clampf(get_theme_font("font").get_string_size(caption,HORIZONTAL_ALIGNMENT_LEFT,-1,16).x+176,260,452)
 offset_left=-width*.5;offset_right=width*.5
 queue_redraw()

func _draw():
 var centre=size.y*.5
 var font=get_theme_font("font")
 var tone=Deck.AQUA if talking or is_hovered() else Deck.MUTED
 draw_style_box(Deck.frame(Color("081a24ed"),Color(tone,.75 if talking else .36),0,0,18,1),Rect2(Vector2.ZERO,size))
 if talking:
  for i in 5:
   var r=[3,6,10,5,3][i]
   var p=Vector2(16+i*4,centre)
   draw_line(p-Vector2(0,r),p+Vector2(0,r),tone,2.5,true)
 else:Deck.Icons.draw(self,"radio",Vector2(24,centre),19,tone)
 draw_string(font,Vector2(43,centre+5),channel.to_upper(),HORIZONTAL_ALIGNMENT_LEFT,56,13,Deck.AQUA)
 draw_line(Vector2(99,9),Vector2(99,size.y-9),Deck.LINE,1)
 var middle=TextLine.new()
 middle.add_string(caption,font,16)
 middle.width=size.x-155;middle.text_overrun_behavior=TextServer.OVERRUN_TRIM_ELLIPSIS
 middle.draw(get_canvas_item(),Vector2(111,centre-middle.get_size().y*.5),Deck.INK)
 Deck.Icons.draw(self,"mic_off" if muted else "mic",Vector2(size.x-23,centre),21,Deck.GOLD if muted else Deck.AQUA)
