# SPDX-License-Identifier: GPL-3.0-or-later
extends "research_panel.gd"
## Pick a carrier without accepting the contract. The return leg and
## the vials reflect the same case that is handed in at the laboratory.
const Camp=preload("field_camp.gd")

func _draw():
 if not visible or pc.page!=pc.PASSAGE or not pc.field_only or pc.items.is_empty():return
 ribbon()
 var row:Dictionary=pc.items[pc.index]
 var w=pc.ship.flight.avionics.world
 var e:Dictionary=w.expedition if not row.has("samples_needed") and row.id!="field-idle" else {}
 var role:String=row.get("field_op","") if e.is_empty() else e.role
 var phase:String=e.get("phase","")
 var tone:Color=card(row)[1]
 box(Rect2(42,198,1194,398),WELL,S.LINE,17)
 if phase=="field":
  survey()
 else:
  text(Vector2(70,238),"FIELD TRIP   /   "+str({"pilot":"PRIVATE CHARTER","traverse":"BUGGY SURVEY","researcher":"REED SHUTTLE"}.get(role,"FIELD OFFICE")),520,18,tone)
  var stages:=["Lab","Outbound","Survey","Return","File"]
  var stage:int={"ready":0,"out":1,"packed":3,"back":3,"lab":4,"done":5}.get(phase,-1)
  for i in 5:
   var c:=Vector2(102+113*i,293)
   var ink:Color=S.AQUA if i<stage else (S.GOLD if i==stage else ICE)
   if i<4:draw_dashed_line(c+Vector2(29,0),c+Vector2(84,0),S.LINE,2.,5.)
   badge(c,["station","ship","scan","cargo","assigned"][i],ink,21)
   center(c+Vector2(0,52),stages[i],106,17,ink)
 strong(Vector2(70,398),row.name,512,24,S.INK)
 text(Vector2(70,429),row.measure,508,19,tone)
 prose(Rect2(70,443,515,136),row.body,19,S.INK)
 for i in 3:specimen(i,w.Trip.LABELS[i])

func survey():
 var rect:=Rect2(67,216,511,144)
 box(rect,FACE,S.LINE,11);dots(rect.grow(-8),S.AQUA,16)
 var camp=pc.ship.field_camp
 var center_point:=Vector2(290,254)
 var project:=func(p:Vector3)->Vector2:return center_point+Vector2(p.x*33,p.z*11)
 var start:Vector2=project.call(Camp.DESK)
 var route_points:=PackedVector2Array([start])
 var pos:Vector3=camp.to_local(pc.ship.walker.global_position) if camp.visible else Camp.DESK
 for step:Array in camp.survey_plan(pos,need,collected):
  if step[0]=="scan":route_points.append(project.call(Camp.SITES[step[1]]))
 route_points.append(start)
 if route_points.size()>2:draw_polyline(route_points,Color(S.AQUA,.62),2.,true)
 badge(start,"bag",S.GOLD,17)
 for i in 3:
  var p:Vector2=project.call(Camp.SITES[i])
  var ink:Color=SAMPLE_TONES[i] if need&(1<<i) else S.MUTED
  badge(p,"assigned" if collected&(1<<i) else "scan",ink,14)
  text(p+Vector2(19,6),e_label(i),115,16,ink)
 text(Vector2(85,339),"FIELD CASE",144,16,S.GOLD)
 if rect.grow(-7).has_point(project.call(pos)) and camp.visible:
  draw_circle(project.call(pos),6,S.INK,true,-1,true)

func e_label(i:int)->String:
 return ["Water","Sand","Pollen"][i]
