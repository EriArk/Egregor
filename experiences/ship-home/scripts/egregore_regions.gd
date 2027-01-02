# SPDX-License-Identifier: GPL-3.0-or-later
extends RefCounted
## Atlas units measure distance along the field. Each cluster has its own flight space in metres.
const Generator:=preload("res://scripts/region_generator.gd")
const SOUNDING:=33
const SOUNDING_BERTH:=16
static var frontier:=Generator.build(Generator.CLUSTERS,3,SOUNDING,SOUNDING_BERTH)
const Channel=preload("nearshore/channel.gd")
static var nearshore:=Generator.build(Channel.SEED,Channel.SECTOR,Channel.GATE,Channel.BERTH-1)
# The first four regions already have allocated relic, drift, raid and optical IDs.
static var legacy_regions:Array=["Lantern Reach","Prism Shoal","Cinder Drift"]+frontier.names
static var NAMES:Array=legacy_regions+nearshore.names
# A rigid translation in field units keeps all jump legs, saved contacts and
# local metre coordinates intact. Sky, chart and navigation share this frame.
const HOME_ARM:=Vector3(-470,0,16)
static var CENTRES:Array=([Vector3(-30,1,12),Vector3(0,4,33),Vector3(31,-1,11)]+frontier.centres+nearshore.centres).map(func(p:Vector3):return HOME_ARM+p)
static var TINTS:Array=[Color("65e0cf"),Color("ae9dfd"),Color("ffb578")]+frontier.tints+nearshore.tints
const JUMP_RANGE:=42.0
const MAP_SCALE:=0.00012

static func atlas_position(region:int,world:Vector3) -> Vector3:
 return CENTRES[region]+(world-ORIGINS[region])*MAP_SCALE

static var ORIGINS:Array=[Vector3.ZERO,Vector3(64000,800,-68000),Vector3(127000,1800,9000)]+frontier.origins+nearshore.origins
static var GATE_CONTACT:Array=[0,2,11]+frontier.gates+nearshore.gates
const Relics=preload("res://scripts/relic_catalog.gd")
static var relic_start:int=SOUNDING+frontier.contacts.size()
static var first_ports:Array=[0,1,2,8,11,12,15,16,17,18,19,20,9,10,13,14]+frontier.berths
# Keep the original Twin Spurs contact, site and orbit for saves and tickets.
const BAZAAR_CONTACT:=10
const ISLAND_OFFSET:=Vector3(30,-5.352,-48)
const GROUND_Y:=-5.35
const PIER_OFFSET:=Vector3(4.58,0.0,7.15)
const FLIGHT_RADIUS:=39000.0
const NORMAL_SPEED:=22.0
const CRUISE_SPEED:=155.0
const CRUISE_BRAKE_AT:=1000.0
const AUTHORED_CONTACTS:=[
 {"name":"Lantern Station","kind":"station","shipyard":true,"site":0,"sector":0,"p":Vector3.ZERO},
 {"name":"Echo Orchard","kind":"island","site":1,"sector":0,"p":Vector3(0,0,-600)},
 {"name":"Prism Anchorage","kind":"station","shipyard":true,"site":2,"sector":1,"p":Vector3.ZERO},
 {"name":"Amber Courier","role":"Courier","kind":"ship","sector":0,"p":Vector3(0,25,-130),"orbit":Vector2(76,40)},
 {"name":"Veil signal","kind":"signal","sector":0,"p":Vector3(-120,48,-380)},
 {"name":"Prism Warden","role":"Patrol","kind":"hostile","sector":1,"p":Vector3(78,22,300),"orbit":Vector2(55,45)},
 {"name":"Ring surveyor","role":"Surveyor","kind":"ship","sector":1,"p":Vector3(-30,28,150),"orbit":Vector2(90,55)},
 {"name":"Prism relay","kind":"signal","sector":1,"p":Vector3(-87,26,490)},
 {"name":"Table Isle","kind":"island","site":3,"sector":0,"p":Vector3(-24000,68,-13000)},
 {"name":"Crown Isle","kind":"island","site":12,"sector":0,"p":Vector3(11000,90,-23000)},
 {"name":"Bazaar Island","kind":"island","site":13,"sector":0,"p":Vector3(23000,122,13000)},
 {"name":"Cinder Anchorage","kind":"station","shipyard":true,"site":4,"sector":2,"p":Vector3.ZERO},
 {"name":"Cinder Garden","kind":"island","site":5,"sector":2,"p":Vector3(0,0,-1600)},
 {"name":"Ember Isle","kind":"island","site":14,"sector":2,"p":Vector3(-22000,180,12000)},
 {"name":"Glass Atoll","kind":"island","site":15,"sector":1,"p":Vector3(23000,120,-11500)},
 {"name":"Lantern Biostation","industry":"life_sciences","kind":"station","site":6,"sector":0,"p":Vector3(0,0,6200)},
 {"name":"Wayfarer House","industry":"cartography","kind":"station","site":7,"sector":1,"p":Vector3(23000,120,-4900)},
 {"name":"Cinder Exchange","industry":"mineral_assay","kind":"station","site":8,"sector":2,"p":Vector3(-19000,110,-8500)},
 {"name":"Reedwater Delta","kind":"island","site":9,"sector":0,"p":Vector3(-1400,35,22100)},
 {"name":"Meridian Rift","kind":"island","site":10,"sector":1,"p":Vector3(0,0,-6700)},
 {"name":"Kiln Caldera","kind":"island","site":11,"sector":2,"p":Vector3(-19000,110,-15000)},
 {"name":"Marigold Hauler","role":"Freighter","kind":"ship","sector":2,"lane":Vector2i(17,20),"period":154.0},
 {"name":"Threadrunner","role":"Pathfinder","kind":"ship","sector":1,"lane":Vector2i(16,14),"period":122.0},
 {"name":"Vesper Envoy","role":"Envoy","kind":"ship","sector":0,"lane":Vector2i(0,15),"period":164.0},
 {"name":"Ash Jackal","role":"Pirate","kind":"hostile","sector":2,"p":Vector3(-18780,195,-10100),"orbit":Vector2(152,91)},
 {"name":"Veil ray","role":"Field fauna","kind":"fauna","sector":1,"p":Vector3(135,73,-210),"orbit":Vector2(125,64),"period":132.0},
 {"name":"Lantern calf","role":"Field fauna","kind":"fauna","sector":0,"p":Vector3(86,71,6000),"orbit":Vector2(82,43),"period":95.0,"size":0.63},
 {"name":"Lantern Lifeboat","kind":"responder","role":"Rescue","sector":0,"service":true,"p":Vector3.ZERO},
 {"name":"Prism Lifeboat","kind":"responder","role":"Rescue","sector":1,"service":true,"p":Vector3.ZERO},
 {"name":"Cinder Lifeboat","kind":"responder","role":"Rescue","sector":2,"service":true,"p":Vector3.ZERO},
 {"name":"Lark escape capsule","kind":"capsule","sector":0,"p":Vector3(-240,72,-980)},
 {"name":"Drifting freight case","kind":"salvage","sector":2,"p":Vector3(-320,65,-640)},
 {"name":"Unlit courier","kind":"stranger","role":"Envoy","sector":1,"p":Vector3(-125,85,270),"orbit":Vector2(24,38),"period":80.0}]
static var fixed_contacts:Array=AUTHORED_CONTACTS+frontier.contacts+Relics.contacts(SOUNDING_BERTH+frontier.berths.size())
const Clusters=preload("regional_clusters.gd")
static var clusters:=Clusters.build(fixed_contacts,first_ports.size()+Relics.SITES.size())
const Drift=preload("drift_generator.gd")
static var settled:Array=fixed_contacts+clusters.contacts
static var PORT_CONTACT:Array=first_ports+nearshore.berths
static var BERTH_CONTACT:Array=first_ports+range(relic_start,settled.size())+nearshore.berths
static var original_fields:=Drift.build(settled,legacy_regions)
static var RAID_START:int=settled.size()+original_fields.size()
const Optical=preload("lumi_contact.gd")
static var BEACON:int=RAID_START+legacy_regions.size()
# Pilot campaign contacts append after the server-exported addresses.
const SISKIN := 81
static var prior_contacts:Array=settled+original_fields+reserve_raiders()+Optical.entries()+nearshore.contacts+[
 {"name":"Siskin","role":"Courier","kind":"ship","sector":0,"p":Vector3(-335,185,-344),"service":true,"postal":true}]

# The original drift range precedes numbered raids and docks, and Siskin
# is an existing campaign address. Append new sites outside that range.
static var new_fields:=Drift.build(prior_contacts,NAMES,"",legacy_regions.size())
static var fields:Array=original_fields+new_fields
static var CONTACTS:Array=prior_contacts+new_fields
static var DRIFT_CONTACT:Array=range(settled.size(),RAID_START)+range(prior_contacts.size(),CONTACTS.size())

static func field_catalogue(salt:String)->Array:
 return Drift.build(settled,legacy_regions,salt)+Drift.build(prior_contacts,NAMES,salt,legacy_regions.size())

# Append transient contacts so all persisted ports, survey and drift IDs remain stable.
static func reserve_raiders()->Array:
 var extra:=[]
 for region in legacy_regions.size():
  extra.append({"name":"Night Shrike","role":"Pirate","kind":"hostile","sector":region,"p":Vector3.ZERO})
 return extra
const HAULER:=21
const PATHFINDER:=22
const ENVOY:=23
const JACKAL:=24
const VEIL_RAY:=25

static func moving(entry:Dictionary) -> bool:
 return entry.has("orbit") or entry.has("lane") or entry.has("service")

static func period(entry:Dictionary) -> float:
 return entry.get("period",TAU/0.072)

static func lane_destination(entry:Dictionary,clock:float) -> int:
 return entry.lane.y if fposmod(clock,period(entry))<period(entry)*0.5 else entry.lane.x

static func contact_position(id:int,clock:float) -> Vector3:
 var entry:Dictionary=CONTACTS[id]
 var origin:Vector3=ORIGINS[entry.sector]
 if entry.has("lane"):
  var start:Vector3=CONTACTS[entry.lane.x].p
  var end:Vector3=CONTACTS[entry.lane.y].p
  var side:Vector3=start.direction_to(end).cross(Vector3.UP).normalized()
  var angle:=TAU*clock/period(entry)
  # Parallel outbound and return legs pass above the port, with a wide turn at either end.
  return origin+start.lerp(end,(1-cos(angle))*0.5)+side*(115+92*sin(angle))+Vector3.UP*(97+8*cos(2*angle))
 var pos:Vector3=origin+entry.p
 if entry.has("orbit"):
  var angle:=clock*TAU/period(entry)+id
  pos+=Vector3(cos(angle)*entry.orbit.x,5*sin(2*angle),sin(angle)*entry.orbit.y)
 return pos

# Shore orientation belongs to the place. Adding berths must not rotate an existing coast.
const AUTHORED_ISLANDS={
 1:[94.0,0.0,"ridge"], 8:[94.0,1.7,"mesa"], 12:[94.0,3.4,"summit"],
 9:[390.0,5.1,"crown"], 10:[86.0,6.8,"spurs"], 13:[92.0,8.5,"spurs"], 14:[132.0,10.2,"spurs"],
 18:[136.0,11.9,"delta"], 19:[148.0,13.6,"rift"], 20:[143.0,15.3,"caldera"]
}

static var ISLANDS:Dictionary=AUTHORED_ISLANDS.merged(frontier.terrain).merged(nearshore.terrain)

# A working yard can refuel and repair its own arrivals, even on an island.
# This does not make an island a station for radio clearance or passenger jobs.
static func services_hulls(id:int) -> bool:
 return id in PORT_CONTACT and (CONTACTS[id].kind=="station" or CONTACTS[id].get("shipyard",false))

static func linked(from:int,to:int) -> bool:
 return from>=0 and to>=0 and from<CENTRES.size() and to<CENTRES.size() and from!=to and CENTRES[from].distance_to(CENTRES[to])<=JUMP_RANGE

static func passage(from:int,to:int) -> Array[int]:
 var result:Array[int]=[]
 if from==to:return result
 var pending:Array[int]=[from]
 var parent:Dictionary[int,int]={from:-1}
 while not pending.is_empty():
  var here:int=pending.pop_front()
  for next in CENTRES.size():
   if parent.has(next) or not linked(here,next):continue
   parent[next]=here
   if next==to:
    var leg:=next
    while leg!=from:
     result.push_front(leg);leg=parent[leg]
    return result
   pending.append(next)
 return result

static func range_text(metres:float) -> String:
 return "%.1f km"%(metres/1000.0) if metres>=1000 else "%d m"%roundi(metres)

static func cruise_time(metres:float) -> String:
 var seconds:=ceili(metres/CRUISE_SPEED)
 return "%d:%02d"%[floori(seconds/60.0),seconds%60]
