# SPDX-License-Identifier: GPL-3.0-or-later
extends Control
const Style=preload("res://scripts/terminal_style.gd")
var district
var foot:=Vector2.ZERO
var selected:=""
var ship_parked:=true

func focus_stop(port,position_on_deck:Vector2,stop:String,parked:=true) -> void:
 district=port;foot=position_on_deck;selected=stop;ship_parked=parked;queue_redraw()

# The axial dock is at the left. Starboard points up on this deck plan.
func chart(p:Vector2) -> Vector2:return Vector2(97,86)+Vector2(p.y,-p.x)*9.0

func deck(rect:Rect2) -> void:
 var a:=chart(rect.position);var b:=chart(rect.end)
 var shape:=Rect2(a,b-a).abs()
 draw_rect(shape,Color("d7e7dd"));draw_rect(shape,Style.MUTED,false,1.4)

func _draw() -> void:
 if not district:return
 var dock:=chart(Vector2.ZERO)
 draw_circle(dock,81,Color("d7e7dd"),true,-1,true)
 draw_arc(dock,81,0,TAU,64,Style.MUTED,1.4,true)
 deck(Rect2(-1.7,7,3.4,6));deck(Rect2(-4.1,13,8.2,13.4));deck(district.WING);deck(district.MESS)
 var font:=ThemeDB.fallback_font
 for edge:Array in district.EDGES:
  draw_line(chart(district.POINTS[edge[0]]),chart(district.POINTS[edge[1]]),Color("a2bbb0"),1.4,true)
 if district.STOPS.has(selected):
  var path:PackedVector2Array=district.route(foot,selected)
  for i in range(1,path.size()):draw_line(chart(path[i-1]),chart(path[i]),Color("bd7921"),3,true)
 var labels:={"berth":Vector2(74,126),"departures":Vector2(64,217),"port_service":Vector2(391,153),"loading_bay":Vector2(391,64),"mess":Vector2(391,214),"pier":Vector2(170,18)}
 for key:String in district.STOPS:
  var stop:Vector2=chart(district.POINTS[district.STOPS[key][0]])
  var label:Vector2=labels[key]
  if key!="berth":
   var tip:Vector2=label+Vector2(font.get_string_size(district.STOPS[key][1],HORIZONTAL_ALIGNMENT_LEFT,-1,17).x+5,-5) if key=="departures" else label+Vector2(-6,-5)
   draw_polyline(PackedVector2Array([stop,Vector2(stop.x+(tip.x-stop.x)*0.38,tip.y),tip]),Style.MUTED,1,true)
  draw_circle(stop,6 if selected==key else 4,Style.GOLD if key==selected else Style.MUTED,true,-1,true)
  draw_string(font,label,"Landing pad" if key=="berth" and not ship_parked else district.STOPS[key][1],HORIZONTAL_ALIGNMENT_LEFT,-1,17,Style.INK)
 draw_circle(chart(foot),6,Style.SURFACE,true,-1,true)
 draw_circle(chart(foot),4,Color("117d87"),true,-1,true)
 draw_circle(Vector2(430,21),4,Color("117d87"))
 draw_string(font,Vector2(441,27),"You are here",HORIZONTAL_ALIGNMENT_LEFT,-1,16,Style.MUTED)
