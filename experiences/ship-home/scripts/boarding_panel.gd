# SPDX-License-Identifier: GPL-3.0-or-later
extends "captain_strip.gd"
## The cabin fills opposite seats first, in groups of four around a table.
const Deck=preload("mission_deck.gd")
const FACES={
 "Casual_Female":preload("res://assets/residents/Casual_Female.png"),
 "OldClassy_Male":preload("res://assets/residents/OldClassy_Male.png"),
 "Kimono_Female":preload("res://assets/residents/Kimono_Female.png")}
var seats:Array[Button]=[]
var occupants:Dictionary={}
var proposed:=false

func setup(computer):
 super.setup(computer)
 for i in Deck.SEATS:seats.append(hit(Rect2(),"",visit.bind(i)))

func visit(i:int):
 if not occupants.has(i):return
 var party:String=occupants[i].id.get_slice("/",0)
 var slot:int=pc.items.find_custom(func(r):return r.get("trip",{}).get("id")==party)
 if slot>=0:pc.select(slot)

func present():
 arrange(87,82)
 var w=pc.ship.flight.avionics.world
 var row:Dictionary=pc.items[pc.index]
 proposed=row.has("advert") and not pc.action.disabled
 var roster:Array=w.travellers(row.trip if proposed else {})
 occupants.clear()
 for i in mini(w.seat_limit,roster.size()):occupants[Deck.BOARDING_ORDER[i]]=roster[i]
 for i in seats.size():
  var b:=seats[i]
  b.hide()
  if i>=w.seat_limit:continue
  var x:=860 if w.seat_limit==4 else (984 if i<4 else 736)
  var j:=i%4
  b.position=Vector2(x+(j%2 if j<2 else 1-j%2)*106,248 if j<2 else 420)
  b.size=Vector2(96,96)
  if occupants.has(i):
   var id:String=occupants[i].id.get_slice("/",0)
   b.accessibility_name=occupants[i].label;b.tooltip_text=b.accessibility_name
   b.visible=pc.items.any(func(r):return r.get("trip",{}).get("id")==id)

func _draw():
 if not visible or pc.page!=pc.LOUNGE or pc.items.is_empty():return
 chrome()
 var row:Dictionary=pc.items[pc.index]
 var w=pc.ship.flight.avionics.world
 var trip:Dictionary=row.get("trip",{})
 var ink:=S.GOLD if row.has("advert") else S.AQUA
 for i in buttons.size():
  if not buttons[i].visible:continue
  var entry:Dictionary=pc.items[first+i]
  var r:=buttons[i].get_rect()
  var active:bool=first+i==pc.index
  var tone:=S.GOLD if entry.has("advert") else (S.AQUA if entry.has("dest") else ICE)
  box(r,S.BG.lerp(tone,.16 if active else .04),tone if active else S.LINE,14,2 if active else 1)
  badge(r.position+Vector2(39,41),"user" if entry.has("trip") else ("ticket" if entry.id=="willow" else "clock"),tone)
  var caption:String=entry.name
  var sub:String=entry.measure
  if entry.has("trip"):
   caption=w.R.CONTACTS[entry.trip.dest].name
   sub=("Waiting" if entry.has("advert") else "Aboard")+"   ·   %d seats"%entry.trip.seats
  strong(r.position+Vector2(78,35),caption,r.size.x-92,23,S.INK)
  text(r.position+Vector2(78,63),sub,r.size.x-94,18,tone)
 # Perforated ticket with separate payment and time fields.
 box(Rect2(42,186,640,408),WELL,Color(ink,.56),21)
 box(Rect2(42,186,640,80),S.BG.lerp(ink,.15),Color(ink,.49),17)
 badge(Vector2(92,226),"ticket",ink)
 strong(Vector2(137,235),trip.get("title",row.name),514,28,S.INK)
 if not trip.is_empty():
  route(Rect2(64,283,598,78),w.R.CONTACTS[trip.origin].name,w.R.CONTACTS[trip.dest].name,ink)
  prose(Rect2(71,379,584,115),row.body,19,S.MUTED)
 else:
  strong(Vector2(74,327),row.measure,564,24,ICE)
  prose(Rect2(74,357,570,134),row.body,20,S.MUTED)
 draw_dashed_line(Vector2(53,502),Vector2(669,502),Color(ink,.48),1.5,7.)
 for x in [42,682]:draw_circle(Vector2(x,502),13,S.BG)
 var timing:="Check schedule"
 if trip.has("duration"):timing="%d min"%ceili(trip.duration/60.)
 elif trip.has("due"):timing=row.body.get_slice(".",0)
 S.Icons.draw(self,"clock",Vector2(93,549),32,ink)
 text(Vector2(128,557),timing,264,22,S.INK)
 if trip.has("fare"):
  text(Vector2(386,536),"ON ARRIVAL",263,16,S.MUTED,HORIZONTAL_ALIGNMENT_RIGHT)
  text(Vector2(386,572),"+%d cr"%trip.fare,263,30,S.GOLD,HORIZONTAL_ALIGNMENT_RIGHT)
 # Project all or none of the boarding party. No phantom occupants on a full ship.
 box(Rect2(701,186,535,408),WELL,S.LINE,21)
 strong(Vector2(732,226),"Upper deck",235,24,S.INK)
 text(Vector2(950,225),"%d / %d aboard"%[w.passengers(),w.seat_limit],254,19,S.AQUA,HORIZONTAL_ALIGNMENT_RIGHT)
 for index in range(0,w.seat_limit,4):
  var p:=seats[index].position+Vector2(101,133)
  box(Rect2(p-Vector2(100,24),Vector2(200,48)),Color("473734"),Color("936b50"),15)
  center(p+Vector2(0,7),"Starboard" if index==0 else "Port",185,18,Color("fad9ac"))
 for i in w.seat_limit:
  var r:=seats[i].get_rect()
  var guest:Dictionary=occupants.get(i,{})
  var highlight:bool=not trip.is_empty() and not guest.is_empty() and guest.id.get_slice("/",0)==trip.id
  var tone:=ink if highlight else (ICE if not guest.is_empty() else S.LINE)
  box(r,WELL.lerp(tone,.16),tone,20,2)
  var y:=r.position.y+7 if i%4<2 else r.end.y-7
  draw_line(Vector2(r.position.x+16,y),Vector2(r.end.x-16,y),tone,4,true)
  if not guest.is_empty() and FACES.has(guest.model):
   draw_texture_rect(FACES[guest.model],r.grow(-7),false)
  else:center(r.get_center()+Vector2(0,6),"%02d"%(i+1),70,20,S.MUTED)
 var key:="Seats open   %d"%(w.seat_limit-w.passengers())
 if proposed:key="%d boarding   ·   %d seats left"%[trip.seats,w.seat_limit-occupants.size()]
 elif row.has("advert"):key="Need %d more seats for this group"%(w.passengers()+trip.seats-w.seat_limit)
 elif row.has("dest"):key="%d aboard   ·   %s"%[trip.seats,trip.title]
 center(Vector2(968,565),key,480,21,S.ROSE if row.has("advert") and not proposed else ink)
