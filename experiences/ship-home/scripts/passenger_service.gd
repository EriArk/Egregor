# SPDX-License-Identifier: GPL-3.0-or-later
extends RefCounted
## Station timetable, in seconds of the captain's regional simulation.
const R:=preload("res://scripts/egregore_regions.gd")
const Yard:=preload("yard_production.gd")
const Terms:=preload("passenger_lines/terms.gd")
const Income=Terms.Income
const Reading=preload("passenger_lines/reading.gd")
const Lines:=preload("passenger_lines/desk.gd")
const Order:=preload("passenger_lines/order.gd")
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

static func signed_at(world,site:int) -> bool:
 return world.fare_offers.get(str(site),{}).has("slot")

static func shift_en_route(world,site:int) -> bool:
 if not world.commuters.is_empty() and world.commuters.dest==site:return true
 for hold:Dictionary in world.fare_offers.values():
  if hold.get("shift",false) and hold.dest==site:return true
 for party:Dictionary in world.guest_parties.values():
  var ticket:Dictionary=party.get("ticket",{})
  if ticket.get("shift",false) and ticket.dest==site:return true
 return false

static func candidate(world,origin:int) -> Dictionary:
 if signed_at(world,origin):return {}
 var time:int=world.now
 if Reading.active(world,origin):
  time=int(world.fare_offers[str(origin)].window)*SHIFT
 var run:=departure(origin,time)
 if run.is_empty() or world.departures.get(str(origin),-1)>=run.slot:return {}
 var service:Dictionary=world.port_service(run.dest)
 if service.is_empty():return run
 if world.duty.has(str(int(run.dest))) or shift_en_route(world,run.dest) or Reading.competing(world,origin,run.dest):return {}
 # A published fare is a promise. Stock changes only affect new requests.
 if not world.fare_offers.has(str(origin)):
  var buyer:Dictionary=world.ports[str(int(run.dest))]
  if world.Yard.queued_batches(buyer,world.MAX_STOCK,service)<world.Yard.RELIEF_BATCHES:return {}
 run.title=service.title+" crew";run.shift=true
 return run

# Only a captain's charter uses this price. Willow still bills per seat.
static func fare(run:Dictionary) -> int:
 return Income.base(run) if not run.is_empty() else 0

# Keep seat 01 for a public ticket. A work party travels together.
static func regular_crossing(world,run:Dictionary) -> Dictionary:
 if not run.get("shift",false) or run.origin not in world.Line.ROUTES[0] or world.Line.other(run.origin)!=run.dest:return {}
 var start:int=world.now+world.Line.wait_at(run.origin,world.now)
 var ferry:Dictionary=world.Line.service(start)
 if floori(float(ferry.leave)/SHIFT)!=run.slot:return {}
 return ferry

static func rides_public(world,run:Dictionary) -> bool:
 if not run.is_empty() and Reading.active(world,run.origin):return false
 var ferry:=regular_crossing(world,run)
 return not ferry.is_empty() and run.seats<=world.Line.CAPACITY-1-ferry.riders

static func tick_public(world) -> void:
 Reading.expire(world)
 var line=world.Line
 if world.now%line.LEG==0 and not world.commuters.is_empty():
  var crew:Dictionary=world.commuters
  world.duty[str(int(crew.dest))]={"origin":crew.origin,"slot":crew.slot,"seats":crew.seats,"until":world.now+SHIFT}
  world.report(crew.dest,"Willow delivered %d relief workers."%crew.seats)
  world.commuters={}
 if world.now%line.LEG!=line.DWELL:return
 var ferry:Dictionary=line.service(world.now)
 if Reading.active(world,ferry.origin):return
 var run:=candidate(world,ferry.origin)
 if not run.get("shift",false) or run.dest!=ferry.dest or run.seats>line.CAPACITY-1-ferry.riders:return
 var buyer:Dictionary=world.ports[str(int(run.dest))]
 var hold:Dictionary=world.fare_offers.get(str(int(run.origin)),{})
 var cost:int=line.FARE*run.seats
 if world.available_credits(run.dest)+int(hold.get("fare",0))<cost:return
 release_offers(world,run.dest)
 buyer.credits-=cost;world.ports[str(int(run.origin))].credits+=cost
 world.departures[str(int(run.origin))]=run.slot
 world.commuters={"origin":run.origin,"dest":run.dest,"slot":run.slot,"seats":run.seats,"leg":ferry.number}
 world.report(run.origin,"%s boarded Willow for %s."%[run.title,R.CONTACTS[run.dest].name])

# A concourse can display the people without withdrawing from its buyer.
static func preview(world,origin:int) -> Dictionary:
 var run:=candidate(world,origin)
 if run.is_empty() or rides_public(world,run):return {}
 var quote:=Terms.quote(world,run)
 if quote.is_empty() or not world.ports.has(str(int(run.dest))):return {}
 var held:Dictionary=world.fare_offers.get(str(origin),{})
 if held.has("window"):
  return quote if held=={"dest":run.dest,"fare":quote.base_fare,"window":run.slot} else {}
 var funds:int=world.new_work_budget(run.dest)
 if held.get("dest",-1)==run.dest:funds+=int(held.fare)
 return quote if funds>=quote.base_fare else {}

static func offer(world,origin:int) -> Dictionary:
 Reading.expire(world)
 var key:=str(origin)
 var held:Dictionary=world.fare_offers.get(key,{})
 # Old unsigned advertisements can be requoted. Never replace a signature.
 if not held.is_empty() and not held.has("window") and not held.has("slot"):
  Reading.refund(world,key)
 var quote:=preview(world,origin)
 if quote.is_empty() or world.fare_offers.has(key):return quote
 world.ports[str(int(quote.dest))].credits-=quote.base_fare
 world.fare_offers[key]={"dest":int(quote.dest),"fare":quote.base_fare,"window":int(quote.slot)}
 return quote

static func release_offers(world,destination:=-1) -> void:
 for origin:String in world.fare_offers.keys():
  var hold:Dictionary=world.fare_offers[origin]
  if hold.has("slot") or Reading.active(world,int(origin)):continue
  if destination>=0 and hold.dest!=destination:continue
  Reading.refund(world,origin)

static func held_at(world,site:int) -> int:
 var total:=0
 for hold:Dictionary in world.fare_offers.values():
  if hold.dest==site:total+=int(hold.fare)
 for party:Dictionary in world.guest_parties.values():
  var ticket:Dictionary=party.get("ticket",{})
  if ticket.get("dest",-1)==site:total+=int(ticket.get("fare",0))
 return total

static func board(world,site:int,advert:String,shown:Dictionary={}) -> bool:
 return Terms.accept(world,site,advert,shown,false)

static func valid_ticket(ticket:Dictionary,booked:Dictionary,now:int) -> bool:
 if booked.is_empty():return false
 var base:=fare(booked) if ticket.has(Income.SIGNED) else Income.legacy(booked)
 return Terms.valid(ticket,booked,now,base,SHIFT,Yard.recipe_at(R.CONTACTS[booked.dest]))

# Called after duty and Willow, before the cabin. Reserve a signed shift in
# the very same set, and count the buyer's net liability once.
static func valid_offers(v:Dictionary,shifts:Dictionary) -> int:
 var offers:Variant=v.get("fare_offers")
 if not offers is Dictionary or offers.size()>R.BERTH_CONTACT.size():return -1
 var slot:=floori(float(v.now)/SHIFT)
 var logbook:Dictionary=v.get("departures",{})
 var signed:Dictionary={}
 var total:=0
 for key in offers:
  var hold:Variant=offers[key]
  if not key is String or str(int(key))!=key or not station(int(key)) or not hold is Dictionary:return -1
  if not hold.has("slot"):
   var window:Variant=hold.get("window",slot)
   if not Terms.whole(window,0,slot) or hold.size()!=(3 if hold.has("window") else 2):return -1
   var run:=departure(int(key),int(window)*SHIFT)
   if run.is_empty() or hold.get("dest")!=run.dest or logbook.get(key,-1)>=window:return -1
   var base:=fare(run) if hold.has("window") else Income.legacy(run)
   if base<=0:return -1
   if not Terms.whole(hold.get("fare"),base,base):return -1
   total+=base
   continue
  if not signed.is_empty() or hold.has("origin") or not hold.has("tier") or not Terms.whole(hold.slot,0,slot):return -1
  signed=departure(int(key),int(hold.slot)*SHIFT)
  if logbook.get(key)!=hold.slot or not valid_ticket(hold,signed,int(v.now)):return -1
  if not Order.open(hold,int(key),v.get("record",{}).get("marks",{})):return -1
  if hold.shift:
   var site:=str(int(hold.dest))
   if shifts.has(site):return -1
   shifts[site]=true
  total+=int(hold.fare)
 var parties:Dictionary=v.get("guest_parties",{})
 if not Order.valid_book(v,parties,signed):return -1
 for id in parties:
  if not id is String:return -1
  var ticket:Dictionary=parties[id].get("ticket",{})
  if ticket.has(Income.SIGNED) and not matches(id,parties[id],int(v.now)):return -1
 if not signed.is_empty():
  if parties.has(signed.id):return -1
  for hold:Dictionary in offers.values():
   if not hold.has("slot") and hold.dest==signed.dest and shifts.has(str(int(signed.dest))):return -1
  for party in parties.values():
   if not party is Dictionary or not party.get("ticket",{}) is Dictionary:return -1
   if party.get("ticket",{}).get("origin")==signed.origin:return -1
 return total

static func restore_numbers(world) -> void:
 Terms.normalize(world)

# Require the original group, not just a destination and a positive fee.
static func matches(id:String,party:Dictionary,now:int) -> bool:
 var ticket:Dictionary=party.get("ticket",{})
 if not Terms.whole(ticket.get("origin"),0,R.CONTACTS.size()-1) or not Terms.whole(ticket.get("slot"),0,floori(float(now)/SHIFT)):return false
 var run:=departure(int(ticket.origin),int(ticket.slot)*SHIFT)
 if run.is_empty() or run.id!=id or ticket.get("dest")!=run.dest or party.get("seats")!=run.seats:return false
 if ticket.has(Income.SIGNED):
  var job:=Yard.recipe_at(R.CONTACTS[run.dest])
  var title:String=job.title+" crew" if not job.is_empty() else run.title
  if party.get("title")!=title or not ticket.has("fare"):return false
 return valid_ticket(ticket,run,now) if ticket.has("fare") else not ticket.has("tier")

static func arrive(world,site:int) -> String:
 var receipts:=PackedStringArray()
 var arrivals:=Order.queue(world,site)
 if arrivals.is_empty():return ""
 for id:String in arrivals:
  var party:Dictionary=world.guest_parties[id]
  var ticket:Dictionary=party.ticket
  if not matches(id,party,world.now):continue
  var status:="on time" if world.now<=ticket.due else "late"
  var text:="%s from %s · %d arrived %s."%[party.title,R.CONTACTS[int(ticket.origin)].name,party.seats,status]
  if ticket.get("shift",false):
   world.duty[str(site)]={"origin":int(ticket.origin),"slot":int(ticket.slot),"seats":int(party.seats),"until":world.now+SHIFT}
  Order.land(world,id,ticket,party.seats,status)
  if ticket.has("fare"):
   var payment:=int(ticket.fare)
   world.captain_credits+=payment
   text+=" +%d credits."%payment
   ticket.erase("fare")
  world.disembark_party(id)
  world.report(site,text)
  receipts.append(text)
 return "\n".join(receipts)
