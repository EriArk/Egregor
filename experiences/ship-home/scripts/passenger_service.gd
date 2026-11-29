# SPDX-License-Identifier: GPL-3.0-or-later
extends RefCounted
## Station timetable, in seconds of the captain's regional simulation.
const R:=preload("res://scripts/egregore_regions.gd")
const SHIFT:=600

static func station(site:int) -> bool:
 return site>=0 and site<R.CONTACTS.size() and R.CONTACTS[site].kind=="station"

static func departure(origin:int,now:int) -> Dictionary:
 if not station(origin):return {}
 var local:Array[int]=[]
 var connections:Array[int]=[]
 var sector:int=R.CONTACTS[origin].sector
 for dest:int in R.BERTH_CONTACT:
  if dest==origin or not station(dest):continue
  var next:int=R.CONTACTS[dest].sector
  if sector==next:local.append(dest)
  elif R.linked(sector,next):connections.append(dest)
 var ports:=local+connections
 if ports.is_empty():return {}
 var slot:=floori(float(now)/SHIFT)
 var dest:=ports[slot%ports.size()]
 var end:Dictionary=R.CONTACTS[dest]
 var start:Vector3=R.CONTACTS[origin].p
 var distance:=start.distance_to(end.p)
 var handling:=150
 if end.sector!=sector:
  # The shift lands at the regional gate, then cruise covers the final leg.
  distance=start.length()+end.p.length();handling+=100
 return {"id":"line-%d-%d"%[origin,slot],"origin":origin,"dest":dest,"slot":slot,
  "seats":2+(origin+slot)%3,"duration":handling+ceili(1.4*distance/R.CRUISE_SPEED),
  "title":["Station crew","Survey team","Relief crew"][(origin+slot)%3]}

static func member(party:String,title:String,index:int) -> Dictionary:
 var id:="%s/%d"%[party,index]
 var model:String=["Casual_Female","OldClassy_Male","Kimono_Female"][id.sha256_text().substr(0,4).hex_to_int()%3]
 return {"id":id,"label":"%s · %d"%[title,index+1],"model":model,
  "uniform":Color("6b918f") if index%2==0 else Color("ae785a")}

static func shift_en_route(world,site:int) -> bool:
 for party:Dictionary in world.guest_parties.values():
  var ticket:Dictionary=party.get("ticket",{})
  if ticket.get("shift",false) and ticket.dest==site:return true
 return false

static func candidate(world,origin:int) -> Dictionary:
 var run:=departure(origin,world.now)
 if run.is_empty() or world.departures.get(str(origin),-1)>=run.slot:return {}
 var service:Dictionary=world.port_service(run.dest)
 if service.is_empty():return run
 if world.duty.has(str(int(run.dest))) or shift_en_route(world,run.dest):return {}
 # A published fare is a promise. Stock changes only affect new requests.
 if not world.fare_offers.has(str(origin)):
  var buyer:Dictionary=world.ports[str(int(run.dest))]
  if world.Yard.queued_batches(buyer,world.MAX_STOCK,service)<world.Yard.RELIEF_BATCHES:return {}
 run.title=service.title+" crew";run.shift=true
 return run

# The receiving port hires the whole group. Quote local credits per occupied seat.
static func fare(run:Dictionary) -> int:
 return int(run.seats)*(4+ceili(float(run.duration)/60.0))

static func offer(world,origin:int) -> Dictionary:
 var run:=candidate(world,origin)
 if run.is_empty():return {}
 var key:=str(origin)
 if not world.fare_offers.has(key):
  var dest:=str(int(run.dest))
  var buyer:Dictionary=world.ports[dest]
  var freight:Dictionary=world.jobs.get(dest,{})
  var committed:int=0 if freight.is_empty() else world.purchase_total(freight)
  var price:=fare(run)
  if buyer.credits-committed<price:return {}
  buyer.credits-=price
  world.fare_offers[key]={"dest":int(run.dest),"fare":price}
 run.fare=world.fare_offers[key].fare
 return run

static func release_offers(world,destination:=-1) -> void:
 for origin:String in world.fare_offers.keys():
  var hold:Dictionary=world.fare_offers[origin]
  if destination>=0 and hold.dest!=destination:continue
  world.ports[str(int(hold.dest))].credits+=int(hold.fare)
  world.fare_offers.erase(origin)

static func held_at(world,site:int) -> int:
 var total:=0
 for hold:Dictionary in world.fare_offers.values():
  if hold.dest==site:total+=int(hold.fare)
 for party:Dictionary in world.guest_parties.values():
  var ticket:Dictionary=party.get("ticket",{})
  if ticket.get("dest",-1)==site:total+=int(ticket.get("fare",0))
 return total

static func board(world,site:int,advert:String) -> bool:
 var scheduled:=candidate(world,site)
 if scheduled.is_empty() or scheduled.id!=advert or scheduled.seats>world.Deck.SEATS-world.passengers():return false
 var run:=offer(world,site)
 if run.is_empty():return false
 if not world.embark_party(run.id,run.title,run.seats):return false
 world.guest_parties[run.id].ticket={"origin":site,"dest":run.dest,"slot":run.slot,"due":world.now+run.duration,"shift":run.get("shift",false),"fare":run.fare}
 world.fare_offers.erase(str(site))
 if run.get("shift",false):release_offers(world,run.dest)
 world.departures[str(site)]=run.slot
 return true

static func arrive(world,site:int) -> String:
 var receipts:=PackedStringArray()
 for id:String in world.guest_parties.keys():
  var party:Dictionary=world.guest_parties[id]
  var ticket:Dictionary=party.get("ticket",{})
  if ticket.is_empty() or ticket.dest!=site:continue
  var status:="on time" if world.now<=ticket.due else "late"
  var text:="%s from %s · %d arrived %s."%[party.title,R.CONTACTS[int(ticket.origin)].name,party.seats,status]
  if ticket.get("shift",false):
   world.duty[str(site)]={"origin":int(ticket.origin),"slot":int(ticket.slot),"seats":int(party.seats),"until":world.now+SHIFT}
  world.record_delivery(id,"passengers",int(ticket.origin),site,int(party.seats),status)
  if ticket.has("fare"):
   var payment:=int(ticket.fare)
   world.captain_credits+=payment
   world.deliveries.back().paid=payment
   text+=" +%d local credits."%payment
   ticket.erase("fare")
  world.disembark_party(id)
  world.report(site,text)
  receipts.append(text)
 return "\n".join(receipts)
