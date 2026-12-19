# SPDX-License-Identifier: GPL-3.0-or-later
extends "station_counter.gd"
## Draw the same itinerary as the ticket office. The current leg comes from
## the paid ticket, including return journeys and historic single-line tickets.
const Line=preload("public_line.gd")
const COLOURS:=[P.SEA,OCEAN,PLUM,HONEY]
var has_map:=false
const Ticket=preload("transit_desk.gd")
var stops:Array=[]
var current:=0

func present():
 arrange_counter()
 var ticket=pc.previews.get_child(0) if pc.previews.visible and pc.previews.get_child_count()>0 else null
 has_map=ticket is Ticket and ticket.stops.size()>1
 if has_map:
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
  if entry.has("fare") or entry.id=="ticket":
   coupon(i,entry,ticket_title(entry,title))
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

# A paid row describes the immediate crossing. Print the destination for
# this entire direction of travel, even when the refund row is selected.
func destination_label(entry:Dictionary)->String:
 return entry.name.get_slice("  ·  ",0).trim_prefix("Your passage · ")

func ticket_title(entry:Dictionary,title:String)->String:
 if entry.id!="ticket":return title
 var w=pc.ship.flight.avionics.world
 var trip:=Line.itinerary(w.passage)
 var half:=trip.size()>>1
 var end:int=trip[half] if Line.progress(w.passage)<half else trip.back()
 return w.R.CONTACTS[end].name

# The stub stays part of the hit target. Its printed price turns into the
# reserved seat only after the actual passage has been saved.
func coupon(i:int,entry:Dictionary,destination:String):
 var r:=buttons[i].get_rect()
 var selected:bool=first+i==pc.index
 var paid:bool=entry.id=="ticket"
 var tall:=r.size.y>=120. and paid
 var ink:=P.SEA if selected else Color("b8c6b6")
 var paper:=P.SOFT if selected else P.PAPER
 var line:=Line.PIERS.find(entry.pier)
 var dye:Color=COLOURS[line] if line>=0 else OCEAN
 var center:=r.get_center().y
 var seam:=r.end.x-122.
 var stub:=seam+61.
 var x:=r.position.x+98.
 var border:=3 if selected else 1
 box(r,paper,Color.TRANSPARENT,15)
 var tab:=Rect2(seam,r.position.y,122,r.size.y)
 var fill:=P.SUN if paid else dye.lerp(P.CREAM,.78)
 box(tab,fill,Color.TRANSPARENT,15)
 draw_rect(Rect2(tab.position,Vector2(22,r.size.y)),fill)
 box(r,Color.TRANSPARENT,ink,15,border)
 draw_dashed_line(Vector2(seam,r.position.y+10),Vector2(seam,r.end.y-10),Color(dye,.63),2.,5.)
 for edge in [r.position.y,r.end.y]:
  var angle:=0. if edge==r.position.y else PI
  var punch:=Vector2(seam,edge)
  draw_circle(punch,10,P.CREAM,true,-1,true)
  draw_arc(punch,10,angle,angle+PI,18,ink,border,true)
 var stamp:=Vector2(r.position.x+47.,center)
 box(Rect2(stamp-Vector2(32,32),Vector2(64,64)),dye,dye,11)
 centered(stamp.x,center-8,"PIER",60,14,P.CREAM)
 centered(stamp.x,center+22,entry.pier,60,31,P.CREAM)
 if tall:
  var next:=destination_label(entry)
  P.print_at(self,Vector2(x,center-34),"Next  ·  "+next if next!=destination else entry.vessel,seam-x-18,19,dye)
  draw_dashed_line(Vector2(x,center-23),Vector2(seam-24,center-23),Color(dye,.42),1.5,4.)
 P.print_at(self,Vector2(x,center-1 if not tall else center+7),destination,seam-x-16,25,INK,0,1000)
 P.print_at(self,Vector2(x,center+25 if not tall else center+38),entry.measure,seam-x-16,19,P.HEAD if selected else P.MUTED)
 if paid:
  draw_circle(Vector2(stub,center-15),18,P.HEAD,true,-1,true)
  S.Icons.draw(self,"assigned",Vector2(stub,center-15),23,P.CREAM)
  centered(stub,center+22,"PAID",102,20,P.HEAD)
  if tall:centered(stub,center+43,"Seat 01",102,16,HONEY)
 else:
  centered(stub,center-6,"RETURN",101,15,dye)
  centered(stub,center+24,"%d cr"%entry.fare,104,25,INK)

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
  elif not pc.action.disabled:note("Your return trip is included.")
  else:note()
