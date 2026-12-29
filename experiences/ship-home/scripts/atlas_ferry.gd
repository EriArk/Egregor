# SPDX-License-Identifier: GPL-3.0-or-later
extends RefCounted
## An estimate at the helm. The ticket office on the pier owns purchases.
const Journey=preload("ferry_journey.gd")
const Line=Journey.Line
const Card=preload("atlas_card.gd")
const Pilot=preload("passage_pilot.gd")
const MAP:=Rect2(627,510,141,48)
const TIMES:=Rect2(778,510,136,48)
const PLAN:=Rect2(924,510,170,48)
const INK:=Color("153b36")
const SEA:=Color("127363")
const BRASS:=Color("8d4c22")
const CREAM:=Color("fff6dc")
const DYES:=[SEA,Color("276285"),Color("704f86"),BRASS,Color("964656")]

static func origin(c)->int:
 var f=c.helm.f
 if f.mode!=f.Mode.BERTH or f.remote_helm or f.expedition.away() or f.get_parent().crew.bridge.guest:return -1
 return f.Regions.BERTH_CONTACT[f.berth]

static func available(c,id:int)->bool:
 if id not in Line.PORTS:return false
 var start:=origin(c)
 return start in Line.PORTS and start!=id

static func t(source:String)->String:return Journey.t(source)

static func text(c,y:int,label:String,ink:=INK,px:=18)->void:
 Card.label(c,Vector2(626,y),label,ink,px,470)

# Crew invitations do not promise a destination or fare. Do not copy a
# ticket, sender or pilot into the atlas, or accept anything from the helm.
static func crew_invited(ship)->bool:
 var link=ship.comms.link
 if not link.online or link.state!="linked" or not link.account or ship.crew.group:return false
 var directory=ship.comms.invitations.directory
 if not directory.player or directory.player!=ship.avatar_client.dispatch_player or directory.subject!=link.account:return false
 if not directory.snapshot_at or directory.busy or Time.get_ticks_msec()>=directory.due or not link.radio.fresh():return false
 for item in directory.tickets:
  if not item.sent and item.kind=="crew" and link.address_book.has(item.peer):return true
 return false

static func advice(c,quote:Dictionary,id:int)->String:
 var ship=c.helm.f.get_parent()
 var wallet=ship.computer.wallet
 var passbook:Dictionary=c.helm.a.world.passage
 var pier:String=Line.PIERS[quote.legs[0].line]
 if not passbook.is_empty():
  if passbook.get("dest",Line.other(passbook.home))==id:
   return t("Ticket issued · Pier %s")%pier
  return t("You already have a ticket · Check at the pier")
 if wallet.pending():return t("Confirming payment…")
 if not ship.store.writable:return t("Save unavailable · No payment taken")
 if wallet.total()<quote.fare:return t("Need %d more credits.")%(quote.fare-wallet.total())
 return t("Buy a return ticket at Pier %s")%pier

static func draw(c,id:int)->void:
 var a=c.helm.a
 var w=a.world
 var start:=origin(c)
 var plan:String=w.passage.get("plan",w.corridor)
 var quote:=Journey.quote(start,id,w.now,plan)
 var home:String=a.CATALOG[start].name
 var destination:String=a.CATALOG[id].name
 var invited:=crew_invited(c.helm.f.get_parent())
 var invite:=t("Crew invite · Stand up and check Invites before boarding")
 c.draw_rect(Rect2(606,98,512,396),CREAM)
 c.draw_rect(Rect2(606,98,512,5),SEA)
 text(c,134,home+"   →   "+destination,INK,23)
 if quote.is_empty():
  text(c,209,t("No through ticket"),BRASS,25)
  if plan not in Line.PLANS:text(c,244,t("Linden is closed · No connection between networks"))
  else:text(c,244,t("No available sailing"))
  text(c,333,t("Your ship"),SEA,20)
  text(c,363,Pilot.cost_line(c.helm.f,id))
  if invited:text(c,397,invite,SEA,17)
  text(c,451,t("Check the flight plan for your ship"),BRASS,19)
  return
 text(c,161,t("Return ticket · %d cr   /   Transfers %d")%[quote.fare,quote.legs.size()-1],SEA)
 for i in quote.legs.size():
  var leg:Dictionary=quote.legs[i]
  var y:int=193+i*56
  var shade:Color=DYES[leg.line]
  c.draw_rect(Rect2(626,y-17,39,41),shade)
  Card.label(c,Vector2(626,y+10),Line.PIERS[leg.line],CREAM,19,39,HORIZONTAL_ALIGNMENT_CENTER)
  Card.label(c,Vector2(678,y),Line.NAMES[leg.line]+"   →   "+a.CATALOG[leg.dest].name,shade,19,417)
  var info:=t("Wait %s   ·   Flight %s   ·   Free seats %d/%d")%[Journey.clock(leg.wait),Journey.clock(leg.flight),leg.free,leg.seats]
  Card.label(c,Vector2(678,y+23),info,INK,16,417)
 c.draw_dashed_line(Vector2(619,346),Vector2(1105,346),Color("baa678"),1.6,6.)
 for edge in [606,1118]:c.draw_circle(Vector2(edge,346),9,c.PANEL)
 var y:=366 if invited else 373
 var stride:=22 if invited else 26
 text(c,y,t("One way %s   ·   Waiting %s")%[Journey.clock(quote.duration),Journey.clock(quote.waiting)],SEA,19)
 text(c,y+stride,t("Your ship")+"   /   "+Pilot.cost_line(c.helm.f,id),INK,17)
 text(c,y+stride*2,t("Ship and cargo stay at %s")%home,INK,17)
 text(c,y+stride*3,t("Seat 01 is reserved for you on each shuttle"),INK,17)
 if invited:text(c,y+stride*4,invite,SEA,17)
 text(c,480,advice(c,quote,id),BRASS,19)
