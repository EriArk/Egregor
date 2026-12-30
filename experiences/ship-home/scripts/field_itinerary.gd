# SPDX-License-Identifier: GPL-3.0-or-later
extends "research_panel.gd"
## The camp and the laboratory share a case. A trip has a journey strip
## until the team reaches the field, then the strip becomes the camp map.
const Camp=preload("field_camp.gd")

const Meals=preload("field_meals/desk.gd")
const Serving=preload("field_meals/paper.gd")
var meals:=Meals.new()
var order:Array[int]=[]

func present():
 super.present()
 order.clear()
 var camp=pc.ship.field_camp
 var e:Dictionary=pc.ship.flight.avionics.world.expedition
 if e.get("phase")=="field" and not meals.active():
  # The map begins just below the last request, including two possible
  # duty assignments and the optional meal. The hit areas share this grid.
  arrange_counter(112.+54.*(pc.items.size()-1))
  var pos:Vector3=camp.to_local(pc.ship.walker.global_position) if camp.visible else Camp.DESK
  var next_need:=Camp.Trip.open_samples(e)|collected
  for step:Array in Camp.survey_plan(pos,next_need,collected):
   if step[0]=="scan":order.append(step[1])

func _draw():
 if not visible or pc.page!=pc.PASSAGE or not pc.field_only or pc.items.is_empty():return
 var row:Dictionary=pc.items[pc.index]
 var w=pc.ship.flight.avionics.world
 var e:Dictionary=w.expedition
 var field:bool=e.get("phase")=="field"
 var location:String=pc.latest_label.text
 if field:location=w.R.CONTACTS[w.Trip.ISLAND].name+"   ·   "+Meals.Lang.t("Field camp","frontier")
 paper(Serving.title(row),"bag" if meals.active() else "scan",location)
 requests()
 if row.has("meal"):Serving.details(self,row)
 else:field_case(row)
 if field and not meals.active():survey()
 if field or pc.items.size()!=1:return
 if row.id=="field-idle":
  P.print_at(self,Vector2(103,385),"Next stop",500,20,P.MUTED)
  P.print_at(self,Vector2(103,426),w.R.CONTACTS[w.Trip.LAB].name,545,29,P.HEAD)
  P.print_at(self,Vector2(103,468),"Reed   ·   Pier 03",530,21,OCEAN)
 else:
  var stage:int={"ready":0,"out":1,"packed":3,"back":3,"lab":4,"done":5}.get(e.get("phase",""),-1)
  var stages:=["Lab","Outbound","Survey","Return","File"]
  P.print_at(self,Vector2(100,375),"Expedition progress",566,22,P.HEAD)
  for i in 5:
   var at:=Vector2(153+119*i,451)
   var fill:=P.SEA if i<stage else (P.SUN if i==stage else P.PAPER)
   if i<4:draw_dashed_line(at+Vector2(32,0),at+Vector2(87,0),P.RULE,2.,5.)
   draw_circle(at,29,fill,true,-1,true)
   S.Icons.draw(self,["station","ship","scan","cargo","assigned"][i],at,30,P.CREAM if i<stage else INK)
   centered(at.x,516,stages[i],114,18,P.HEAD if i<=stage else P.MUTED)

func survey():
 var top:float=buttons[mini(capacity,pc.items.size()-first)-1].get_rect().end.y+14.
 var rect:=Rect2(P.GRID.x,top,P.SHELF.size.x-P.INSET*2,P.ACTION.end.y-top)
 box(rect,P.PAPER,P.RULE,23);dots(rect.grow(-18),P.SEA,19)
 var camp=pc.ship.field_camp
 var e:Dictionary=pc.ship.flight.avionics.world.expedition
 var duty:=e.has("duty")
 var base:=rect.position.y+maxf(49.,rect.size.y*.30)
 var depth:=(rect.end.y-base-29.)/7.4
 var project:=func(p:Vector3)->Vector2:return Vector2(416+p.x*48,base+p.z*depth)
 var desk:Vector2=project.call(Camp.DESK)
 var pos:Vector3=camp.to_local(pc.ship.walker.global_position) if camp.visible else Camp.DESK
 var here:Vector2=project.call(pos)
 var points:=PackedVector2Array([here if rect.grow(-14).has_point(here) else desk])
 for sample in order:points.append(project.call(Camp.SITES[sample]))
 points.append(desk)
 for i in points.size()-1:draw_dashed_line(points[i],points[i+1],P.SEA,3.,7.)
 for i in 4:
  var p:Vector2=project.call(Camp.SITES[i]) if i<3 else desk
  var fill:Color=P.SUN if i==3 else (SAMPLE_TONES[i] if need&(1<<i) else P.RULE)
  if duty and i<3 and i not in order and not (collected&(1<<i)):fill=fill.lerp(P.PAPER,.63)
  draw_circle(p,21,fill,true,-1,true)
  if i in order:
   var number:=2 if duty and e.duty.handed else order.find(i)+1
   centered(p.x,p.y+7,str(number),39,22,INK)
  else:S.Icons.draw(self,"bag" if i==3 else ("assigned" if collected&(1<<i) else "scan"),p,23,INK)
  var caption:String=FieldText.sample(i) if i<3 else FieldText.t("Camp")
  P.print_at(self,p+Vector2(26,7) if i!=3 else p+Vector2(-57,-33),caption,113,18,INK,0 if i!=3 else 1)
 if camp.visible and rect.grow(-9).has_point(here):
  draw_circle(here,8,P.CREAM)
  draw_circle(here,6,P.HEAD)
