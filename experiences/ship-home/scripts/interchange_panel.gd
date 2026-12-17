# SPDX-License-Identifier: GPL-3.0-or-later
extends "office_strip.gd"
## Each lamp opens a real assignment. Selection never submits a vote.
const Line=preload("public_line.gd")
const Office=preload("transit_office.gd")
const H=preload("instrument_hardware.gd")
var nodes:Array[Button]=[]
var ids:Array=[]

func setup(computer):
 super.setup(computer)
 for i in 8:nodes.append(hit(Rect2(),"",inspect.bind(i)))

func inspect(i:int):
 if i<ids.size() and ids[i]>=0:pc.select(ids[i])

func present():
 display(94,78)
 var row:Dictionary=pc.items[pc.index]
 ids.clear()
 var ballot:bool=row.item in Line.PLANS or pc.captain_freight.office.state.get("phase")=="ballot"
 var route:bool=pc.ship.flight.avionics.world.corridor!="" and not ballot
 var keys:Array=Line.PLANS.keys() if ballot else (["port-0","port-1","port-15","port-19","port-14"] if route else Office.JOBS.keys())
 var width:float=1140./keys.size()
 for i in nodes.size():
  var b:=nodes[i]
  b.visible=i<keys.size() and row.item!="refresh"
  if not b.visible:continue
  var idx:int=pc.items.find_custom(func(r):return r.get("item")==keys[i])
  ids.append(idx)
  b.position=Vector2(72+width*i,223);b.size=Vector2(width-8,121)
  b.disabled=idx<0
  if idx>=0:b.accessibility_name=pc.items[idx].name

func card(row:Dictionary)->Array:
 var tone:Color=S.AQUA if row.available else S.MUTED
 if row.works=="withdraw":tone=S.ROSE
 if row.get("item","") in Line.PLANS:tone=S.GOLD
 return [row.symbol,tone,row.name,row.measure]

func _draw():
 if not visible or pc.page!=pc.WORKS or pc.items.is_empty():return
 ribbon()
 var row:Dictionary=pc.items[pc.index]
 var office=pc.captain_freight.office
 var done:Dictionary=office.state.get("done",{})
 var active:Dictionary=office.state.get("active",{})
 var opening:String=pc.ship.flight.avionics.world.corridor
 var ballot:=ids.size()==3
 var route:=ids.size()==5
 var title:="SERVICE PLANS" if ballot else ("PIER NETWORK" if route else "CONSTRUCTION")
 text(Vector2(47,205),title,360,16,S.MUTED)
 text(Vector2(689,205),"LANTERN BIOSTATION     /     MERIDIAN RIFT",542,16,ICE,HORIZONTAL_ALIGNMENT_RIGHT)
 H.bezel(self,Rect2(42,213,1194,141),14)
 if ids.is_empty():
  center(Vector2(640,295),row.measure,931,27,ICE)
 for i in ids.size():
  var rect:=nodes[i].get_rect()
  var c:=rect.get_center()
  if ids[i]<0:continue
  var item:Dictionary=pc.items[ids[i]]
  var chosen:bool=ids[i]==pc.index
  var key:String=item.item
  var ink:Color=S.GOLD if chosen else (S.AQUA if key in done or key==opening else (ICE if key in active else S.MUTED))
  box(rect,FACE.lerp(ink,.14 if chosen else .0),ink if chosen else S.LINE,11,2 if chosen else 1)
  if ballot:
   var plan:Dictionary=Line.PLANS[key]
   var votes:Dictionary=office.state.get("options",{})
   var selected:bool=key==office.state.get("choice","")
   var tag:="In service" if key==opening else ("Your vote" if selected else str(votes.get(key,0))+" votes")
   strong(c+Vector2(-159,-21),plan.title,203,22,ink)
   text(c+Vector2(40,-21),tag,121,17,S.GOLD if selected else S.MUTED,HORIZONTAL_ALIGNMENT_RIGHT)
   for j in 3:
    var p:=c+Vector2(-143+113*j,24)
    S.Icons.draw(self,["clock","friends","cargo"][j],p,25,S.TONES[j])
    text(p+Vector2(21,7),[str(plan.time)+" s",str(plan.seats),str(plan.cargo)][j],76,19,S.INK)
  else:
   var complete:=done.has(key)
   var at:Vector2=c-Vector2(0,12)
   draw_circle(at,27,WELL)
   S.Icons.draw(self,item.symbol,at,28,ink)
   H.lamp(self,rect.position+Vector2(18,17),S.AQUA if complete else ICE,route or key in active or complete)
   if complete:S.Icons.draw(self,"assigned",Vector2(rect.end.x-20,rect.position.y+19),21,S.AQUA)
   center(c+Vector2(0,38),item.name.get_slice("   ·   ",0),rect.size.x-8,17,S.INK)
 box(Rect2(42,371,1194,222),WELL,S.LINE,16)
 var traffic:=row.has("traffic")
 strong(Vector2(71,419),row.name,490,27,S.INK)
 text(Vector2(72,454),pc.figures.text,490,20,S.GOLD)
 if traffic:
  var widget=pc.previews.get_child(0)
  for i in widget.counters.size():
   var item:Array=widget.counters[i]
   var tile:=Rect2(68+166*i,485,158,83)
   box(tile,FACE,S.LINE,11)
   center(tile.position+Vector2(79,26),item[2],148,16,S.MUTED)
   S.Icons.draw(self,item[0],tile.position+Vector2(36,55),25,S.AQUA)
   center(tile.position+Vector2(94,64),str(item[1]),82,24,S.INK)
 else:
  var left:String="Linden     /     Pier 05" if opening!="" else ("%d of 8 jobs completed"%done.size() if not office.state.is_empty() else "Awaiting council data")
  text(Vector2(74,521),left,446,20,S.MUTED)
  if not office.state.is_empty() or opening!="":H.meter(self,Rect2(74,543,411,12),1. if opening!="" else done.size()/8.,8,S.AQUA)
 prose(Rect2(597,396,602,177),pc.description.text,21,S.INK)
