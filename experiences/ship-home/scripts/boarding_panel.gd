# SPDX-License-Identifier: GPL-3.0-or-later
extends "station_counter.gd"
## The cabin fills opposite seats first, in groups of four around a table.
const Deck=preload("mission_deck.gd")
const Photos=preload("resident_portraits.gd")
const Aboard=preload("conversations/aboard.gd")
const Words=preload("game_language.gd")
var seats:Array[Button]=[]
var occupants:Dictionary={}
var proposed:=false

static func caption(source:String)->String:
 return Words.t(source,"quilt-signs")

static func party_label(trip:Dictionary,compact:=false)->String:
 # In the list the department identifies a shift. Keep the complete crew
 # name in the heading and accessible label, with the seat count intact.
 var title:String=trip.title
 if compact and trip.get("shift",false):title=title.trim_suffix(" crew")
 return Aboard.member(title)+"  ·  "+caption("%d seats")%trip.seats

func setup(computer):
 capacity=3
 super.setup(computer)
 for i in Deck.SEATS:seats.append(hit(Rect2(),"",visit.bind(i)))

func visit(i:int):
 if not occupants.has(i):return
 var party:String=occupants[i].id.get_slice("/",0)
 var slot:int=pc.items.find_custom(func(r):return r.get("trip",{}).get("id")==party)
 if slot>=0:pc.select(slot)

func present():
 arrange_counter(176.)
 var w=pc.ship.flight.avionics.world
 var row:Dictionary=pc.items[pc.index]
 if pc.action.visible:
  pc.action.text=Words.t("Accept","payday") if pc.action.text=="Accept" else caption(pc.action.text)
 for i in buttons.size():
  if not buttons[i].visible:continue
  var entry:Dictionary=pc.items[first+i]
  if entry.has("trip"):
   var description:String=w.R.CONTACTS[entry.trip.dest].name+"  "+party_label(entry.trip)
   description+="  "+caption("Waiting" if entry.has("advert") else "Aboard")
   if entry.trip.has("fare"):description+="  "+caption("Pay on arrival")+"  "+Services.t("%d cr")%entry.trip.fare
   buttons[i].accessibility_name=description
  else:buttons[i].accessibility_name=caption(entry.name)+"  "+caption(entry.measure)
 proposed=row.has("advert") and not pc.action.disabled
 var roster:Array=w.travellers(row.trip if proposed else {})
 occupants.clear()
 for i in mini(w.seat_limit,roster.size()):occupants[Deck.BOARDING_ORDER[i]]=roster[i]
 for i in seats.size():
  var b:=seats[i]
  b.hide()
  if i>=w.seat_limit:continue
  var x:=392 if w.seat_limit==4 else (531 if i<4 else 254)
  var j:=i%4
  b.position=Vector2(x+(-76 if j in [0,3] else 10),428 if j<2 else 534)
  b.size=Vector2(66,62)
  if occupants.has(i):
   var id:String=occupants[i].id.get_slice("/",0)
   b.accessibility_name=Aboard.member(occupants[i].label);b.tooltip_text=b.accessibility_name
   b.visible=pc.items.any(func(r):return r.get("trip",{}).get("id")==id)

func _draw():
 if not visible or pc.page!=pc.LOUNGE or pc.items.is_empty():return
 var row:Dictionary=pc.items[pc.index]
 var w=pc.ship.flight.avionics.world
 var trip:Dictionary=row.get("trip",{})
 paper("Passenger lounge","user",pc.latest_label.text)
 for i in buttons.size():
  if not buttons[i].visible:continue
  var entry:Dictionary=pc.items[first+i]
  if entry.has("trip"):
   var waiting:bool=entry.has("advert")
   tile(i,w.R.CONTACTS[entry.trip.dest].name,party_label(entry.trip,true),"user",
    P.SUN if waiting else P.BLUE,HONEY if waiting else OCEAN,caption("Waiting" if waiting else "Aboard"))
  elif entry.id=="willow":tile(i,caption("Travel by shuttle"),entry.measure,"ticket",P.LILAC,PLUM)
  else:tile(i,Words.t("Departures","station"),caption(entry.measure),"clock",P.PEACH,RUST)
 cabin(w,trip)
 if trip.is_empty():
  var public_trip:bool=row.id=="willow"
  heading(caption("Public departures" if public_trip else "Next group"),"ticket" if public_trip else "clock")
  box(Rect2(780,203,401,121),P.PAPER,P.RULE,24)
  S.Icons.draw(self,"ship" if public_trip else "clock",Vector2(980,242),44,P.HEAD)
  centered(980,301,caption(row.measure),373,21,P.HEAD)
  P.lines(self,Rect2(780,351,401,111),caption(row.body),21)
  note()
  return
 heading(Aboard.member(trip.title),"ticket")
 var waiting:=row.has("advert")
 var late:bool=not waiting and trip.due<w.now
 var seconds:int=trip.duration if waiting else absi(trip.due-w.now)
 var duration:=caption("%d min")%ceili(seconds/60.)
 box(Rect2(780,197,401,152),P.PAPER,P.RULE,24)
 draw_dashed_line(Vector2(809,235),Vector2(809,308),P.SEA,2.,5.)
 for i in 2:
  var y:=235+73*i
  draw_circle(Vector2(809,y),11,P.CREAM)
  draw_circle(Vector2(809,y),7,P.SEA,i==1,-1. if i else 2.,true)
  P.print_at(self,Vector2(835,y-7),caption("From" if i==0 else "To"),300,17,P.MUTED)
  P.print_at(self,Vector2(835,y+19),w.R.CONTACTS[trip.origin if i==0 else trip.dest].name,325,23,P.HEAD)
 var distance:float=w.distance_between(trip.origin,trip.dest)
 var cross:bool=w.R.CONTACTS[trip.origin].sector!=w.R.CONTACTS[trip.dest].sector
 if cross:distance=w.R.CONTACTS[trip.origin].p.length()+w.R.CONTACTS[trip.dest].p.length()
 var cruise:String=caption("%s cruise + jump" if cross else "%s cruise")%w.R.cruise_time(distance)
 centered(980,370,w.R.range_text(distance)+"   ·   ~"+cruise,398,17,P.MUTED)
 P.print_at(self,Vector2(781,402),caption("Aim to arrive in" if waiting else "Behind by" if late else "Until target"),165,18,P.MUTED)
 P.print_at(self,Vector2(781,438),duration,166,29,RUST if late else INK)
 if trip.has("fare"):
  P.print_at(self,Vector2(961,402),caption("Pay on arrival"),219,18,P.MUTED,2)
  P.print_at(self,Vector2(961,438),"+"+Services.t("%d cr")%trip.fare,219,29,HONEY,2)
 if waiting and not proposed:
  var missing:int=w.passengers()+trip.seats-w.seat_limit
  var seats_needed:=caption("Free one more seat for the group.") if missing==1 else caption("Free %d more seats for the group.")%missing
  P.lines(self,Rect2(780,470,401,57),seats_needed,19,RUST)
 else:
  var hint:="Accept to bring the group aboard." if waiting else "Dock at the destination to drop them off."
  if waiting and trip.get("shift",false):hint="Take the relief crew to work. They board now."
  if late:hint="Dock to drop the group off. Full fare still applies."
  note(caption(hint))

func cabin(w,trip:Dictionary):
 var left:int=w.seat_limit-occupants.size()
 var status:String=caption("%d seats free")%(w.seat_limit-w.passengers())
 if proposed:status=caption("%d boarding   ·   %d left")%[trip.seats,left]
 draw_dashed_line(Vector2(103,384),Vector2(682,384),P.RULE,2.,6.)
 P.print_at(self,Vector2(100,413),caption("Upper deck"),234,21,P.HEAD)
 P.print_at(self,Vector2(337,413),status,347,19,P.MUTED,2)
 for i in range(0,w.seat_limit,4):
  var p:=seats[i].position+Vector2(76,84)
  box(Rect2(p-Vector2(113,17),Vector2(226,34)),Color("efcca1"),Color("d8aa79"),13)
  centered(p.x,p.y+6,caption("Starboard" if i==0 else "Port"),207,17,HONEY)
 for i in w.seat_limit:
  var r:=seats[i].get_rect()
  var guest:Dictionary=occupants.get(i,{})
  var selected:bool=not trip.is_empty() and not guest.is_empty() and guest.id.get_slice("/",0)==trip.id
  var fill:=P.SUN if selected and proposed else (P.SOFT if selected else P.BLUE if not guest.is_empty() else P.PAPER)
  var edge:=HONEY if selected and proposed else (P.SEA if selected else P.RULE)
  box(r,fill,edge,16,2 if selected else 1)
  var y:=r.position.y+5 if i%4<2 else r.end.y-5
  draw_line(Vector2(r.position.x+12,y),Vector2(r.end.x-12,y),edge,3,true)
  if not guest.is_empty():Photos.draw(self,r.grow(-4),guest,false)
  else:centered(r.get_center().x,r.get_center().y+6,"%02d"%(i+1),52,19,P.MUTED)
