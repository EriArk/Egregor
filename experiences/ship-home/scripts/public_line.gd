# SPDX-License-Identifier: GPL-3.0-or-later
extends RefCounted
## The Willow runs continuously between the Lantern wharves, on regional time.
const PORTS:=[0,15] # Contact IDs; never berth indices.
const DWELL:=45
const CROSSING:=95
const LEG:=DWELL+CROSSING
const FARE:=4
const CAPACITY:=4

static func other(site:int) -> int:return PORTS[1] if site==PORTS[0] else PORTS[0]

static func service(now:int) -> Dictionary:
 var number:=floori(float(now)/LEG)
 var origin:int=PORTS[number%2]
 var start:=number*LEG
 return {"number":number,"origin":origin,"dest":other(origin),"leave":start+DWELL,"arrive":start+LEG,"docked":now-start<DWELL,"riders":1+number%(CAPACITY-1)}

static func wait_at(site:int,now:int) -> int:
 var run:=service(now)
 if run.origin==site and run.docked:return 0
 return run.arrive-now+(LEG if run.origin==site else 0)

static func escrow(ticket:Dictionary) -> int:
 match ticket.get("phase",""):
  "booked":return 2*FARE
  "outbound","visiting":return FARE
 return 0

static func valid(ticket:Variant,now:int) -> bool:
 if not ticket is Dictionary:return false
 if ticket.is_empty():return true
 var port:Variant=ticket.get("home")
 if not (port is int or port is float) or not is_finite(float(port)) or port!=int(port) or int(port) not in PORTS:return false
 if ticket.get("phase") not in ["booked","outbound","visiting","return"]:return false
 var leg:Variant=ticket.get("leg")
 if not (leg is int or leg is float) or not is_finite(float(leg)) or leg!=floor(leg) or leg< -1 or leg>floori(float(now)/LEG):return false
 if ticket.phase=="booked":return leg==-1
 if leg<0:return false
 var run:=service(int(leg)*LEG)
 if ticket.phase=="visiting" and now<run.arrive:return false
 return run.origin==(other(int(port)) if ticket.phase=="return" else int(port))

static func travelling(ticket:Dictionary) -> bool:return ticket.get("phase","") in ["outbound","return"]

static func buy(world,site:int) -> bool:
 if site not in PORTS or not world.passage.is_empty() or world.captain_credits<2*FARE:return false
 world.captain_credits-=2*FARE
 world.passage={"home":site,"phase":"booked","leg":-1}
 return true

static func cancel(world,site:int) -> bool:
 var ticket:Dictionary=world.passage
 if ticket.get("phase","")!="booked" or site not in PORTS:return false
 world.captain_credits+=escrow(ticket);world.passage={};return true

static func board(world,site:int,number:int) -> bool:
 var ticket:Dictionary=world.passage
 if ticket.get("phase","") not in ["booked","visiting"]:return false
 var returning:bool=ticket.phase=="visiting"
 var run:=service(world.now)
 if site!=(other(ticket.home) if returning else ticket.home) or number!=run.number or not run.docked or site!=run.origin:return false
 world.ports[str(site)].credits+=FARE
 ticket.phase="return" if returning else "outbound";ticket.leg=number
 return true

static func disembark(world) -> bool:
 var ticket:Dictionary=world.passage
 if not travelling(ticket) or world.now<(int(ticket.leg)+1)*LEG:return false
 if ticket.phase=="return":world.passage={}
 else:ticket.phase="visiting"
 return true
