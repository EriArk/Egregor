# SPDX-License-Identifier: GPL-3.0-or-later
extends "station_counter.gd"
## Draw the same itinerary as the ticket office. The current leg comes from
## the paid ticket, including return journeys and historic single-line tickets.
const Line=preload("public_line.gd")
const COLOURS:=[P.SEA,OCEAN,PLUM,HONEY]
var has_map:=false
var stops:Array=[]
var current:=0

func present():
 arrange_counter()
 has_map=pc.previews.visible and pc.previews.get_child_count()>0
 if has_map:
  var ticket=pc.previews.get_child(0)
  stops=ticket.stops;current=ticket.current
 else:
  stops=[];current=0

func symbol(row:Dictionary)->String:
 if row.id=="refund":return "back"
 if row.id=="recall":return "ship"
 if row.has("field_op"):return "scan"
 if row.id=="stock":return "cargo"
 return row.get("symbol","ticket")

func _draw():
 if not visible or pc.page!=pc.PASSAGE or pc.field_only or pc.items.is_empty():return
 var w=pc.ship.flight.avionics.world
 var row:Dictionary=pc.items[pc.index]
 var port:int=pc.ship.passage_site()
 var location:String=w.R.CONTACTS[port].name if port in Line.PORTS else pc.latest_label.text
 if Line.travelling(w.passage):location="Aboard "+Line.NAMES[Line.route(w.passage)]
 paper("Shuttle tickets","ticket",location)
 for i in buttons.size():
  if not buttons[i].visible:continue
  var entry:Dictionary=pc.items[first+i]
  var title:String=entry.name.get_slice("  ·  ",0)
  if entry.has("fare"):
   tile(i,title,entry.measure,"ticket",P.BLUE,OCEAN,"%d cr"%entry.fare)
  elif entry.id=="ticket":
   tile(i,title.trim_prefix("Your passage · "),entry.measure,"assigned",P.SUN,HONEY,"Paid")
  elif entry.id=="refund":tile(i,"Cancel ticket",entry.measure,"back",P.PEACH,RUST)
  else:tile(i,title,entry.measure,symbol(entry),P.LILAC,PLUM)
 if has_map:
  itinerary(w,row)
 else:
  heading(row.name,symbol(row),P.LILAC,PLUM)
  box(Rect2(780,201,401,102),P.PAPER,P.RULE,21)
  S.Icons.draw(self,symbol(row),Vector2(820,252),43,PLUM)
  P.lines(self,Rect2(863,228,299,63),row.measure,21,P.HEAD)
  P.lines(self,Rect2(780,325,401,140),row.body,20)
  note()

func itinerary(w,row:Dictionary):
 var buying:=row.has("fare")
 var back:bool=not buying and Line.progress(w.passage)>=stops.size()-1
 heading("Shuttle route" if buying else ("Return trip" if back else "Outbound"),"ticket",P.BLUE,OCEAN)
 var pitch:=minf(81.,187./(stops.size()-1))
 var start:=211.+(187.-pitch*(stops.size()-1))*.5
 var total:=0
 var plan:String=w.passage.get("plan",w.corridor)
 for i in stops.size():
  var at:=Vector2(799,start+i*pitch)
  if i<stops.size()-1:
   var line:=Line.route_at(stops,i)
   var tone:Color=P.RULE if i<current else COLOURS[line]
   draw_line(at,at+Vector2(0,pitch),tone,5.,true)
   var duration:=Line.period(line,plan)-Line.DWELL
   total+=duration
   var leg:="Pier %s   ·   %s"%[Line.PIERS[line],Line.NAMES[line]]
   P.print_at(self,at+Vector2(26,pitch*.5+6),leg,217,17,P.MUTED if i<current else tone)
   P.print_at(self,at+Vector2(248,pitch*.5+6),"%d m %02d s"%[duration/60,duration%60],126,17,P.MUTED,2)
  draw_circle(at,12,P.CREAM)
  draw_circle(at,9,P.SEA if i>=current else P.RULE,true,-1,true)
  draw_circle(at,5,P.SUN if i==current else P.CREAM,true,-1,true)
  P.print_at(self,at+Vector2(26,7),w.R.CONTACTS[stops[i]].name,348,21,P.MUTED if i<current else INK,0,1000)
 divider(425)
 if buying:
  P.print_at(self,Vector2(780,458),"Return included",227,20,P.HEAD)
  P.print_at(self,Vector2(1015,458),"%d credits"%row.fare,166,23,HONEY,2)
  var hint:="Full refund before boarding."
  if pc.action.disabled:
   var missing:int=row.fare-pc.wallet.total()
   hint=pc.wallet.PENDING if pc.wallet.pending() else "You need %d more credits."%missing
  elif stops.size()>2:hint=("%d transfer%s   ·   %d min %02d s each way.\n"%[stops.size()-2,"" if stops.size()==3 else "s",total/60,total%60])+hint
  note(hint)
 else:
  P.print_at(self,Vector2(780,458),"Pier %s   ·   %s"%[row.pier,row.vessel],400,22,P.HEAD)
  if Line.travelling(w.passage):
   if current+2<stops.size():
    var next:=Line.route_at(stops,current+1)
    note("Change to %s at Pier %s."%[Line.NAMES[next],Line.PIERS[next]])
   else:note("Your ship is at %s."%pc.ship.flight.NAMES[pc.ship.flight.berth])
  elif not pc.action.disabled:note("Seat 01 reserved. All crossings are paid.")
  else:note()
