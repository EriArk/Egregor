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

static func board(world,site:int,advert:String) -> bool:
 var run:=departure(site,world.now)
 if run.is_empty() or run.id!=advert or world.departures.get(str(site),-1)>=run.slot:return false
 if not world.embark_party(run.id,run.title,run.seats):return false
 world.guest_parties[run.id].ticket={"origin":site,"dest":run.dest,"slot":run.slot,"due":world.now+run.duration}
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
  world.record_delivery(id,"passengers",int(ticket.origin),site,int(party.seats),status)
  world.disembark_party(id)
  world.report(site,text)
  receipts.append(text)
 return "\n".join(receipts)
