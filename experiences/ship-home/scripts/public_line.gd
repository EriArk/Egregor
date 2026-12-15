# SPDX-License-Identifier: GPL-3.0-or-later
extends RefCounted
## Stable contact IDs; Lantern Biostation is the interchange.
const Search:=preload("res://scripts/action_planner.gd")
const IRIS:=2
const PORTS:=[0,15,1,19,14]
const ROUTES:=[[0,15],[1,15],[19,14]]
const NAMES:=["Willow","Reed","Iris"]
const PIERS:=["02","03","04"]
const DWELL:=45
const CROSSING:=95
const LEG:=DWELL+CROSSING
const FARE:=4
const CAPACITY:=4

static func pier_for(site:int) -> int:
 for i in ROUTES.size():
  if site in ROUTES[i]:return i
 return -1

static func network(site:int) -> String:
 return "Prism Transit" if site in ROUTES[IRIS] else "Lantern Transit"

static func other(site:int,line:=0) -> int:
 var ends:Array=ROUTES[line]
 return ends[1] if site==ends[0] else ends[0]

static func path_between(home:int,dest:int) -> Array:
 if home==dest or home not in PORTS or dest not in PORTS:return []
 var pair:=Vector2i(home,dest)
 if not _paths.has(pair):
  var ops:Array=[]
  for ends:Array in ROUTES:
   ops.append(Search.travel(ends[0],ends[1],LEG,"ride"))
   ops.append(Search.travel(ends[1],ends[0],LEG,"ride"))
  var route:=Search.plan(Vector2i(home,0),dest,0,ops)
  if route.is_empty():return []
  var stops:=[home]
  for step:Array in route.actions:stops.append(step[1])
  _paths[pair]=stops
 return _paths[pair].duplicate()

static var _paths:Dictionary={}

static func itinerary(ticket:Dictionary) -> Array:
 var path:=path_between(ticket.home,ticket.get("dest",other(ticket.home)))
 var round_trip:=path.duplicate()
 for i in range(path.size()-2,-1,-1):round_trip.append(path[i])
 return round_trip

static func progress(ticket:Dictionary) -> int:
 # Original single-line tickets stored only a phase and run number.
 return ticket.get("step",legacy_step(ticket))

static func legacy_step(ticket:Dictionary) -> int:
 return 1 if ticket.get("phase") in ["return","visiting"] else 0

static func route_at(stops:Array,step:int) -> int:
 for line in ROUTES.size():
  if stops[step] in ROUTES[line] and stops[step+1] in ROUTES[line]:return line
 return -1

static func route(ticket:Dictionary) -> int:
 return route_at(itinerary(ticket),progress(ticket)) if not ticket.is_empty() else 0

static func arrival_line(ticket:Dictionary) -> int:
 return route_at(itinerary(ticket),maxi(0,progress(ticket)-1))

static func service(now:int,line:=0) -> Dictionary:
 var number:=floori(float(now)/LEG)
 var origin:int=ROUTES[line][number%2]
 var start:=number*LEG
 return {"number":number,"origin":origin,"dest":other(origin,line),"leave":start+DWELL,"arrive":start+LEG,"docked":now-start<DWELL,"riders":1+(number+line+1)%(CAPACITY-1)}

static func wait_at(site:int,now:int,line:=0) -> int:
 var run:=service(now,line)
 if run.origin==site and run.docked:return 0
 return run.arrive-now+(LEG if run.origin==site else 0)

static func escrow(ticket:Dictionary) -> int:
 if ticket.is_empty():return 0
 return FARE*(itinerary(ticket).size()-1-progress(ticket)-int(travelling(ticket)))

static func whole(value:Variant) -> bool:
 return (value is int or value is float) and is_finite(float(value)) and value==floor(value)

static func valid(ticket:Variant,now:int) -> bool:
 if not ticket is Dictionary:return false
 if ticket.is_empty():return true
 var home:Variant=ticket.get("home")
 if not whole(home) or int(home) not in PORTS:return false
 if ticket.has("dest")!=ticket.has("step"):return false
 if not ticket.has("dest") and int(home) not in ROUTES[0]:return false
 var dest:Variant=ticket.get("dest",other(home))
 if not whole(dest) or int(dest) not in PORTS or dest==home:return false
 var phase:Variant=ticket.get("phase")
 if phase not in ["booked","outbound","transfer","visiting","return"]:return false
 var stops:=itinerary(ticket)
 var step:Variant=ticket.get("step",legacy_step(ticket))
 if not whole(step) or step<0 or step>=stops.size()-1:return false
 var leg:Variant=ticket.get("leg")
 if not whole(leg) or leg< -1 or leg>floori(float(now)/LEG):return false
 if phase=="booked":return step==0 and leg==-1
 if leg<0:return false
 var halfway:=stops.size()>>1
 if travelling(ticket):
  if (phase=="outbound")!=(step<halfway):return false
  return service(int(leg)*LEG,route_at(stops,step)).origin==stops[step]
 if step==0 or (phase=="visiting")!=(step==halfway):return false
 var arrived:=service(int(leg)*LEG,route_at(stops,step-1))
 return now>=arrived.arrive and arrived.dest==stops[step]

static func travelling(ticket:Dictionary) -> bool:return ticket.get("phase","") in ["outbound","return"]

static func buy(world,site:int,dest:=-1) -> bool:
 if site not in PORTS:return false
 if dest<0:dest=other(site,pier_for(site))
 var stops:=path_between(site,dest)
 var price:=2*FARE*(stops.size()-1)
 if stops.is_empty() or not world.passage.is_empty() or world.captain_credits<price:return false
 world.captain_credits-=price
 world.passage={"home":site,"dest":dest,"step":0,"phase":"booked","leg":-1}
 return true

static func cancel(world,site:int) -> bool:
 var ticket:Dictionary=world.passage
 if ticket.get("phase","")!="booked" or site!=ticket.home:return false
 world.captain_credits+=escrow(ticket);world.passage={};return true

static func board(world,site:int,number:int) -> bool:
 var ticket:Dictionary=world.passage
 if ticket.get("phase","") not in ["booked","transfer","visiting"]:return false
 var stops:=itinerary(ticket);var step:=progress(ticket)
 var run:=service(world.now,route_at(stops,step))
 if site!=stops[step] or number!=run.number or not run.docked or site!=run.origin:return false
 world.ports[str(site)].credits+=FARE
 ticket.phase="outbound" if step<(stops.size()>>1) else "return";ticket.leg=number
 return true

static func disembark(world) -> bool:
 var ticket:Dictionary=world.passage
 if not travelling(ticket) or world.now<(int(ticket.leg)+1)*LEG:return false
 var stops:=itinerary(ticket);var step:=progress(ticket)+1
 if step==stops.size()-1:world.passage={}
 else:
  ticket.dest=stops[stops.size()>>1];ticket.step=step
  ticket.phase="visiting" if step==(stops.size()>>1) else "transfer"
 return true
