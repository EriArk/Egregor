# SPDX-License-Identifier: GPL-3.0-or-later
extends Control
const Bloom=preload("res://scripts/crown_bloom.gd")
const Style=preload("res://scripts/terminal_style.gd")
var district
var foot:=Vector2.ZERO
var selected:=""
var ship_parked:=true

func focus_stop(port,position_on_deck:Vector2,stop:String,parked:=true) -> void:
 crown.clear();district=port;foot=position_on_deck;selected=stop;ship_parked=parked;queue_redraw()

# The axial dock is at the left. Starboard points up on this deck plan.
func chart(p:Vector2) -> Vector2:return Vector2(97,86)+Vector2(p.y,-p.x)*9.0

func deck(rect:Rect2) -> void:
 var a:=chart(rect.position);var b:=chart(rect.end)
 var shape:=Rect2(a,b-a).abs()
 draw_rect(shape,Style.SELECTED);draw_rect(shape,Style.MUTED,false,1.4)

func _draw() -> void:
 if not crown.is_empty():draw_crown();return
 if not district:return
 var dock:=chart(Vector2.ZERO)
 draw_circle(dock,81,Style.SELECTED,true,-1,true)
 draw_arc(dock,81,0,TAU,64,Style.MUTED,1.4,true)
 deck(Rect2(-1.7,7,3.4,6));deck(Rect2(-4.1,13,8.2,13.4));deck(district.WING);deck(district.MESS)
 var font:=ThemeDB.fallback_font
 for edge:Array in district.EDGES:
  draw_line(chart(district.POINTS[edge[0]]),chart(district.POINTS[edge[1]]),Style.LINE,1.4,true)
 if district.STOPS.has(selected):
  var path:PackedVector2Array=district.route(foot,selected)
  for i in range(1,path.size()):draw_line(chart(path[i-1]),chart(path[i]),Style.GOLD,3,true)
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

var crown:={}
var coast_line:=PackedVector2Array()

func focus_crown(ship,pick:int) -> void:
 var g=ship.region_session.garden
 foot=g.xz(ship.echoes.to_local(ship.walker.global_position))
 var points:={-1:g.PAD}
 for id in g.entities:
  var e:Dictionary=g.entities[id]
  if e.kind==2:points[id]=g.xz(e.p)
 coast_line.clear()
 for i in 112:
  var a:=TAU*i/112.
  coast_line.append(g.coast.polar(a,g.terrain[0]*g.coast.headland(a,g.terrain[1])))
 crown={"pick":pick,"points":points};queue_redraw()

func draw_crown() -> void:
 var center:=Vector2(125,112)
 var font:=ThemeDB.fallback_font
 var target:Vector2=crown.points.get(crown.pick,foot)
 var origin:=(foot+target)*.5
 var span:=maxf(36.,foot.distance_to(target)*.62)
 var magnify:=89./span
 var offset:=Vector2(438,112)
 draw_circle(center,109,Style.SELECTED)
 var curve:=PackedVector2Array()
 for v in coast_line:curve.append(center+v*.198)
 draw_colored_polygon(curve,Color("5eb5a5"))
 for radius in [18.,33.,49.,65.]:
  var contour:=PackedVector2Array()
  for i in coast_line.size():
   var dir:=coast_line[i].normalized()
   var a:=dir.angle()
   var level:float=radius-.198*(13.*sin(4.*a)+8.*sin(3.*a))
   contour.append(center+dir*minf(level,.174*coast_line[i].length()))
  contour.append(contour[0])
  draw_polyline(contour,Color("c0fce480"),1.2,true)
 curve.append(curve[0]);draw_polyline(curve,Style.MUTED,1.5,true)
 for radius in [36,67,99]:
  draw_arc(offset,radius,0,TAU,64,Style.LINE,1.4,true)
 draw_dashed_line(offset-Vector2(102,0),offset+Vector2(102,0),Style.LINE)
 draw_dashed_line(offset-Vector2(0,102),offset+Vector2(0,102),Style.LINE)
 draw_string(font,Vector2(431,15),"N",HORIZONTAL_ALIGNMENT_LEFT,-1,16,Style.MUTED)
 draw_string(font,Vector2(542,117),"%d m"%roundi(span),HORIZONTAL_ALIGNMENT_LEFT,-1,16,Style.MUTED)
 for zoom in [false,true]:
  var player:=offset+(foot-origin)*magnify if zoom else center+foot*.198
  var aim:=offset+(target-origin)*magnify if zoom else center+target*.198
  if crown.pick!=0:draw_dashed_line(player,aim,Style.INK,2.,6.)
  for id in crown.points:
   var v:Vector2=crown.points[id]
   var point:=offset+(v-origin)*magnify if zoom else center+v*.198
   if zoom and point.distance_to(offset)>103.:continue
   var r:=8. if zoom else 4.
   if id==-1:
    draw_rect(Rect2(point-Vector2.ONE*r,Vector2.ONE*r*2),Style.INK)
   else:
    draw_circle(point,r+1.,Style.PAPER)
    for k in 5:draw_circle(point+Vector2.UP.rotated(k*TAU/5.)*r*.6,r*.44,Bloom.COLORS[Bloom.primary(id)].darkened(.23))
    draw_circle(point,r*.34,Color("ffc564"))
   if id==crown.pick:draw_arc(point,r+4.,0,TAU,32,Style.INK,2.,true)
  draw_circle(player,6.,Style.PAPER);draw_circle(player,4.,Color("087980"))
