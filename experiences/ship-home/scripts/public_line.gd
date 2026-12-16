# SPDX-License-Identifier: GPL-3.0-or-later
extends RefCounted
## Stable contact IDs; Lantern Biostation is the interchange.
const Search:=preload("res://scripts/action_planner.gd")
const IRIS:=2
const LINK:=3
# Seconds in flight, seats (including one held for a player), cargo per crossing.
const PLANS:={
 "local":{"title":"Public shuttle","time":105,"seats":4,"cargo":1},
 "research":{"title":"Field detour","time":185,"seats":3,"cargo":2},
 "mail":{"title":"Mail packet","time":80,"seats":2,"cargo":3}}
const PORTS:=[0,15,1,19,14]
const ROUTES:=[[0,15],[1,15],[19,14],[15,19]]
const NAMES:=["Willow","Reed","Iris","Linden"]
const PIERS:=["02","03","04","05"]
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

static func path_between(home:int,dest:int,plan:="") -> Array:
 if home==dest or home not in PORTS or dest not in PORTS:return []
 var pair:=Vector3i(home,dest,int(PLANS.has(plan)))
 if not _paths.has(pair):
  var ops:Array=[]
  for i in ROUTES.size():
   if i==LINK and not plan in PLANS:continue
   var ends:Array=ROUTES[i]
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
 var path:=path_between(ticket.home,ticket.get("dest",other(ticket.home)),ticket.get("plan",""))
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

static func period(line:int,plan:String) -> int:
 return LEG if line!=LINK or not plan in PLANS else DWELL+int(PLANS[plan].time)

static func arrival(ticket:Dictionary) -> int:
 return (int(ticket.leg)+1)*period(route(ticket),ticket.get("plan",""))

static func voyage(ticket:Dictionary) -> Dictionary:
 var line:=route(ticket)
 var plan:String=ticket.get("plan","")
 return service(int(ticket.leg)*period(line,plan),line,plan)

static func service(now:int,line:=0,plan:="") -> Dictionary:
 var span:=period(line,plan)
 var number:=floori(float(now)/span)
 var origin:int=ROUTES[line][number%2]
 var start:=number*span
 var riders:=1+(number+line+1)%(CAPACITY-1)
 if line==LINK and plan in PLANS:riders=PLANS[plan].seats-1
 return {"number":number,"origin":origin,"dest":other(origin,line),"leave":start+DWELL,"arrive":start+span,"docked":now-start<DWELL,"riders":riders}

static func wait_at(site:int,now:int,line:=0,plan:="") -> int:
 var run:=service(now,line,plan)
 if run.origin==site and run.docked:return 0
 return run.arrive-now+(period(line,plan) if run.origin==site else 0)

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
 var plan:Variant=ticket.get("plan","")
 if not plan is String or (plan!="" and not plan in PLANS):return false
 if (plan!="")!=(network(int(home))!=network(int(dest))):return false
 var phase:Variant=ticket.get("phase")
 if phase not in ["booked","outbound","transfer","visiting","return"]:return false
 var stops:=itinerary(ticket)
 var step:Variant=ticket.get("step",legacy_step(ticket))
 if not whole(step) or step<0 or step>=stops.size()-1:return false
 var leg:Variant=ticket.get("leg")
 if not whole(leg) or leg< -1 or leg>now:return false
 if phase=="booked":return step==0 and leg==-1
 if leg<0:return false
 var halfway:=stops.size()>>1
 if travelling(ticket):
  if (phase=="outbound")!=(step<halfway):return false
  return int(leg)*period(route_at(stops,step),plan)<=now and voyage(ticket).origin==stops[step]
 if step==0 or (phase=="visiting")!=(step==halfway):return false
 var previous:=route_at(stops,step-1)
 var arrived:=service(int(leg)*period(previous,plan),previous,plan)
 return now>=arrived.arrive and arrived.dest==stops[step]

static func travelling(ticket:Dictionary) -> bool:return ticket.get("phase","") in ["outbound","return"]

static func buy(world,site:int,dest:=-1) -> bool:
 if site not in PORTS:return false
 if dest<0:dest=other(site,pier_for(site))
 var stops:=path_between(site,dest,world.corridor)
 var price:=2*FARE*(stops.size()-1)
 if stops.is_empty() or not world.passage.is_empty() or world.captain_credits<price:return false
 world.captain_credits-=price
 world.passage={"home":site,"dest":dest,"step":0,"phase":"booked","leg":-1}
 if network(site)!=network(dest):world.passage.plan=world.corridor
 return true

static func cancel(world,site:int) -> bool:
 var ticket:Dictionary=world.passage
 if ticket.get("phase","")!="booked" or site!=ticket.home:return false
 world.captain_credits+=escrow(ticket);world.passage={};return true

static func board(world,site:int,number:int) -> bool:
 var ticket:Dictionary=world.passage
 if ticket.get("phase","") not in ["booked","transfer","visiting"]:return false
 var stops:=itinerary(ticket);var step:=progress(ticket)
 var run:=service(world.now,route_at(stops,step),ticket.get("plan",""))
 if site!=stops[step] or number!=run.number or not run.docked or site!=run.origin:return false
 world.ports[str(site)].credits+=FARE
 ticket.phase="outbound" if step<(stops.size()>>1) else "return";ticket.leg=number
 return true

static func disembark(world) -> bool:
 var ticket:Dictionary=world.passage
 if not travelling(ticket) or world.now<arrival(ticket):return false
 var stops:=itinerary(ticket);var step:=progress(ticket)+1
 if step==stops.size()-1:world.passage={}
 else:
  ticket.dest=stops[stops.size()>>1];ticket.step=step
  ticket.phase="visiting" if step==(stops.size()>>1) else "transfer"
 return true

# Settle cargo on arrival from available stock only. Neither a chartered lot
# nor the buyer's reserved space can be used by a scheduled crossing.
static func settle_link(w) -> void:
 if w.corridor=="" or w.now%period(LINK,w.corridor)!=0:return
 var run:=service(w.now-1,LINK,w.corridor)
 var origin:Dictionary=w.ports[str(run.origin)]
 var dest:Dictionary=w.ports[str(run.dest)]
 var capacity:int=PLANS[w.corridor].cargo
 var order:=[2,0,1] if w.corridor=="research" else [1,0,2]
 for good:int in order:
  var supply:int=origin.stock[good]-w.reserved_exports(run.origin,good)-3
  var units:=mini(mini(capacity,supply),mini(w.MAX_STOCK-dest.stock[good],w.supply_gap(run.dest,good)))
  if units<=0:continue
  origin.stock[good]-=units
  dest.stock[good]+=units
  capacity-=units
  if capacity==0:break
